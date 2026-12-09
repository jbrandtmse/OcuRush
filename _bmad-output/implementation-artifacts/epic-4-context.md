# Epic 4 Context: The game in a browser, with the holiday theme

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

A visitor plays the season in a themed browser page served by the instance: they take the single seat or wait in a short queue, and every player starts from a clean day 1 (a game at day 0 that has not advanced). The page is a pure renderer of server state, so the engine finished in Epics 2 and 3 becomes playable by judges and demo visitors without any game rule moving into JavaScript. The cleanup, the page, the seat and queue, and the holiday frame (tokens, palette, snow and motion) are done; what remains is the art: a catalog of original illustrations drawn in code, key scenes first, while the game stays fully playable as text.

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
- Single seat: one player at a time, a FIFO queue capped by config (default 20; past it `503` with a plain message), idle rules, and a world reset before the next player is admitted. A local install's "New game" does the same reset. License use stays at or below 4 of 8 units with 10 simulated visitors.
- Accessibility: motion honors `prefers-reduced-motion`; every illustration has a text equivalent and the game plays without pictures; the game plays by keyboard; tablet use is supported (tested, or the reason it is not is recorded).
- Licenses: every asset not written in the repository is listed in `ASSETS.md` with source and a license from `licences_allowed`; system fonts only, no font file ships.
- Timing on a warm instance: advance to every scene ready at most 2 s; click to outcome shown at most 0.5 s; reset at most 1 s.
- Security: `/ocurush` and `/ocurush/api` are unauthenticated and run with the one role `OcuRushPlayer` (never widened to fix a failure); writes go through the privileged `OcuRushEngine` routine for that call only. Every player route has a real-HTTP test as the unprivileged web user.
- Public text: US English, plain words; it claims only what the product does. The page never goes blank or silent: when `board` is `null`, one plain line says the board could not be loaded and the player can still advance.
- Committed files carry repo-relative paths only; a check fails on any local home-folder path.
- Nothing is taken from an existing game, film or brand: no character, art, name or look. No AI model anywhere.

## Technical Decisions

- **Page stack:** static HTML, CSS and ES2022 modules at `/ocurush/`; no framework, no build step. Files under `web/` (`index.html`, `js/`, `theme/tokens.css`, `art/`).
- **State contract:** the page calls only `/ocurush/api` and holds no game rule. `GET /state` returns `{seat, game: {season, day, date, phase}, scenes: [{id, kind, art, mood, text, options, decision, real}], board, result}`; each scene's `art` is the art id the page draws. `docs/api.md` is the human definition, `tests/contract/state-shape.json` the machine one; adding a key is fine, renaming or removing one changes the Api, the page and the shape file in one story. The page's fixtures must satisfy the shape file. The page never computes or rewords a figure.
- **Seat:** token in the `X-OcuRush-Seat` header, kept in `sessionStorage`; mutating calls without it answer `423` with the queue position. A seated visible tab reads the state once 30 s pass since its last request; a hidden seated tab sends nothing; a queued page reads every 5 s. The seat ends on give-up, on finish-and-leave (keepalive `DELETE /seat`), or when idle 3 minutes while someone waits, otherwise after 30 minutes.
- **Errors:** `{"error":{"code":"<kebab-code>","message":"<plain words>"}}` with a matching HTTP status; the page shows the server's message for `423` and `503`.
- **Theme:** `web/theme/tokens.css` (CSS custom properties) is the only place for colors, type, spacing and motion durations; components and art use tokens only, and a test searches `web/` for literal colors outside it.
- **Motion:** all motion goes through the one motion module; with reduced motion there is no snow, no twinkle and no fades (Playwright test with reduced motion emulated). A new scene's picture fades in over 250 ms (`motion.css` under `data-motion`, token `--motion-scene`), with no fade under reduced motion.
- **Art:** original SVG drawn in code, one module per art id, registered in `web/art/catalog.json` with alt text, source and license; a test checks the catalog lists exactly the ids in `content/art-ids.json`. Art whose picture is not drawn yet shows its alt text in a framed placeholder.
- **Tests:** Playwright `@playwright/test` pinned at 1.65.2 (Node 26 LTS) in `tests/e2e`, on throwaway `ocr-<story-key>-<purpose>` stacks via the `ci/` scripts, never on the dev slot as gate evidence. The browser run plays the fixture from new game to the season's result by keyboard only.

## UX & Interaction Patterns

- **Flow:** overnight summary, then the scene, then an instant result, then the day's board, then the next day; the season ends with the result.
- **Style (flat cut-paper, owner-approved):** a warehouse on a winter night. Each object is a few solid shapes with no outlines, texture or gradients; depth comes from stacked sheets and one soft low-opacity shadow dropped down and slightly right. The only other soft effects are the sky's stacked light box (navy out to gold at the horizon, round holes cut in darker sheets) and blurred warm light pools from lamps, windows and doors.
- **Cold world, warm work:** navy, slate and snow carry the picture; one warm focus per scene marks where the story is. The problem is visible without the text (the empty bay, the untouched snow, one lot left, the fogged window). No in-picture labels except real warehouse signs (BAY 2, RECEIVING), set in the UI sans, bold, wide spacing, light on dark.
- **People and holiday:** workers small and simple, no named characters or mascots; snow, evergreens, string lights, wreaths, wrapped boxes and the products; no religious imagery or trademarked characters (a chocolate Santa is a plain molded figure).
- **Composition:** scenes in a 16:10 frame (`viewBox="0 0 480 300"`, `--radius-art`), ground line in the lower third, focus on a third, three planes (background, middle with the focus, foreground) with snow in front. Items are 96x96 in a round navy badge with a thin lighter ring, one centered object readable at 48 px.
- **Alt text:** one sentence saying what is shown and what is wrong.
- **Drawing order:** key scenes first (late truck at an empty bay, short-dated shelf, damp air at the dock door with soft goods, packing line with baskets, end-of-week result; the story names them as late truck, short-dated shelf, damp weather, the day's board and the season's end); then items (candy cane, gingerbread cookie, butter sugar cookie, dark chocolate Santa, nuts, gift basket, pallet of boxes, delivery truck, damp-air warning); then one variation per remaining scene kind and outcome (same building, different hour, weather or focus).
- **Reuse:** the approved sample, its PNG and its drawing script under `docs/art/reference/` are the owner's own work for this product; their shapes and code may be reused.
- **Page frame (built):** navy ground, deep panels, scene text white on a wall panel under a warm small-caps day line; paper choice cards with a visible 3-pixel warm focus ring; a five-tile season strip whose state is never shown by color alone; snow never over text panels at full strength.

## Cross-Story Dependencies

- 4.0 through 4.3 are done: the page, the seat and queue, the handover reset, the tokens, the palette, snow and the motion module are in place for the art stories to build on.
- 4.4 adds the catalog, its test, the framed placeholder, the five key scenes, `ASSETS.md`, and the scene picture's 250 ms fade through the existing motion module.
- 4.4's catalog and placeholder precede 4.5. 4.5 covers the art ids that `rush-week` (Epic 6) and the fixture use and the products in the data, cutting undrawn ones by schedule as framed placeholders listed in the story; its Playwright check fails any scene shown with neither an illustration nor its alt text.
- The "What is real here" panel is Epic 7's; Epic 8's unattended demo profile relies on this epic's seat and reset.
