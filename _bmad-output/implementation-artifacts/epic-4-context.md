# Epic 4 Context: The game in a browser, with the holiday theme

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

A visitor plays the season in a themed browser page served by the instance: they take the single seat or wait in a short queue, and every player starts from a clean day 1 (a game at day 0 that has not advanced). The page is a pure renderer of server state, so the engine finished in Epics 2 and 3 becomes playable by judges and demo visitors without any game rule moving into JavaScript. The holiday frame (tokens, palette, snow, motion) comes first; illustrations follow as time allows, and the game stays fully playable as text. The epic opens with cleanup of Epic 3's engine findings and product guards.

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
- Single seat: one player at a time, a FIFO queue capped by config (default 20; past it `503` with a plain message), an idle rule, and a world reset before the next player is admitted. A local install's "New game" does the same reset.
- License use stays at or below 4 of 8 units with 10 simulated visitors (tested on a throwaway stack).
- Accessibility: motion honors `prefers-reduced-motion`; every illustration has a text equivalent and the game plays without pictures; the game plays by keyboard; tablet use is supported (tested, or the reason it is not is recorded).
- Licenses: every asset not written in the repository is listed in `ASSETS.md` with source and an allowed license; system fonts only, no font file ships.
- Timing on a warm instance: advance to every scene ready at most 2 s; click to outcome shown at most 0.5 s; reset at most 1 s.
- Security: `/ocurush` and `/ocurush/api` are unauthenticated, run with the one role `OcuRushPlayer` (never widened to fix a failure); writes go through the privileged `OcuRushEngine` routine for that call only. Every player route has a real-HTTP test as the unprivileged web user.
- Public text: US English, plain words; text claims only what the product does. The page never goes blank or silent: when `board` is `null`, it shows one plain line saying the board could not be loaded and the player can still advance.
- Committed files carry repo-relative paths only; a check fails on any local home-folder path.
- Nothing is taken from an existing game: no character, art, name or look. No AI model anywhere.

## Technical Decisions

- **Page stack:** static HTML, CSS, ES2022 modules at `/ocurush/`; no framework, no build step. Files under `web/` (`index.html`, `js/`, `theme/tokens.css`, `art/`).
- **State contract:** the page calls only `/ocurush/api`. Routes: `POST /seat`, `DELETE /seat`, `GET /state`, `POST /game`, `POST /day/advance`, `POST /scenes/<sceneId>/choice`, `GET /lots/next/<itemId>` (public, not seat-gated), `GET /health`. `GET /state` returns `{seat, game: {season, day, date, phase}, scenes: [...], board, result}`; phases `queue`, `dayStart`, `scenes`, `outcome`, `seasonEnd`, `resetting`. `docs/api.md` is the human definition; `tests/contract/state-shape.json` is the machine one. Adding a key is fine; renaming or removing one changes the Api, the page and the shape file in one story. The page's fixtures must satisfy the shape file, and a contract test checks live replies against it.
- **Choices:** `POST .../choice` answers `202`; the same option again answers `202`, a different one `409`. The page polls until `status` is `applied` (or `failed` after 15 s, then offers to choose again), and shows `productStatus` as a quiet indicator. The page never computes or rewords a figure; money and units arrive as JSON numbers and formatting is the page's job.
- **Seat:** the token travels in the `X-OcuRush-Seat` header and is kept in `sessionStorage`. Mutating calls without it answer `423` with the queue position; only the seated player reads game state. Activity is any request carrying the token; a visible tab sends a heartbeat at most every 30 s, a hidden tab sends nothing. The seat ends on give-up, on finish-and-leave (keepalive `DELETE /seat`), or when idle 3 minutes while someone waits, otherwise after 30 minutes (config values). Queued visitors poll at most every 5 s, the seated page at most every 250 ms. No CSP session.
- **Reset:** the handover reset is the engine's real reset (run number + 1, day 0) and must return the starting fingerprint, including after a game with data-changing choices; no late analysis from the previous game may arrive in the next. `POST /game` is served during a reset; other mutating calls answer `409 reset-in-progress`. Locks: the turn lock is taken before the world lock, never under it.
- **Errors:** `{"error":{"code":"<kebab-code>","message":"<plain words>"}}` with a matching HTTP status; the page shows the server's message for `423` and `503`.
- **Theme:** `web/theme/tokens.css` (CSS custom properties) is the only place for colors, type, spacing and motion durations; a test searches `web/` for literal colors outside it. Story 4.3 builds it from `docs/art/tokens-input.css`.
- **Motion:** one motion module; with reduced motion there is no snow, no twinkle and no fades (Playwright test with reduced motion emulated).
- **Art:** original SVG drawn in code, one module per art id, registered in `web/art/catalog.json` with alt text, source and license; the catalog lists exactly the ids in `content/art-ids.json`. Undrawn art shows its alt text in a framed placeholder.
- **Tests:** Playwright `@playwright/test` pinned at 1.65.2 (Node 26 LTS) in `tests/e2e`, on throwaway `ocr-<story-key>-<purpose>` stacks via the `ci/` scripts, never on the dev slot as gate evidence. The browser run plays the fixture from new game to the season's result by keyboard only.

## UX & Interaction Patterns

- **Flow:** overnight summary, then the scene, then an instant result, then the day's board, then the next day; the season ends with the result.
- **Style (flat cut-paper, owner-approved):** a warehouse on a winter night; flat shapes, no outlines, textures or gradients except the sky's stacked light box and soft warm light pools. Cold world, warm work: one warm focus per scene. Holiday, not a holiday: no religious imagery or trademarked characters; people small and simple, no mascots.
- **Palette anchors:** navy `--color-navy` page ground, `--color-deep` panels, `--color-wall` scene-text panel, `--color-paper` choice cards, `--color-warm` labels and focus, `--color-gold`, `--color-red` (shapes and large type only; red text uses `--color-red-text`), `--color-pine` (green text uses `--color-pine-text`), `--color-box`.
- **Type:** `--font-sans` system stack; 800 for wordmark and scene titles, 700 for choices and labels, 400 for text; small-caps labels uppercase 700 wide spacing. Wordmark "Ocu" in snow, "Rush" in gold. Board and result figures use tabular numerals.
- **Components:** scene text white on a wall panel with a warm small-caps day line above. Choices are full-width paper cards with navy bold text and a round marker; hover and focus lift slightly; the chosen card fills warm, the others dim; focus is always a visible 3-pixel warm ring. The season strip has one tile per game day (five in Rush Week): played = paper with a green check, today = warm with a marker, to come = deep navy with a ribbon; state is never shown by color alone.
- **Motion:** snow in four depths in front of the page, never over text panels at full strength; string lights may twinkle and the warm pool may breathe, nothing else loops; a chosen card settles in 150 ms, a new scene's picture fades in over 250 ms; no bounces.
- **Art composition:** scenes in a 16:10 frame (`viewBox="0 0 480 300"`, `--radius-art`), ground in the lower third, focus on a third, three planes with snow in front. Items are 96x96 in a round navy badge with a thin lighter ring, readable at 48 px. Only real warehouse signs as in-picture text. Alt text says in one sentence what is shown and what is wrong.
- **Drawing order:** key scenes first (late truck at an empty bay, short-dated shelf, damp air at the dock door, packing line with baskets, end-of-week result); then items (candy cane, gingerbread cookie, butter sugar cookie, dark chocolate Santa, nuts, gift basket, pallet of boxes, delivery truck, damp-air warning); then variations per remaining scene kind and outcome. Reference sample and its drawing script under `docs/art/reference/` are the owner's own work and may be reused.

## Cross-Story Dependencies

- Builds on Epic 3's complete engine and the routes and state contract from Epic 2; 4.0 and 4.0b close Epic 3's findings before the page work.
- 4.2 (server seat, queue, idle rules, handover reset, page plumbing for the token header) precedes 4.2b (the page's seat views, controls, visible-only heartbeat, keepalive leave and two-browser tests); 4.2b's plan is Part B of the 4.2 spec.
- 4.1's page must keep working once 4.2 gates mutating calls on the seat.
- 4.3's tokens and motion module precede 4.4 and 4.5; 4.3 stops with a question for the planner if the art direction is missing (it has arrived).
- 4.4's catalog and placeholder precede 4.5; 4.5 covers the art ids of `rush-week` (Epic 6) and the fixture, cutting undrawn ones by schedule as framed placeholders.
- The "What is real here" panel is Epic 7's; Epic 8's unattended demo profile relies on this epic's seat and reset.
