# Assets

This file lists every asset in this repository that OcuRush did not make itself, with its source and license.

## Recorded weather forecasts

The game's recorded humidity samples are hourly forecasts from the United States National Weather Service, fetched from its public API at api.weather.gov for the warehouse in the contest's data, at 40.2641, -76.7954 (its coordinates rounded to 4 decimal places). Each file keeps the 24 hourly periods of one day of one forecast, with only the fields the game reads: each hour's start time, end time and relative humidity, and the forecast's update and generation times. The game uses a sample when it plays in recorded mode, and in live mode when the live forecast fails or takes longer than 3 seconds.

National Weather Service data is a work of the United States government and is in the public domain.

| File | Source | Fetched (UTC) | Hours | Highest humidity | License |
| --- | --- | --- | --- | --- | --- |
| `content/weather/nws-2026-12-07.json` | https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly | 2026-12-06 10:57:29 | December 7, 2026, midnight to midnight, Eastern Standard Time | 93% | US government public domain |
| `content/weather/nws-2026-12-08.json` | https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly | 2026-12-06 10:57:29 | December 8, 2026, midnight to midnight, Eastern Standard Time | 82% | US government public domain |
