# OcuRush art direction: flat cut-paper

Chosen by the owner on 2026-12-03 from three samples ("Let's go with style A"). This page and `tokens.css` beside it are the whole direction. `reference-style-a.html` is the approved sample, drawn in code; `reference-style-a.png` is how it looks; `reference-style-a-drawing.py` is the script that drew it. The sample is the owner's own work for this product: reuse its shapes and code freely.

## The idea in one line

A warehouse on a winter night, built from sheets of cut paper: bold flat shapes, a navy sky opening to dawn, warm light where people work, and snow falling in front.

## Rules for every illustration

1. **Flat shapes, no outlines.** Each object is a few solid shapes. Depth comes from stacking sheets: a lighter or darker shape behind, and a soft shadow under a sheet (one blur, low opacity, dropped down and slightly right). No ink lines, no texture, no gradients.
2. **The sky is a paper light box, and light is a soft pool.** The sky is stacked sheets, each darker one with a round hole cut in it over a lighter one: gold at the horizon, then peach, rose, mauve, violet and blue, out to night navy. Lamps, windows and open doors throw a warm, softly blurred pool of light onto snow and floor. No other gradients or shading.
3. **Cold world, warm work.** Navy, slate and snow carry the picture. Warm colors mark where the story is: the lit bay, a window, string lights, the item the scene is about. One warm focus per scene; if everything glows, nothing does.
4. **The story is visible without the text.** The empty bay, the untouched snow, the open shelf with one lot left, the fogged window: each scene shows its problem as a thing a person would notice. No labels inside the picture except signs the warehouse would really have (BAY 2, RECEIVING).
5. **People are small and simple.** A worker is a few shapes: coat, hat, face without features beyond a simple suggestion. No named characters, no mascots.
6. **Holiday, not a holiday.** Snow, evergreens, string lights, wreaths, wrapped boxes, the products themselves. No religious imagery and no trademarked characters. A chocolate Santa is a plain molded chocolate figure.
7. **Original only.** Everything is drawn here, as SVG in code. Nothing is traced from, or made to look like, an existing game, film or brand.

## Composition

- Scene illustrations use a 16:10 frame (`viewBox="0 0 480 300"`, as in the sample) with rounded corners (`--radius-art`). The ground line sits in the lower third. The focus sits on a third, not the center.
- Three planes: background (sky, hills, trees), middle (the building or room, where the focus is), foreground (snow bank, floor edge, a cone or pallet). Snow falls in front of all three.
- Item pictures are 96 by 96 in a round navy badge with a thin lighter ring. One object, centered, readable at 48 pixels.
- Signs use the UI sans, bold, wide letter spacing, light on dark.

## Color

All colors come from `tokens.css`. The anchors:

| Role | Token | Value |
| --- | --- | --- |
| Page ground, the family's navy | `--color-navy` | `#112C44` |
| Deeper ground, cards on navy, night sky | `--color-deep` | `#0C2034` |
| Building walls, raised panels | `--color-wall` | `#1B3C5B` |
| Snow, light surfaces | `--color-snow` | `#EEF4FB` |
| Card surface for choices | `--color-paper` | `#F7FAFE` |
| Warm light, today, labels on navy | `--color-warm` | `#FFD27A` |
| Gold accents, the wordmark's second half | `--color-gold` | `#F2B632` |
| Holiday red, doors, ribbons, alerts in pictures | `--color-red` | `#D9483B` |
| Evergreen | `--color-pine` | `#2E7D5B` |
| Cardboard | `--color-box` | `#D6A265` |

Text contrast, checked: white on navy 14.3:1; soft text `#C7D7E8` on navy 9.8:1; warm `#FFD27A` on navy 10.1:1; navy on paper 13.7:1. Red `#D9483B` on paper is 4.1:1, so it is for shapes and large type only; red text on paper uses `--color-red-text` `#B5382E` (5.6:1). Green text on paper uses `--color-pine-text` `#1F6247` (6.9:1).

## Type

System font stacks only; no font files ship. `--font-sans` for everything, with weight carrying the hierarchy: 800 for the wordmark and scene titles, 700 for choices and labels, 400 for text. Small caps labels (SCENE, ITEMS) are uppercase sans, 700, wide spacing, in `--color-warm` or soft text. The wordmark "OcuRush" is set in the sans at 800 with "Ocu" in snow and "Rush" in gold, on the dawn glow; it is drawn as live text or SVG paths made here.

## The page around the pictures

- The page ground is navy. Content sits in panels of `--color-deep` with a hairline border and `--radius-panel`.
- **Scene text** is white on a `--color-wall` panel, with the day line above it in warm small caps ("DAY 4 · THURSDAY, DECEMBER 17 · 6:10 A.M.").
- **Choices** are full-width paper cards with navy bold text and a round marker. Hover and focus lift them slightly; the chosen card fills warm with a filled marker; the others dim. Focus is always visible (a 3-pixel warm ring).
- **The season strip** is one tile per game day (five in Rush Week): played tiles are paper with a green check, today is warm with a marker, days to come are deep navy with a ribbon. State is never shown by color alone.
- **Figures** on the board and the result use tabular numerals.

## Motion

- Snow: the falling snow of the owner's teaser and landing page (four depths, soft flakes, slow sway, a little wind), in front of the page, never over text panels at full strength.
- Light: string lights may twinkle slowly; the warm pool may breathe. Nothing else loops.
- Changes: a chosen card settles in 150 ms; a new scene's picture fades in over 250 ms. No bounces.
- With "reduce motion" set, there is no snow, no twinkle and no fades.
- A button in the page's header pauses the snow and the twinkle, and plays them again.

## What to draw

The art ids come from the season's content; this list sets the order. The game stays fully playable as text while pictures are missing.

1. **Key scenes first (Story 4.4):** the empty bay with a late truck; the shelf with short-dated stock; damp air at the dock door with soft goods nearby; the packing line with baskets; the end-of-week result.
2. **Items:** candy cane, gingerbread cookie, butter sugar cookie, dark chocolate Santa, nuts, gift basket, pallet of boxes, delivery truck, the damp-air warning.
3. **Then (Story 4.5):** one picture per remaining scene kind and outcome, each a variation of a key scene (same building, different hour, weather or focus), so new pictures are cheap.

Every picture has alt text that says what is in it and what is wrong, in one sentence.

## Notes for Epic 4

- The season strip has five tiles, one per game day. The approved sample shows ten because it was drawn before the season was set at five days.
- System font stacks only, as AD-11 says. The direction asks for no font file.
- The snow is the owner's own effect. A copy is in the script of `docs/art/reference/reference-style-a.html`.
- Files: `docs/art/tokens-input.css` holds the starting token values taken from the approved sample. Story 4.3 creates `web/theme/tokens.css` from it. `docs/art/reference/` holds the approved sample (`reference-style-a.html`, `reference-style-a.png`) and the script that drew it (`reference-style-a-drawing.py`). They are the owner's original work for this product, so stories may reuse their shapes and code.
