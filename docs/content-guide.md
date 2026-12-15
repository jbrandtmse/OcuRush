# Writing a season

A season is the story one game plays: the days, the rules, and the scenes the player meets. You write it as JSON files in a
folder, the game loads it, and a play-through checks that the whole season can be played. This guide says what goes in the files,
which words the game knows, how to keep figures out of the text, and how to put an edited season into a running game.

The lists below, the fields of each table with whether they are required and their limits, and the numbers this guide gives are read from
the code that enforces them, and `tests/ci/content-guide.test.sh` fails when they and the code disagree. The plain-word descriptions beside
them are not compared by that test. If you want a word the lists do not have (a new verb, slot, condition or event kind), that is a change to the
engine, never an edit to the content.

## A season is a folder

A season is a folder inside `content/`. Its name is the season's id.

```
content/
  art-ids.json              the art ids a scene may name
  weather/                  recorded weather, shared by the seasons
    nws-2026-12-07.json
  fixture-3day/             one season; the folder name is the season id
    season.json             the season: days, design, rules, the scenes it lists
    scenes/
      supplier-late-truck.json    one file for each scene, named by the scene's id
    playthrough.json        the play-through's report; the gate writes it, never you
```

- `season.json` and one file in `scenes/` for each scene the season lists are the whole season. The season folder holds nothing else except
  `playthrough.json`; there, and only there, a file or folder whose name starts with a dot is ignored. Any other file is a fault.
- Every file in `scenes/`, also one whose name starts with a dot (such as `.DS_Store`), must be the JSON file of a scene the season lists, and
  every listed scene must have its file.
- `playthrough.json` is the report of the last time the season was played through. You do not write it. The content gate
  (`ci/content-gate.sh`, see "Before you save") writes it when the play-through passes, and it carries the hash of the season, the hash of the
  art ids and the weather samples the season was played with, and the hash of the engine it was played on.
- The recorded weather of the days lives in `content/weather/`, outside the season folder, so that two seasons can use the same sample.
  Each sample is a recorded hourly forecast. A season names the sample it uses for each day in its `design.weather` list.

## The season file

`season.json` is one JSON object. The game refuses a field that is not in these tables. The tables list each field, what it holds,
whether it must be there, and its limits.

The last column of each field table in this guide, `JSON type`, is the JSON type the field must have: `string`, `integer` (a JSON number with no fraction part, so `"5"` and `1.5` are refused), `boolean` (`true` or `false`), `object`, `array of objects` or `array of strings`. A value of another type is a fault: `The value must be a string.`, `The value must be an integer.`, `The value must be true or false.`, `The value must be a JSON object.` or `The value must be a JSON array.` A null gives `The value must not be null.`

Ids (the season's, a scene's, an option's, a weather sample's) are lowercase kebab-case: lowercase letters and digits, joined by single
dashes, starting with a letter. The season's id equals the name of its folder.

The days count up after `dayZero`. `dayZero` is the date of the starting state, and the first entry of `days` is game day 1. Every date is
a real date written `YYYY-MM-DD`, and each date in `days` is later than the one before it and later than `dayZero`.

The design's id prefix (`idPrefix`) is 2 to 4 capital letters, and it is not `OCR`, which the game's own rows use.

### The season object

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `id` | The season's id. It equals the folder's name. | yes | up to 64 characters | string |
| `title` | The season's title, as the player reads it. | yes | up to 1000 characters | string |
| `literal` | `true` when the title may hold digits. | no | | boolean |
| `dayZero` | The date of day 0, the starting state. | yes | a date, up to 10 characters | string |
| `days` | The days after day 0, in order. The number of days is the length of this list. | yes | | array of objects |
| `design` | What the season generator reads. | yes | | object |
| `rules` | The game's rules for this season. | yes | | object |
| `scenes` | The ids of the season's scenes, in the order the season declares them. | yes | up to 64 characters each | array of strings |

### A day

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `date` | The day's game date. | yes | a date, up to 10 characters | string |
| `label` | The day's name as the player reads it, for example `Monday`. | yes | up to 1000 characters | string |
| `literal` | `true` when the label may hold digits. | no | | boolean |

### The design

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `seed` | The generator's seed. | yes | at least 0 | integer |
| `idPrefix` | The prefix of the ids the generator makes. | yes | up to 4 characters | string |
| `forecasts` | The demand-plan rows the season adds, in the order the generator numbers them. | no | | array of objects |
| `trucks` | The trucks the season adds, each with its purchase order, in the order the generator numbers them. | no | | array of objects |
| `lots` | The lots the season adds to the stock at day 0, in the order the generator numbers them. | no | | array of objects |
| `lateTrucks` | The trucks that may run late: trucks in transit that the kit holds, and the season's own `trucks`. | no | | array of objects |
| `exceptions` | The day-0 figures the season changes from the kit's, each with its reason. | no | | array of objects |
| `slipsPerDayMin` | The fewest trucks that slip on each game day. Give it with `slipsPerDayMax`, or not at all. With the `humidity` rule, a slip range also needs a humidity scene with only day conditions on every day (check 10 of "What the loader checks"). | no | at least 0 | integer |
| `slipsPerDayMax` | The most trucks that slip on each game day. | no | at least 0 | integer |
| `weather` | The recorded weather sample of each game day. A season with no entry has no humidity reading. | no | | array of objects |

The generator keeps every row of the kit as it is and adds the rows of the design after them. Every id it writes starts with the design's `idPrefix`, a
dash, a two- or three-letter kind and a number of three digits counted from 1 in the order of the list: `<idPrefix>-DP-<nnn>` for a forecast,
`<idPrefix>-SS-<nnn>` for a truck (its line is `<idPrefix>-SS-<nnn>-10`), `<idPrefix>-PO-<nnn>` for the purchase order of a truck (its line is
`<idPrefix>-PO-<nnn>-10`) and `<idPrefix>-LOT-<nnn>` for a lot. The same kit, design and seed give the same files, byte for byte. The seed is kept
with the design and changes no row yet, because every row is designed.

A season that gives a slip range makes the play-through fail a game day on which a number of trucks outside the range slip. The slips of a day are
counted from the day's `supplier` scene, so a season with a range must let that scene happen: its `maxScenesPerDay` is at least the number of event kinds the season raises.
A season with a range is a designed week, and it keeps at least one of the three kinds of scene (`supplier`, `expiry` and `humidity`) away from every day: a day that raises all three fails the play-through. The play-through checks this in recorded weather only. In live weather a damp day can raise all three kinds, and nothing faults it. A sample under the humidity threshold is needed only on a day that has both a crossing lot and a listed truck due, because that day's truck can slip and damp air would then raise all three kinds. On a day with a crossing lot and no slip, damp air is allowed: Gingerbread Week's Monday (day 1) is a damp crossing day: its sample peaks at 93, at or above the line of 88, a lot crosses the expiry line, and no listed truck slips, so Monday raises `expiry` and `humidity` and no more.

### A forecast

The generator writes each forecast to the product's demand plan as `<idPrefix>-DP-<nnn>`, numbered from 1 in the order of the list.

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `product` | The uid of a product the kit holds. | yes | up to 64 characters | string |
| `location` | The uid of a location the kit holds. | yes | up to 64 characters | string |
| `start` | The first day of the forecast, later than `dayZero`. | yes | a date, up to 10 characters | string |
| `days` | How many days the forecast covers. | yes | at least 1 | integer |
| `quantity` | The forecast quantity. | yes | at least 1 | integer |

### A designed truck

The generator writes each truck as a shipment in transit of the part to the location, shipped on day 0 and due at 09:00 on `eta`, and the
purchase order that the truck fills, with one line each. The order and its line are worth the quantity at the kit's unit cost of the part. The
supplier's scenes act on that order. A truck carries one part.

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `supplier` | The uid of a supplier the kit holds. | yes | up to 64 characters | string |
| `carrier` | The uid of a carrier the kit holds. | yes | up to 64 characters | string |
| `location` | The uid of a location the kit holds, where the truck delivers. | yes | up to 64 characters | string |
| `eta` | The day the truck is due, later than `dayZero`. | yes | a date, up to 10 characters | string |
| `part` | The uid of a part the kit holds. | yes | up to 64 characters | string |
| `quantity` | The units on the truck. | yes | at least 1 | integer |

### A designed lot

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `part` | The uid of a part the kit holds. | yes | up to 64 characters | string |
| `location` | The uid of a location the kit holds, where the lot stands. | yes | up to 64 characters | string |
| `quantity` | The units in the lot. | yes | at least 1 | integer |
| `expires` | The day the lot expires, later than `dayZero`. | yes | a date, up to 10 characters | string |

### A day-0 exception

At day 0 the game equals the kit's figures, except the ones the design lists here. A figure that moves and is not listed fails the day-0 test, and so does a
listed figure that does not move. A season that adds a lot moves the stock figures, so it lists them.

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `figure` | The figure that differs, one of the day-0 figures below. It is listed once. | yes | up to 64 characters | string |
| `because` | Why it differs, in words. It is narrative text, so it holds no digit. | yes | up to 1000 characters | string |

### A late truck

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `shipment` | The uid of a kit shipment that is in transit, or of one of the design's own trucks (`<idPrefix>-SS-<nnn>`, a number of the design's `trucks`). On the day it would land, the slip rule decides whether it slips, and it slips at most once. A truck is listed once. | yes | up to 64 characters | string |

### A weather day

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `date` | The game day's date. It is a day of the season. | yes | a date, up to 10 characters | string |
| `sample` | The name of the recorded sample, a kebab-case id. The file is `weather/<sample>.json`. | yes | up to 64 characters | string |

When the list is not empty, every day of the season has exactly one entry.

### The rules

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `maxScenesPerDay` | The most scenes one game day may produce. The installer also gives the production's scene and choice items their jobs from it: twice this number, and never fewer than 3. | yes | at least 1 | integer |
| `slip` | The rule for the late trucks. Without it no truck slips, and the design lists no late truck. | no | | object |
| `humidity` | The damp-air rule. Without it no scene of the kind `humidity` may be listed. | no | | object |
| `score` | The score rule. A season that lists scenes needs it. | no | | object |

### The slip rule

A truck of `lateTrucks` slips when its supplier's on-time share is under `threshold`.

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `threshold` | The on-time share, in whole percent, under which a listed truck slips. | yes | 1 to 100 | integer |
| `days` | How many days a slipped truck is put back, counted from its due day. | yes | at least 1 | integer |

### The humidity rule

A day is damp when its humidity peak is at or above `threshold`. Damp air spoils the parts in `items`.

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `threshold` | The peak humidity, in whole percent, at or above which a day is damp. | yes | 77 to 100 | integer |
| `items` | The uids of the parts that damp air spoils. At least one. | yes | up to 32 characters each | array of strings |

### The score rule

The score starts at `start` and moves by what the player's choices make or cost.

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `start` | The starting score, in whole dollars. | yes | at least 0 | integer |

### An example season

This is `content/gingerbread-week/season.json`, whole. It is a designed week: its design gives a slip range and the recorded weather of each day, and its `scenes` list is in the order the game tries them.

```json
{
  "id": "gingerbread-week",
  "title": "Gingerbread Week",
  "dayZero": "2026-12-11",
  "days": [
    {"date": "2026-12-14", "label": "Monday"},
    {"date": "2026-12-15", "label": "Tuesday"},
    {"date": "2026-12-16", "label": "Wednesday"},
    {"date": "2026-12-17", "label": "Thursday"}
  ],
  "design": {
    "seed": 1217,
    "idPrefix": "GW",
    "forecasts": [
      {"product": "PROD004", "location": "LOC-WARE-001", "start": "2026-12-16", "days": 1, "quantity": 1200},
      {"product": "PROD004", "location": "LOC-WARE-001", "start": "2026-12-17", "days": 1, "quantity": 1200}
    ],
    "trucks": [
      {"supplier": "SUP-0003", "carrier": "CAR002", "location": "LOC-WARE-001", "eta": "2026-12-17", "part": "PART005", "quantity": 400}
    ],
    "lateTrucks": [
      {"shipment": "822ba292-11dc-4e01-a12c-ea9845c23082"},
      {"shipment": "99571a54-2447-4517-bc51-04cd31d803c3"},
      {"shipment": "134ab82d-db77-45ec-9a0f-82aed5a5c664"},
      {"shipment": "GW-SS-001"}
    ],
    "slipsPerDayMin": 0,
    "slipsPerDayMax": 2,
    "weather": [
      {"date": "2026-12-14", "sample": "nws-2026-12-07"},
      {"date": "2026-12-15", "sample": "nws-2026-12-08"},
      {"date": "2026-12-16", "sample": "nws-2026-12-08"},
      {"date": "2026-12-17", "sample": "nws-2026-12-07"}
    ]
  },
  "rules": {"maxScenesPerDay": 6, "slip": {"threshold": 89, "days": 2}, "humidity": {"threshold": 88, "items": ["PART005", "PART006"]}, "score": {"start": 100000}},
  "scenes": [
    "supplier-tuesday",
    "supplier-wednesday-rushed-again",
    "supplier-wednesday",
    "supplier-thursday",
    "expiry-monday",
    "expiry-tuesday",
    "expiry-wednesday",
    "humidity-monday",
    "humidity-thursday-dried",
    "humidity-later"
  ]
}
```

Every value has the JSON type its table gives: `seed` is an integer, `dayZero` a string, `days` an array of objects and `rules` an object.

## A scene file

`scenes/<scene-id>.json` is one JSON object, and the file's name is the scene's id plus `.json`. A scene says when it happens (`on`), what
the player reads, and the options the player chooses from. A scene has 2 or 3 options.

### The scene

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `id` | The scene's id. It equals the file's name without `.json`. | yes | up to 64 characters | string |
| `on` | The event kind and the conditions that make an event this scene. | yes | | object |
| `art` | The scene's art, one of the art ids below. | yes | up to 64 characters | string |
| `mood` | The scene's mood, one of the moods below. | yes | up to 64 characters | string |
| `situation` | What is happening. | yes | up to 1000 characters | string |
| `stakes` | What is at stake. | yes | up to 1000 characters | string |
| `recommendation` | What the game recommends. | yes | up to 1000 characters | string |
| `literal` | `true` when the three texts may hold digits. | no | | boolean |
| `options` | The options the player chooses from. | yes | | array of objects |

### The trigger

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `kind` | The event kind, one of the event kinds below. | yes | up to 64 characters | string |
| `when` | The conditions an event must all meet. Without them the scene matches every event of the kind. | no | | array of objects |

A season lists its scenes in `scenes`, and the order matters: for an event, the game takes the first scene of the event's kind, in the order of `scenes`, whose conditions all hold. List a gated or narrower scene before its kind's catch-all; a scene listed after the catch-all of its days never occurs, and the play-through fails and names it as unreachable.

### A condition

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `condition` | The condition's name, one of the conditions below that the scene's event kind allows. | yes | up to 64 characters | string |
| `value` | The condition's value, a whole number. Give it to a condition whose "Takes" below is `value`, and to no other. | no, but needed by every condition that takes a value | at least 0 | integer |
| `option` | The id of an option of the season. Give it to a condition whose "Takes" below is `option`, and to no other. | no, but needed by every condition that takes an option | up to 64 characters | string |

### An option

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `id` | The option's id. It is unique in the season. | yes | up to 64 characters | string |
| `label` | What the player clicks, as the player reads it. | yes | up to 1000 characters | string |
| `outcome` | What happened after the player chose it. | yes | up to 1000 characters | string |
| `literal` | `true` when the label and the outcome may hold digits. | no | | boolean |
| `effects` | What the option does. Without effects it changes nothing. | no | | array of objects |

### An effect

An effect is a verb and the parameters that verb takes, and no others. The verbs and their parameters are in the vocabularies below.

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `verb` | The verb, one of the verbs below that the scene's event kind allows. | yes | up to 64 characters | string |
| `share` | A percentage of the event's lot (parameter type `percent`). | no | | integer |
| `price` | A percentage of the lot's unit cost (parameter type `percent`). | no | | integer |
| `fee` | A fee as a percentage of the cost of the event's truck or lot (parameter type `percent`). | no | | integer |
| `after` | A later effect's delay in game days (parameter type `days`). | no | | integer |
| `overnight` | A later effect's overnight line. | no | up to 1000 characters; the loader holds it to 512 (see the digit rule) | string |

A later effect is an effect of one of the later verbs below. It carries `after` and `overnight` together, and it is not applied when the
choice is carried out but on the day that many days after the decision's day. The overnight line is shown in that night's summary.

### An example scene

This is `content/fixture-3day/scenes/supplier-late-truck.json`, whole.

```json
{
  "id": "supplier-late-truck",
  "on": {"kind": "supplier"},
  "art": "late-truck-bay",
  "mood": "tense",
  "situation": "A truck from {supplier} carrying {units} units of parts was due on {due}. It is now expected on {arrives}.",
  "stakes": "Its parts are worth {worth} at cost. {supplier} has delivered {delivered} trucks, {onTime} of them on time, and its on-time score stands at {share}.",
  "recommendation": "Rush the truck only if the parts cannot wait.",
  "options": [
    {"id": "late-truck-wait", "label": "Wait for the truck", "outcome": "The truck stays on the road and is expected on {arrives}.", "effects": []},
    {"id": "late-truck-rush", "label": "Pay to rush it in today", "outcome": "The truck arrives today, {date}, and its parts go into stock. The rush costs a fee.", "effects": [{"verb": "expedite-truck", "fee": 10}]},
    {"id": "late-truck-reorder", "label": "Cancel it and buy elsewhere", "outcome": "The truck is canceled, and the same parts are bought from another source. They arrive today at a higher price, and canceling costs a fee.", "effects": [{"verb": "cancel-truck", "fee": 5}, {"verb": "reorder-elsewhere", "fee": 20}]}
  ]
}
```

Every figure in it, the units, the dates, the worth and the counts, is a slot in braces. The text itself holds no digit.

## A weather sample

A weather sample is the file `content/weather/<sample>.json`: a recorded hourly forecast from the National Weather Service, trimmed to the fields below. It keeps the shape of the service's answer (`properties.periods`), so the game reads a live forecast and a recorded one the same way. The loader refuses a field that is not in these tables, so a forecast answer that you copy whole, with the service's other fields, has to be trimmed to them first. A season names its samples in `design.weather`, and several days, and several seasons, may name one.

### A weather sample

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `source` | The address the forecast was fetched from. It starts with `https://api.weather.gov/`. | yes | up to 128 characters | string |
| `fetchedAt` | When the forecast was fetched, in UTC. | yes | up to 20 characters | string |
| `coordinates` | The point the forecast is for, written `lat,lon`. | yes | up to 32 characters | string |
| `properties` | The forecast. | yes | | object |

### The sample's properties

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `updateTime` | When the service last updated the forecast, as the service wrote it. | no | up to 32 characters | string |
| `generatedAt` | When the service generated the answer, as the service wrote it. | no | up to 32 characters | string |
| `periods` | The hourly periods, in order. | yes | | array of objects |

### An hourly period

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `number` | The period's number in the forecast. | no | at least 1 | integer |
| `startTime` | The start of the hour, with its offset from UTC. | yes | up to 25 characters | string |
| `endTime` | The end of the hour, with its offset from UTC. | yes | up to 25 characters | string |
| `relativeHumidity` | The relative humidity of the hour. | yes | | object |

### A humidity value

| Field | Holds | Required | Limit | JSON type |
|---|---|---|---|---|
| `unitCode` | The unit of the value. It is `wmoUnit:percent`. | yes | up to 32 characters | string |
| `value` | The relative humidity, in whole percent. | yes | 0 to 100 | integer |

### An example sample

This is `content/weather/nws-2026-12-07.json` with its first period only. A real sample holds at least 24 hourly periods, one for each hour.

```json
{
  "source": "https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly",
  "fetchedAt": "2026-12-06T10:57:29Z",
  "coordinates": "40.2641,-76.7954",
  "properties": {
    "updateTime": "2026-12-06T09:35:58+00:00",
    "generatedAt": "2026-12-06T10:57:29+00:00",
    "periods": [
      {"number": 20, "startTime": "2026-12-07T00:00:00-05:00", "endTime": "2026-12-07T01:00:00-05:00", "relativeHumidity": {"unitCode": "wmoUnit:percent", "value": 93}}
    ]
  }
}
```

The loader words the faults of the formats like this: `The time must be written YYYY-MM-DDTHH:MM:SSZ.` for `fetchedAt`, `The time must be written YYYY-MM-DDTHH:MM:SS+HH:MM.` for `startTime` and `endTime`, `The coordinates must be two numbers with at most 4 decimal places, written lat,lon.` for `coordinates`, and `The unit must be wmoUnit:percent.` for `unitCode`.

A recorded day reads the sample's first 24 periods, whatever their dates, and takes the highest `value` of them as its peak. The day is damp when that peak is at or above the humidity rule's `threshold`.

A sample you add is named in `ASSETS.md`, as its path in backticks: `tests/ci/repo.test.sh` fails when a sample in `content/weather/` is not named there.

## Which scene an event becomes

Each game day the game looks for three kinds of event, one for each kind of scene.

- `supplier`: a truck of `lateTrucks` that slips on the day it is due. The slip rule decides whether it slips.
- `expiry`: a lot that stops being good stock on the day, one that was good stock the day before and is not on the day. The game's rule for good stock is: "A lot is good stock while it expires more than 21 days after the game date."
- `humidity`: a day whose peak humidity is at or above the humidity rule's `threshold`.

A day has at most one event of each kind. When several trucks slip, or several lots stop being good stock, they are one event, and its scene is about the lead one. The game's words for the lead are:

- for `supplier`: "The scene is about the late truck with the most units."
- for `expiry`: "The scene is about the largest lot that stopped being good stock on this game day."
- for `humidity`: "The scene is about the largest good lot of the parts the season lists for damp air."

The game then takes the first scene of the event's kind whose conditions hold (see "The trigger"). The loader counts one scene for each kind that a day can raise and refuses a day that could raise more than `maxScenesPerDay` (check 9 of "What the loader checks"). An event that matches no scene stops its advance (check 10).

## The vocabularies

The game knows these words and no others. The loader refuses any name that is not in its list. Each list is a table under its own heading.

### Event kinds

A scene's `on.kind` is one of these.

| Kind |
|---|
| `supplier` |
| `expiry` |
| `humidity` |

### Day-0 figures

| Figure |
|---|
| `units` |
| `lots` |
| `expiredLots` |
| `expiredUnits` |
| `expiringLots` |
| `expiringUnits` |
| `expiringShare` |
| `items` |
| `nextLots` |
| `onTime` |

The stock figures count the lots of the stock at day 0: the units and the lots, the lots and units already expired, the lots and units that expire within 21 days of day 0
(`expiringLots` and `expiringUnits`, and `expiringShare`, their units in percent of all units, to one decimal), the number of parts (`items`) and the next-expiring lot of each part
(`nextLots`). `onTime` is each supplier's count of on-time and delivered trucks.

### Moods

| Mood |
|---|
| `calm` |
| `tense` |
| `urgent` |

### Conditions

A condition goes in a scene's `on.when`. A day condition holds on game days counted from game day 1, the first day after day 0: a condition
with the day bound `from` holds from its value on, and one with the day bound `to` holds up to its value, both days included. The
others read the event: `units-at-least` holds when the event's lot has at least the value in units, and `days-left-at-most` holds when it has at most the
value in days left before it expires. `option-chosen` reads the player's earlier choices: it holds when, on an earlier day of the same game, the player chose the option it names
and the game carried the choice out. A choice made on the event's own day, one still waiting and one that failed do not count. Use it to write a scene that depends on
an earlier choice.

The column "Takes" says what the condition's object holds besides its name: a `value`, a whole number, or an `option`, the id of an option of the season.

| Condition | Event kinds | Day bound | Takes |
|---|---|---|---|
| `day-at-least` | every kind | from | value |
| `day-at-most` | every kind | to | value |
| `units-at-least` | `expiry` | none | value |
| `days-left-at-most` | `expiry` | none | value |
| `option-chosen` | every kind | none | option |

### Slots

A slot is a name in braces, `{name}`, that the game fills with a figure or a name when it shows the text. A scene's texts and its
options' texts may use the slots of the scene's event kind and the slots of the row `*`, which every kind has.

| Event kind | Slots |
|---|---|
| `*` | `date` |
| `expiry` | `item`, `lot`, `units`, `expiresOn`, `daysLeft`, `value`, `nextLot`, `nextUnits`, `nextExpiresOn`, `nextDaysLeft` |
| `supplier` | `supplier`, `units`, `worth`, `due`, `arrives`, `onTime`, `delivered`, `share` |
| `humidity` | `peak`, `threshold`, `forecast`, `fetchedAt`, `source`, `item`, `lot`, `units`, `value`, `expiresOn` |

### What each slot shows

A scene's page lists its figures, each under a label. The label belongs to the slot, and a slot of the row `*` has the same label for every kind.

| Event kind | Slot | Label |
|---|---|---|
| `*` | `date` | Game date |
| `expiry` | `item` | Product |
| `expiry` | `lot` | Lot |
| `expiry` | `units` | Units in the lot |
| `expiry` | `expiresOn` | Expires on |
| `expiry` | `daysLeft` | Days left |
| `expiry` | `value` | Value at cost |
| `expiry` | `nextLot` | Next good lot |
| `expiry` | `nextUnits` | Units in the next good lot |
| `expiry` | `nextExpiresOn` | Next good lot expires on |
| `expiry` | `nextDaysLeft` | Days left on the next good lot |
| `supplier` | `supplier` | Supplier |
| `supplier` | `units` | Units on the truck |
| `supplier` | `worth` | Value at cost |
| `supplier` | `due` | Was due |
| `supplier` | `arrives` | Now arrives |
| `supplier` | `onTime` | Deliveries on time |
| `supplier` | `delivered` | Deliveries counted |
| `supplier` | `share` | On-time share in percent |
| `humidity` | `peak` | Peak humidity |
| `humidity` | `threshold` | Damp-air line |
| `humidity` | `forecast` | Forecast used |
| `humidity` | `fetchedAt` | Forecast fetched at |
| `humidity` | `source` | Forecast address |
| `humidity` | `item` | Product |
| `humidity` | `lot` | Lot |
| `humidity` | `units` | Units in the lot |
| `humidity` | `value` | Value at cost |
| `humidity` | `expiresOn` | Expires on |

The later slot `amount`, which only an overnight line may use, shows what the later effect cost.

### Verbs

An effect names one of these verbs. A verb is allowed for the event kinds in its row, and an effect carries exactly the parameters in its
row, each with the type shown in brackets.

| Verb | Event kinds | Parameters | What it does |
|---|---|---|---|
| `sell-lot` | `expiry` | `share` (percent), `price` (percent) | Sells that share of the event's lot at that percent of its unit cost. |
| `write-off-lot` | `expiry` | `share` (percent) | Removes that share of the lot from stock. |
| `donate-lot` | `expiry` | `share` (percent) | Gives that share of the lot away; the units leave stock and no money comes in. |
| `expedite-truck` | `supplier` | `fee` (percent) | Pays to rush the event's late truck in today. |
| `reorder-elsewhere` | `supplier` | `fee` (percent) | Buys the truck's parts from another source, to arrive today. |
| `cancel-truck` | `supplier` | `fee` (percent) | Cancels the late truck, which then never lands. |
| `dry-lot` | `humidity` | `fee` (percent) | Runs the dehumidifiers over the lot for a fee. |
| `sell-damp-lot` | `humidity` | `share` (percent), `price` (percent) | Sells that share of the damp lot at that percent of its unit cost. |

### Parameter ranges

A parameter is a whole number inside its type's range, both ends included.

| Type | Smallest | Largest |
|---|---|---|
| `percent` | 1 | 100 |
| `days` | 1 | 7 |

### Later verbs

Only these verbs may carry `after` and `overnight`. The value of `after` is of the type `days`.

| Verb |
|---|
| `write-off-lot` |
| `dry-lot` |

A later effect must fall due inside the season. The loader takes the last game day on which the scene can occur, read from the scene's day conditions alone (only day conditions bound a scene, so a scene behind `option-chosen` is bounded by its day conditions or, with none, by the season's last day), and refuses the effect when that day plus `after` is past the season's last day, at the effect's `after`: `On day <d> this later effect would fall due on day <n>, after the season's last day, day <last>, so it would never be applied.` Bound the scene with a `day-at-most` condition, or lower `after`.

### Later slots

The overnight line of a later effect may use these slots only.

| Slot |
|---|
| `date` |
| `item` |
| `lot` |
| `units` |
| `amount` |

### Art ids

A scene's `art` is one of these ids. The list is `content/art-ids.json`.

| Art id |
|---|
| `late-truck-bay` |
| `short-dated-shelf` |
| `damp-dock-door` |
| `packing-line` |
| `season-result` |
| `candy-cane` |
| `gingerbread-cookie` |
| `chocolate-santa` |
| `gift-basket` |

## Numbers in text: the digit rule and `literal`

The text you write holds no digit. Figures, dates and counts come from slots, so that the text stays true when the game's numbers
change, and the game writes the number in its own format. A digit outside a slot is a fault: write a slot, or mark the object `"literal": true`.

The loader checks these texts. The slot form `{name}` is allowed only where the table says so. Text inside `{...}` is not searched for digits.

| Object | Text fields | Slots |
|---|---|---|
| Season | `title` | no |
| Day | `label` | no |
| DayZeroException | `because` | no |
| Scene | `situation`, `stakes`, `recommendation` | yes |
| Option | `label`, `outcome` | yes |

- Where slots are not allowed, the season's title, a day's label and a day-0 exception's reason, a brace is a fault.
- Where slots are allowed, each slot must be one of the scene's event kind (or of every kind), and the braces must balance.
- `"literal": true` exempts only the object that carries it. A scene's `literal` covers the scene's three texts and not its options, and each option
  has its own `literal`. It is not inherited. The play-through report lists every literal field, so that a reviewer can see where figures were written by hand.
- An effect's `overnight` line is always checked: it holds no digit, it uses only the later slots above, and no `literal` can exempt it. An overnight line is at most 512 characters long, before and after its slots are filled.

## What the loader checks

The loader reads every file and collects every fault with its file and its JSON path, then reports them all together. When there is a fault,
nothing is loaded and nothing changes. The checks, in this order:

1. Files: the season folder and its `season.json` exist, each listed scene has its file, every file of `scenes/` is listed and is a JSON file, and nothing else is in the season folder except `playthrough.json`. Each file holds a JSON object, and `art-ids.json` an array of unique kebab-case strings.
2. Shape: no unknown field, no missing required field, the right JSON type, no `null`, no empty required string, no string over its length limit, no whole number outside its range.
3. Ids: lowercase kebab-case; the season's id equals its folder, a scene's id equals its file name, and scene ids and option ids are unique in the season.
4. Dates: real dates, with the days not empty and strictly ascending after `dayZero`.
5. The id prefix is 2 to 4 capital letters and is not `OCR`. Each forecast starts on a real date later than `dayZero`, and so does each designed truck's `eta` and each designed lot's `expires`. No late truck is listed twice, a late truck of the form `<idPrefix>-SS-<nnn>` is one of the design's `trucks`, and late trucks need a slip rule. Each exception names a day-0 figure once, and its reason holds no digit. A slip range names both ends or neither, and its least is not above its most. The humidity rule lists at least one part, a scene of the kind `humidity` needs the humidity rule, and the humidity rule needs at least one scene of that kind. A season that lists scenes needs the score rule.
6. Each scene has 2 or 3 options.
7. Vocabulary: the event kind, the mood and the art id are listed, each condition is allowed for the kind, holds the `value` or the `option` its "Takes" says and not the other, and an `option` is the id of an option of the season, each verb exists and is allowed for the kind, and an effect has exactly its verb's parameters, each inside its type's range. A later effect has `after` and `overnight` together, `after` within the range of `days`, and an overnight line of the later slots only.
8. Text: slots, braces and digits, as the digit rule says.
9. No day can produce more scenes than `maxScenesPerDay`, counting one scene per event kind.
10. On each day, each kind that has a scene on that day has one whose only conditions are day conditions. The loader does not check a kind that has no scene on a day: an event of that kind then stops its advance with `The event <uid> matches no scene of the season <id>, so the day was not advanced.` There is one exception, for a designed week: a season whose design gives a slip range and whose rules give the humidity rule is refused when some day has no humidity scene. The fault names the first such day, `Day <d> has no humidity scene whose only conditions are day conditions. A season with a slip range and a damp-air rule needs one on every day, because live weather can bring damp air on any day.` The play-through plays recorded weather only, so it cannot find this itself. A day whose humidity scenes all have another condition gets the per-day fault of this check instead, and a season with no slip range is not held to this rule.
11. Later effects: each later effect falls due on or before the season's last day, counted from the last day its scene can occur (see "Later verbs").
12. Weather: each entry of `design.weather` is a day of the season, no day has two, every day has one when the list is not empty, and each sample name is kebab-case and has a file `weather/<name>.json`. A sample file must name its source (an address starting `https://api.weather.gov/`), its fetch time and coordinates, at least 24 hourly periods with times, and humidity in percent.

## Reloading a season

A running game takes an edited season without a rebuild. Run, from the repository root:

```
ci/content-reload.sh <container> <seasonId>
```

`<container>` is the name or id of a running container that holds an OcuRush install, and `<seasonId>` is a folder of the content folder that
has a `season.json`. The script copies the art ids, the weather and that one season into the container, loads the season, starts a new game and plays
the season through. It never starts, stops or removes a container.

- `OCR_CONTENT_DIR` names the content folder on your machine. It defaults to the repository's `content/`.
- `OCR_CONTENT_RELOAD_TIMEOUT` is how many seconds the reload may take (default 420). A reload that runs past it fails.

| Exit | Meaning |
|---|---|
| 0 | The season was loaded and its play-through passed. The last line is `content-reload: PASS <seasonId>`. |
| 1 | The reload was refused, failed, did not finish in time, or the play-through did not pass. |
| 2 | The arguments are wrong (the container name is not valid, or the season has no `season.json`), or the timeout is not a positive number. A usage line is printed and no docker call is made. |

What the reload does depends on what you changed:

- It refuses while a player holds the seat. Wait for the seat to be free.
- Edits to scenes and rules alone keep the game's dataset, and the reload takes the new text and rules and starts a new game. On the fixture,
  the whole script, with the play-through, took 43 seconds (measured on a fresh stack).
- A change to the `design` object or to `dayZero` makes the game generate the season's rows again and load them, which is the slower path. A reload of another season, or a stack whose snapshot or product cubes are not current, takes it too. The game's target for loading a season (`ActivateSeason`, without the play-through) is 30 seconds.
- The play-through runs after either, and the reload passes only when it passes.
- A reload that passes leaves a new game at day 0, ready to play.

The report of the play-through stays in the container. The play-through's result and one line for each fault are printed, then the literal fields and each timing with its three slowest steps. Writing
`content/<season>/playthrough.json` in the repository is the content gate's job, not the reload's.

### Every way to load a season

A season gets into a game in one of these ways. `ActivateSeason` is the one path that makes a season active. The install step always runs it, and a reload runs it unless the reload keeps the game's dataset.

- On the stack of the repository's own folder, with the line the README gives:

```
bash ci/content-reload.sh "$(docker compose ps -q iris)" gingerbread-week
```

- On a throwaway stack, with the stack's project name in the `docker compose` call:

```
bash ci/content-reload.sh "$(docker compose -p ocr-<story-key>-<purpose> ps -q iris)" <seasonId>
```

- In an `iris session` in the namespace `SC`, which is what the script runs: `OcuRush.Install.Installer.ReloadSeason(id, contentDir, report)`. `id` is the season's id, `contentDir` is the folder inside the container that holds `art-ids.json`, `weather/` and the season (empty: the `content/` folder the instance was installed with), and `report` is the play-through's report, which the call fills in. It holds the turn, loads the season, starts a new game and plays the season through. `report` is an output argument: pass it as `.report`.
- `OcuRush.Install.Installer.ActivateSeason(id, contentDir, replace)`. The install step runs it for the season its profile names, `OcuRush.Install.Installer.SEASONS`, which is `local:rush-week,demo:rush-week,test:fixture-3day`. `ReloadSeason` runs it with `replace` 1 when the reload cannot keep the game's dataset. With `replace` 0 it stops where the rows of another season are present, and with 1 it removes them first.

## Cutting days

A season is cut to fewer days by a content edit alone. This is the edit that cuts Rush Week to its first three days:

- In `season.json`, keep the first three entries of `days` and of `design.weather`.
- Remove `rules.humidity`, because the loader requires a damp-air scene for that rule, and the cut removes every damp-air scene of Rush Week.
- Remove from `scenes` in `season.json`, and delete from `scenes/`, the scenes that occur only on days 4 and 5: `supplier-thursday`, `supplier-friday`, `humidity-friday-dried` and `humidity-friday`. Remove `humidity-thursday` too, though it is allowed on days 1 to 4 (live weather can be damp early in the week): in a three-day season its latest day is day 3, and the later effect of `thursday-damp-dry` (`after` 1) would fall due on day 4, after the last day, which the loader refuses.
- Change nothing else. The late trucks listed for days 4 and 5 stay, because they never land in a three-day game.

The loader then finds no fault, and the reload's play-through passes with every game played for three days. `OcuRush.Test.RushWeekCut` makes this edit on a scratch copy and plays it. A cut that needs a change to the engine, and not only to the content, is not a content edit.

## Before you save

Before you commit a season, play it through on a throwaway stack with the content gate:

```
ci/content-gate.sh <stack> <season>
```

It plays the season through the real product and, on a pass, writes `content/<season>/playthrough.json`. Then `ci/gate.sh content` checks that each
season's report exists, passed, and was played on the season's folder as it is now and on the engine as it is now. A change to `content/art-ids.json`
or to a weather sample the season names also makes its report stale. `ci/gate.sh content` lists each season's literal fields and
its three slowest steps of each timing against its target, and fails a timing past twice its target. Run `ci/gate.sh content` before you save.

The first `playthrough.json` of a new season has no report to start from, and the gate plays the stack's active season. Make the new season the active one first, by `ci/content-reload.sh` on a running stack or by the install profile's season (`Installer.SEASONS` names it), and then run the content gate, which writes the season's first `playthrough.json`.

To play a season through on a throwaway stack of your own, run this from the repository root, with the `local` install profile and a cap of 2 CPUs:

```
OCR_STACK_PROFILE=local OCR_STACK_CPUS=2 bash ci/stack.sh up <story-key> <purpose>
bash ci/content-reload.sh "$(docker compose -p ocr-<story-key>-<purpose> ps -q iris)" <season>
bash ci/content-gate.sh ocr-<story-key>-<purpose> <season>
bash ci/stack.sh down ocr-<story-key>-<purpose>
```

The stack is named `ocr-<story-key>-<purpose>`, where `<story-key>` and `<purpose>` are two names of your own and each matches `[a-z0-9][a-z0-9-]*`. At most two such stacks exist at once, the content gate refuses any other name, and the stack's ports are bound to 127.0.0.1, so only your own machine reaches it. Take the stack down when you are done.

The play-through also checks the facts of each day of each game, right after the day's advance: when the design gives a slip range, a day on which fewer or more trucks slip
than the range allows fails with `Day <d> of game <g> (<date>) had <n> slips; the design asks for <min> to <max>.`, and a part of the day's expiry scene (a part with a lot crossing the expiry line) that has no good lot left fails with
`Day <d> of game <g> (<date>): the part <item> has a lot crossing the expiry line and no good lot left.` (`<g>` is the game's run number.) So every path the options open must keep the range and
a good lot of each crossing part. When the design gives a slip range, a day that raises a `supplier`, an `expiry` and a `humidity` scene together also fails, with
`Day <d> of game <g> (<date>) raised a late truck, an expiring lot and damp air together; a designed week keeps one of the three away.` A season with no range, such as a small test season, is not held to it.

When a day's scenes are not ready after its advance, the play-through advances again, and the report then fails with `Day <d> of game <g> needed <n> more advance(s) before every scene was ready; a player's page does not advance again, so a player would have seen the scene fail.`

A report that passes still fails the gates when a later effect was applied in no game: `ci/content-gate.sh` prints `4. the later effect of the option <id> was applied in no game; nothing was copied`, and `ci/gate.sh content` prints `content: <season>: the later effect of the option <id> was applied in no game`.

The play-through refuses to run, plays nothing and writes nothing when the game holds a copy of the season that was loaded from other files than the folder it is asked to play holds now
(`The active season '<id>' was loaded from other files than <folder> holds, so the play-through refused to run. Nothing was played or written.`). A reload changes the active season but not the stack's installed `content/` folder, and the content gate plays that folder. Build the stack from the folder you are about to save, reload it with `ci/content-reload.sh` if it is not yet active, then run `ci/content-gate.sh`. The content
gate gives up the seat it took when it ends, and it stops with `3. the stack's seat is taken: queued at position <n>; free it and run again` when the stack's seat is held by a player.

The play-through plays the season in at most 20 games and at most 5 minutes. The first game takes, in each scene, the option taken least so far. A scene behind
`option-chosen` can occur only in a game that took the named option on an earlier day, so the play-through then plays a game that takes the named options at their
first chance, and does so for a scene that depends on a choice that depends on a choice. If a limit ends the search before every scene was seen, the play-through fails
and its message about each scene it did not see says which limit it was. If a seen scene still has an option untaken, the play-through fails and names the option.

## What fails a play-through

The play-through fails, and the content gate writes no report, when it finds a fault. "Before you save" quotes some of the faults. Here are more, as the class words them, with `<...>` for each value:

- An option that no game took: `The option <option> of the scene <scene> was never taken.`
- A scene that no game reached: `The scene <scene> is unreachable: <reason>.` When a limit ended the search early, the reason ends with one of `The search stopped after <games> games, its limit, before every path was tried.` or `The search stopped after <seconds> s, its limit of 300 s, before every path was tried.`
- A scene that failed on its day: `The scene <scene> (<kind>, day <day>) failed: <message>`
- A timing past its limit: `The timing <timing> reached <seconds> s, past its limit of <limit> s.`

### The timings

A timing fails when its slowest step is past its limit, which is twice its target.

| Timing | What it times | Target in seconds | Limit in seconds |
|---|---|---|---|
| `advanceToReady` | The advance to the next day, until every scene of the day is ready. | 2 | 4 |
| `clickToApplied` | A click on an option, until its decision reads applied. | 0.5 | 1 |
| `reset` | The reset to a new game. | 1 | 2 |

The advance timing counts the whole advance, and a day with three scenes waits 2 s or more of it in the product's queue: the product starts one analysis a second, and the analyses of a day were started 1.00 s apart, so the queue alone takes half of the 4 s limit or more. Keep a recorded day to two scenes. Each wait of a three-scene day below was measured, and the section named is in `docs/handoff/platform-facts.md`:

- 2.19 to 2.37 s, in `## The advance and the reset (measured, Story 6.2c)`
- 2.05 to 3.01 s, in `## Timings on slower CPUs (measured, Story 8.2b)`
- 2.404 to 3.013 s, in `## The hosted runner and the demo host (measured, Story 8.2c)`
