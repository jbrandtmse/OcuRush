# Rush Week's dataset

Rush Week is the season of the folder `content/rush-week/`: five game days, Monday 14 December to Friday 18 December 2026, played from the
starting state of 11 December 2026 (day 0). This page says what the season adds to the contest kit's data, why three of the starting figures differ
from the kit's, and how to make the same data again. The kit is the contest's own data set, pinned at the commit `90f15b90705043aab2cd79092db925acc3604a62`; Rush Week keeps
every one of its rows byte for byte and adds rows after them. Every row Rush Week adds has an id that starts with the season's prefix, `RW`, so that
the game can tell its rows from the kit's and take them away again.

`tests/ci/season-dataset.test.sh` checks this page against the installer's kit manifest for the commit, and against the season's own file, `content/rush-week/season.json`,
for the prefix, the counts, the late trucks, the figures of the day-0 exceptions, the lots' expiry dates, the damp-air column of the table under "What a game finds" and the scene limit.

## What Rush Week adds

The season's design is in `content/rush-week/season.json`; the generator turns it into the rows below
(`<idPrefix>` is `RW`, and each number counts from 1 in the order of the design's list).

| Rows added | Count | Ids |
|---|---|---|
| Trucks (supply shipments, in transit at day 0) | 4 | `RW-SS-001` to `RW-SS-004` |
| Truck lines, one for each truck | 4 | `RW-SS-001-10` to `RW-SS-004-10` |
| Purchase orders, one for each truck | 4 | `RW-PO-001` to `RW-PO-004` |
| Purchase order lines, one for each order | 4 | `RW-PO-001-10` to `RW-PO-004-10` |
| Lots in stock | 2 | `RW-LOT-001` and `RW-LOT-002` |
| Firm orders (demand plan rows) | 2 | `RW-DP-001` and `RW-DP-002` |

In all, 20 rows in six of the kit's 17 files, loaded in 5 to 7 seconds when measured on a developer's machine (the game's limit is 30 seconds).

- **The trucks.** Each carries one part from a supplier of the kit to the main warehouse and is due at 09:00 on its day. The two trucks of Tuesday, 15 December, carry 300 units of
  `PART008` (supplier `SUP-0002`) and 250 units of `PART004` (supplier `SUP-0005`); the two of Friday, 18 December, carry 240 units of `PART008` and 180 units of `PART004`. Each truck has the
  purchase order it fills, so that the supplier's scenes have an order to act on. The order and its line are worth the truck's units at the kit's unit cost of the part.
- **The lots.** 300 units of `PART011` that expire on `2027-01-12` and 250 units of `PART012` that expire on `2027-01-14`. They stand in stock all week and do not cross the 21-day line on any
  game day, so they are good lots for their parts; they expire before the last lot of the kit that holds the same part, so the shelf life of the parts does not change.
- **The firm orders.** 150 units of the product `PROD008` for 15 December and 450 for 17 December, one day each. With the trucks they make the week's shortfalls: a part runs short when the good stock
  on hand does not cover the day's need.
- **The late trucks.** The design names the trucks that may run late; the slip rule (a supplier under 89 percent on time) decides each day which of them do. Each truck is named for the day it is due.

| Day | Date | Late trucks (by their uid; the `RW-SS` ones are the season's own trucks) |
|---|---|---|
| Monday | 2026-12-14 | `edfb787c-8f6c-40d4-b024-dbcf19349821`, `460f6db3-9b81-45dd-860a-d4a97f3da18a`, `83cec37e-62fb-4075-854b-37ca435dac44` |
| Tuesday | 2026-12-15 | `RW-SS-001`, `RW-SS-002`, `26bf8cbf-13f4-4a16-b39c-dccc47304b4d` |
| Wednesday | 2026-12-16 | `deb80f67-33ec-4ed7-ad3d-f3abb1e9ebde`, `33c6541d-2dec-482a-91db-e9a2901f1ccd` |
| Thursday | 2026-12-17 | `10596417-dd97-4670-b28b-33cf6ec09863`, `39871243-8948-4337-b61f-3e991f78ceb7` |
| Friday | 2026-12-18 | `RW-SS-003`, `RW-SS-004` |

- **The weather.** Monday to Wednesday use the recorded sample `nws-2026-12-08`, a dry day whose humidity peaks at 82 percent, under the season's line of 88, so no damp-air scene comes on those days.
  Thursday and Friday use the recorded sample `nws-2026-12-07`, a damp day whose humidity peaks at 93 percent, above the line, so a damp-air scene comes on those two days.
- **The scene limit.** The season's `maxScenesPerDay` is 6, although no day raises more than three scenes, one of each kind, and no day of the recorded week more than two. The installer sizes the jobs of the production's scene and choice items from it (twice the limit, so 12 each).
  A choice holds its scene job 5 to 10 seconds and its choice job about 5.5 seconds, because the product's completion waits about 5 seconds before it answers, and a machine plays a day in about 2 seconds, so the choices of several days are in flight together; with 6 jobs each (a limit of 3), a measured gate run had a click of 1.286 seconds. The 6 only sizes those jobs and changes nothing a player sees: no day can raise more than three scenes, one of each kind. It is not a choice of the week's design.

### What a game finds

On a game in which the player makes no choice, the week bites. The figures in the table are measured on a stack. `OcuRush.Test.RushWeek` pins less: on each day two to four trucks slip, no day raises a late truck, an expiring lot and damp air together, lots cross the line on at least three days with a good lot left for each crossing part, the damp air comes on at least one day, and over the week at least two parts fall short of their need.

| Day | Trucks that slip | Parts short of their day's need | Parts with a lot crossing the 21-day line | Damp air |
|---|---|---|---|---|
| Monday | 3 | none | `PART002`, `PART004`, `PART010` | no |
| Tuesday | 3 | `PART008` | `PART012` | no |
| Wednesday | 2 | none | `PART011` | no |
| Thursday | 2 | `PART004`, `PART008` | none | yes |
| Friday | 2 | `PART008` | none | yes |

In the recorded weather the play-through uses, every day keeps one of the three kinds of scene away: Monday to Wednesday raise a late truck and an expiring lot, Thursday and Friday a late truck and damp air. In live weather a damp forecast can bring damp air on any day.
Each crossing part keeps a good lot to pack from, and two parts, `PART008` and `PART004`, fall short during the week. The play-through fails a game on a day
outside the range of two to four slips, on a day that raises a late truck, an expiring lot and damp air together, and on a crossing part that has no good lot left, in every game it plays.

## The three day-0 exceptions

At day 0 every figure of the game equals the kit's, except the figures the design lists. Rush Week lists three, because its two lots stand in stock on day 0:

| Figure | The kit's | Rush Week's | Why it differs |
|---|---|---|---|
| `units` | 122,783 | 123,333 | The two lots add 550 units to the stock. |
| `lots` | 120 | 122 | The two lots are two more lots. |
| `expiringShare` | 52.6 percent | 52.4 percent | The two lots do not expire within 21 days of day 0, so the share of units that do falls. |

Every other figure is the kit's: the 54 lots and 64,569 units that expire within 21 days, the lots and units already expired, the 16 parts with their next-expiring lots, and each supplier's counts of on-time and
delivered trucks. A figure that moves and is not listed fails the day-0 test (`OcuRush.Test.RushWeek`), and so does a listed figure that does not move.

## How to make the same data again

The same kit, design and seed give the same bytes. To make Rush Week's data again:

1. Take the kit at its pinned commit (the one at the top of this page) and load it, as the installer does. The installer's profiles `local` and `demo` then activate Rush Week.
2. Run `OcuRush.Install.Installer.ActivateSeason("rush-week")` in the namespace `SC` of an installed instance. It loads the season's content (`content/rush-week/`), asks the generator
   (`OcuRush.Season.Generator`) for the files, and loads the rows that are new. The generator reads no clock and draws no random number.
3. The files are in the container, in the instance's manager directory under `ocurush/season/rush-week/`: the folder `dataset/` holds the kit's 17 files with Rush Week's rows added at their
   ends, and the folder `additions/` holds only the six files that have Rush Week's rows, each with the kit's header line and those rows. The generator also gives the hash of the whole data set, which is
   the same on every run.

Two runs with the same inputs write files that are byte for byte the same, and a changed design field changes them. The seed, 1218, is kept with the design and changes no row yet, because every row
of the season is designed.
