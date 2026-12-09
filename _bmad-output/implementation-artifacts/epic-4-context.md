# Epic 4 Context: The game in a browser, with the holiday theme

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

A visitor plays the season in a themed browser page served by the instance: they take the single seat or wait in a short queue, and every player starts from a clean day 1 (a game at day 0 that has not advanced). The page is a pure renderer of server state, so the engine finished in Epics 2 and 3 becomes playable by judges and demo visitors without any game rule moving into JavaScript. The cleanup, the page, the seat and queue, the holiday frame, the art catalog with the five key illustrations and the four product drawings (Story 4.5) are done. What remains is Story 4.5b: the day's board picture (`packing-line`) shows its gift baskets filled with the drawn products (candy canes, gingerbread cookies, chocolate Santas) instead of generic filler, so the board shows what the season is about. The change is art only.

## Stories

- Story 4.0: Epic 3 Deferred Cleanup
- Story 4.0b: Product guards, the handoff facts and repo-relative paths
- Story 4.1: The page plays the season
- Story 4.2: One seat, a queue and a reset between players
- Story 4.2b: The page's seat, queue and heartbeat
- Story 4.3: The holiday frame: tokens, palette, snow and motion
- Story 4.4: The art catalog and the key illustrations
- Story 4.5: Illustrations for every scene kind and item
- Story 4.5b: The packing line's baskets hold the drawn products

## Requirements & Constraints

- The page plays in a browser served by the instance, with a holiday theme and original vector art drawn in code.
- Single seat: one player at a time, a FIFO queue capped by config (default 20; past it `503` with a plain message), idle rules, and a world reset before the next player is admitted. License use stays at or below 4 of 8 units with 10 simulated visitors.
- Accessibility: motion honors `prefers-reduced-motion`; every illustration has a text equivalent and the game plays without pictures; the game plays by keyboard; tablet use is supported.
- Every non-failed scene renders its illustration or its alt text; a scene whose id is drawn must show the drawing (the live check fails a placeholder for a drawn id). Every scene file names a catalog art id. Placeholder text passes the frame's contrast check.
- Licenses: every asset not written in the repository is listed in `ASSETS.md` with source and a license from `licences_allowed`; system fonts only; no third-party asset, font or package.
- Timing on a warm instance: advance to every scene ready at most 2 s; click to outcome shown at most 0.5 s; reset at most 1 s. Art adds no API request.
- Security: `/ocurush` and `/ocurush/api` are unauthenticated and run with the one role `OcuRushPlayer` (never widened to fix a failure).
- Public text (alt text included): US English, plain words, one sentence saying what is shown (scenes also say what is wrong), no claim about the player's game; it claims only what the product does. A changed alt text is ruled by the lead.
- Committed files carry repo-relative paths only; a check fails on any local home-folder path.
- Nothing is taken from an existing game, film or brand. No AI model anywhere.
- 4.5b is art only: no change to `content/`, `src/`, the `GET /state` shape or any page element. (A non-test `src/OcuRush/` change would make the committed play-through report stale and force a regenerate plus content gate.)
- Existing art checks are extended, never weakened.

## Technical Decisions

- **Page stack:** static HTML, CSS and ES2022 modules at `/ocurush/`; no framework, no build step, no dynamic `import()`. Files under `web/` (`index.html`, `js/`, `theme/`, `art/`). The catalog loads as a JSON module; the page calls only `/ocurush/api` for data.
- **State contract:** the page holds no game rule and never computes or rewords a figure. `GET /state` gives each scene an `art` id; `board` and `result` carry none, so the page maps them to fixed art ids (`packing-line`, `season-result`) as presentation. The page shows no product; product names in state are data the page must not map to art.
- **Theme:** `web/theme/tokens.css` is the only place for colors, type, spacing and motion values; art paints through classes and tokens only (new tones as `--color-art-*` only where no existing token is near), and the web scan covers `web/art/`.
- **Motion:** all motion goes through the one motion module; a drawn picture fades in over `--motion-scene` (none under reduced motion, none on a placeholder).
- **Art pipeline:** `web/art/catalog.json` is an array of `{id, alt, source, license}` listing exactly the ids in `content/art-ids.json`. One drawing module per id exports a picture tree built from the shared cut-paper parts in `web/art/kit.js` (pure functions, no DOM, no color). The kit now has item parts (`item()`, `candyCane()`, `gingerbread()`, `gift()`, and `basket()` taking an array of content trees; `true` keeps the old filler). Extend these parts; do not copy them. `web/js/art.js` registers each drawing and renders trees to SVG under a tag and attribute allowlist; a catalog id without a drawing shows its alt in the framed placeholder.
- **Drawing rules:** `<svg role="img" aria-label>` with the catalog alt; no text, sign or digit in a picture; no `href`, `style`, event handlers, `<script>`, `<foreignObject>`, `<image>` or `<use>`; built with `createElementNS` and `textContent`, never parsed markup.
- **Tests:** Playwright `@playwright/test` 1.65.2 in `tests/e2e`, on throwaway `ocr-<story-key>-<purpose>` stacks via the `ci/` scripts, never on the dev slot as gate evidence. Structure, labels and token paint only; no screenshot comparison; composition is checked once by eye with images kept out of the repo. `art.spec.js` pins the `packing-line` and `season-result` trees (JSON length and sha-256); 4.5b updates the pin for `packing-line` only and leaves `season-result` pinned.

## UX & Interaction Patterns

- **Style (flat cut-paper, owner-approved):** a warehouse on a winter night. Each object is a few solid shapes with no outlines, texture or gradients; depth from stacked sheets and one soft low-opacity shadow.
- **Cold world, warm work:** navy, slate and snow carry the picture; one warm focus per scene marks where the story is.
- **People and holiday:** workers small and simple, no named characters or mascots; no religious imagery or trademarked characters (a chocolate Santa is a plain molded figure).
- **Composition:** scenes in a 16:10 frame (`viewBox="0 0 480 300"`); items are 96x96 in a round navy badge with a thin lighter ring.
- **Basket contents (4.5b):** small versions of the candy cane, gingerbread cookie and chocolate Santa, simplified where needed but each readable as its product at the board's size, replacing the apple, snowy-cookie and pine filler.
- The owner's approved sample and drawing script under `docs/art/reference/` may be reused.

## Cross-Story Dependencies

- 4.5b builds on 4.5's item drawings and kit parts and on 4.4's `packing-line` picture, catalog and art checks.
- Cut by schedule in 4.5 (kept by lead ruling): the other products of the data, the art direction's other items and per-kind variation pictures; Epic 6 picks from that list. Epic 6's `rush-week` scenes must each name a catalog art id.
- Stretch, not scheduled (beside Epic 10, after Epic 8 on the Contest Planner's margin call): show real products on the page via a new `GET /state` field and an item badge. Not part of this epic.
- Epic 7 owns the "What is real here" panel; Epic 8's unattended demo relies on this epic's seat and reset.
