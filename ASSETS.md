# Assets

This file lists every asset in this repository, and the teaser it links to, with its source and license or status: the art drawn in this repository, the data it did not make, and the linked teaser.

## Art drawn in this repository

Every picture on the page is drawn here, in code, and nothing is traced from or made to look like an existing game, film or brand. The winter frame is flat cut-paper art in the palette of `web/theme/tokens.css`. `web/js/art.js` draws the pictures of `web/art/` into the page.

| File | What | Source | License |
| --- | --- | --- | --- |
| `web/index.html` (`#frame`) | The winter frame: the sky, the ground, the trees, the warehouse, the lit bay and the string lights | original, this repository | MIT (the repository's license) |
| `web/js/motion.js` | The snow, adapted from the owner's snow in `docs/art/reference/reference-style-a.html` | original, this repository | MIT (the repository's license) |
| `web/theme/*.css` | The palette and the component shapes | original, this repository | MIT (the repository's license) |
| `web/favicon.svg` | The page's icon: a gift box with a bow | original, this repository | MIT (the repository's license) |
| `web/art/` | The five key scene pictures (late-truck-bay, short-dated-shelf, damp-dock-door, packing-line, season-result) and the four item pictures (candy-cane, gingerbread-cookie, chocolate-santa, gift-basket), their shared shapes (`kit.js`) and their catalog (`catalog.json`) | original, this repository | MIT (the repository's license) |
| `docs/art/` | The owner's approved style sample (`reference/reference-style-a.html`, its picture `reference-style-a.png` and the script that drew it, `reference-style-a-drawing.py`) and its starting tokens (`tokens-input.css`), the owner's own work for this product | original, this repository | MIT (the repository's license) |

## Recorded weather forecasts

The game's recorded humidity samples are hourly forecasts from the United States National Weather Service, fetched from its public API at api.weather.gov for the warehouse in the contest's data, at 40.2641, -76.7954 (its coordinates rounded to 4 decimal places). Each file keeps the 24 hourly periods of one day of one forecast, with only the fields the game reads: each hour's start time, end time and relative humidity, and the forecast's update and generation times. The game uses a sample when it plays in recorded mode, and in live mode when the live forecast fails or takes longer than 3 seconds.

National Weather Service data is a work of the United States government and is in the public domain.

| File | Source | Fetched (UTC) | Hours | Highest humidity | License |
| --- | --- | --- | --- | --- | --- |
| `content/weather/nws-2026-12-07.json` | https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly | 2026-12-06 10:57:29 | December 7, 2026, midnight to midnight, Eastern Standard Time | 93% | US government public domain |
| `content/weather/nws-2026-12-08.json` | https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly | 2026-12-06 10:57:29 | December 8, 2026, midnight to midnight, Eastern Standard Time | 82% | US government public domain |

## The teaser video

| Link | What | Source | Status |
| --- | --- | --- | --- |
| https://www.youtube.com/watch?v=Ejkxns9Mv6c | Teaser (30 s) | made by the author with Google Gemini (Veo), AI-generated. | the author's own asset |

A link only: no video file is in this repository or in the IPM package.
