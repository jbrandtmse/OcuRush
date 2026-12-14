# OcuRush API

The page calls only `/ocurush/api`. The routes hold no session and set no cookie; the game routes take a seat token in a header (see "The seat"), and only `POST /scenes/<sceneId>/choice` reads a request body. Every answer is JSON with camelCase keys. This file lists the routes that exist today; the others the page will need are added with the stories that build them.

## Routes

| Method and path | What it does | Answer |
| --- | --- | --- |
| `GET /health` | Says the server is up and ready, and how busy it is. `ready` is true once the start duty has finished for this start of the server (see "A restart"). `weatherMode` is `live` or `recorded`. `seat` is `free` or `taken`, judged by the seat's idle rules without changing anything, and `queue` is the number of places that wait. `logFull` is true while the engine log has stopped writing rows. It counts as no seat activity. | `200` `{"status": "ok", "version": "<release version>", "ready": true, "weatherMode": "live", "seat": "taken", "queue": 2, "logFull": false}` |
| `POST /seat` | Joins the game: takes the seat if nobody has it and nobody waits, otherwise a place at the end of the queue. When the seat is free but the turn is busy, the visitor gets the first place, and a later request hands the seat over. With the token of a seat or place that has not ended, it answers that seat or place and makes no new token. | `200` `{"token", "seat"}` (no `token` for a seat or place that has not ended) |
| `DELETE /seat` | Gives up the seat, or leaves the queue, for the token in X-OcuRush-Seat. It answers the same when the token names no seat or place. | `200` `{"seat"}` |
| `POST /game` | Starts a new game: the world goes back to the season's starting state, the run number goes up by one and the game is at day 0. It is also accepted while a reset is in progress, because a new game is the way out of a reset that stopped. Started while the product is still completing a choice's workflow, which takes about 5 seconds and sometimes 10, a new game waits until it has finished. | `200` `{"run", "game"}` |
| `POST /day/advance` | Moves the game to the next day and raises the day's events. First it repairs each earlier choice that was carried out but whose `productStatus` is `actionError`: the server reads the choice's issue from the product. If the product has closed the issue, the choice reads `repaired`. If the issue still waits for its workflow action, the server asks the product again to close it, and the choice reads `repaired` once the product accepts. A choice whose issue is in workflow action error or at any other status, or whose issue the product no longer holds, is left as it is. A choice still not repaired after two advances is left `actionError`. It does not wait for a choice whose confirmation is still `awaiting`. It also fails a `ready` scene whose issue the product no longer holds, unless a choice of that scene is still in flight, that is, its `productStatus` is still `awaiting`. It answers `200` while a scene of the new day is still being raised: the day is then in play until its scenes are settled. If the day is still being raised because an earlier advance stopped part way, the advance finishes raising that day and does not also play the next one: it answers `200` for that day with its events, unless one of the refusals below applies, such as `day-in-play` while a scene of that day is still in play or `season-over` on the season's last day. Before it raises the new day's events, it carries out what earlier choices set for that day; `GET /state` lists them in `overnight`. | `200` `{"run", "game", "events"}` |
| `POST /scenes/<sceneId>/choice` | Chooses an option of a scene of today that is ready. The body is `{"option": "<option id>"}`. The choice is recorded at once and sent to the product within a fraction of a second; the answer does not wait for the product. Posting the same option again is accepted and answers with the decision as it then stands; another option is refused. A moment later the server carries the choice out on the warehouse, and the scene and its decision then read `applied` in the state. If the server has not carried a choice out 15 seconds after it was made, its decision reads `failed`, and the scene can be chosen again with any of its options; the new choice replaces the failed one. If the server cannot carry out the choice of a scene a second time, the scene and its decision read `failed`, and the day goes on without the scene. | `202` `{"run", "scene", "decision"}` |
| `GET /state` | Reads the game and today's scenes. It first settles the day's scenes: a scene whose issue the product has taken into its workflow becomes `ready`, one whose issue did not get there within 10 seconds becomes `failed`, and one whose issue the product did not raise within 10 seconds of the day's start becomes `failed`. | `200` the state (see "The state") |
| `GET /lots/next/<itemId>` | Finds the lot of the item `<itemId>` to pack next, by the rule in "The next good lot". It needs no seat. Query parameters, both optional: `asOf` and `minDays`. | `200` `{"itemId", "asOf", "minDays", "lot"}` |

A `GET` to any path other than `/health`, `/state` and `/lots/next/<itemId>` answers `404` `not-found`, also `GET /game`, `GET /day/advance`, `GET /scenes/<sceneId>/choice` and `GET /lots/next` with no item id. `POST`, `PUT`, `PATCH` or `DELETE` to a path and method that are not listed above answers `405` `method-not-allowed`, for example `PUT /game`, `PUT /scenes/<sceneId>/choice`, `POST /lots/next/<itemId>` or `POST /health`. An `OPTIONS` or `HEAD` request is answered by the web framework itself, with no JSON body.

## Answers

- `run` is the run number: a whole number that goes up by one with every new game.
- `game` is `{"season": "<season id>", "day": <whole number>, "date": "<YYYY-MM-DD>"}`: the season being played, the game day (0 before the first advance) and the game date.
- `events` is an array of `{"id": "<event uid>", "kind": "<event kind>"}`, one for each event of the day the advance made.
- `seat` is `{"status", "position"}`: status is `seated` for the visitor who has the seat, `queued` for a visitor in the queue and `none` for a visitor with neither; position is the place in the queue (1 is next) while queued, and `null` otherwise. For the seated visitor it also holds `idleNotice`: `{"passesIn": <whole seconds>}` while the idle notice runs (see "The seat"), else `null`.
- `teaser` (in the queue's answer to `GET /state`) is the address of the demo's teaser video when the install has one, else `null`. The page shows it as a link under the queue line and never plays it.
- `token` is the seat token, sent once.
- `scene` is the id of the scene the choice names, and `decision` is the scene's decision as the state shows it (see "A scene"): `{"status": "pending", "productStatus": "awaiting", "outcome": null, "option": {"id", "letter"}}` for a choice just made.

For example, in `fixture-3day` a new game started when the run number was 2 answers `{"run": 3, "game": {"season": "fixture-3day", "day": 0, "date": "2026-12-11"}}`. The first advance after it answers day 1, its date and the day's events. New keys may be added to an answer; a key is not renamed or removed without changing this file.

## The seat

One player plays at a time. A visitor joins with POST /seat and gets a seat token, which every later request carries in the header X-OcuRush-Seat; the page keeps it in the tab's sessionStorage. The queue holds at most 20 visitors; one more is answered 503 queue-full.

POST /game, POST /day/advance and POST /scenes/<sceneId>/choice need the seat's token and answer 423 not-seated without it; the error then also holds position, the visitor's place in the queue (1 is next), or null when the token names no place.

GET /state with the seat's token answers the game. Without it, it answers the queue: seat with the visitor's place and the phase queue, and nothing of the game being played; that answer is never busy. If the seat is free and someone waits, the read first tries to hand the seat over (see below). It does not wait for its turn: when the turn is busy, it leaves the handover to a later request. A read whose handover gives the seat to the visitor who asked is then answered as a read with the seat's token.

When the new game a handover starts fails, nobody gets the seat, and the handover is not tried again for 30 seconds; requests in that time get the queue.

A request to POST /seat, DELETE /seat, GET /state, POST /game, POST /day/advance or POST /scenes/<sceneId>/choice that carries a token counts as activity for that token, also when it is refused or answered busy. GET /lots/next/<itemId> and GET /health do not count, and neither does a choice whose body is answered 400 bad-request, because it is refused before the seat is checked. The seat ends when its player gives it up with DELETE /seat, or after 3 minutes with no activity while someone waits in the queue, otherwise after 30 minutes with no activity. While its tab is visible, the page that has the seat reads the state when 30 seconds have passed since its last request, so a player reading a scene keeps the seat; while its tab is hidden, it sends nothing. A page waiting in the queue reads the state every 5 seconds, also while its tab is hidden.

While someone waits, a holder who makes no game action for 5 minutes is given a notice: the holder's next request answers `seat.idleNotice` with `{"passesIn": 60}`, and the seat passes to the first visitor in the queue 60 seconds later, with the same new game as above, unless the holder makes a game action first. A game action is a request to POST /game, POST /day/advance or POST /scenes/<sceneId>/choice with the seat's token, also when it is refused after the seat is checked (a choice answered 400 bad-request does not count); a read of the state, a heartbeat and a request to POST /seat never count. When nobody waits there is no notice and no limit on game actions.

A place in the queue ends after 2 minutes with no request that counts as activity for its token, or with DELETE /seat.

Before the next visitor gets the seat, the server starts a new game exactly as POST /game does: the world goes back to the season's starting state, so every player starts a fresh game at the beginning of the season. A visitor who finds the seat free also gets a new game first.

A token is a random string of 43 letters, digits, - and _. The server keeps only a hash of it and never writes it to a log. A header that is not such a string counts as no token. GET /lots/next/<itemId> and GET /health need no seat.

## A restart

A game never survives a start of the server. At every start of the production, which an instance start also is, the engine gives its service user a new password, clears the seat and the queue, starts a new game unless the game is already at day 0, and purges the engine log of rows older than 3 days. `GET /health` answers `ready` false until it has done that, so the next visitor is seated at day 0 of a new game.

## Errors

An error is `{"error": {"code": "<kebab-case code>", "message": "<plain words>"}}` with the status below.

| Status | Code | When | Message |
| --- | --- | --- | --- |
| `409` | `reset-in-progress` | A reset is running or stopped, and the route is `POST /day/advance`, `POST /scenes/<sceneId>/choice` or `GET /lots/next/<itemId>`. If the reset stopped, `POST /game` starts a new game and ends it. | The game is being reset; try again when the reset has finished. |
| `423` | `not-seated` | `POST /game`, `POST /day/advance` or `POST /scenes/<sceneId>/choice` without the seat's token. The error also holds `position` (see "The seat"). | You do not have the seat. Join the game to play. |
| `503` | `queue-full` | `POST /seat` while 20 visitors wait. | The queue is full. Try again later. |
| `409` | `busy` | Another request is still using the game. The request waited about 5 seconds and changed nothing. | Another change to the game is still running; try again in a moment. |
| `409` | `day-in-play` | `POST /day/advance` while a scene of the day has neither been carried out (`applied`) nor `failed`. | Today's scenes are not settled yet, so the day cannot advance. |
| `409` | `no-game` | `POST /day/advance` when there is no game. | There is no game yet, so there is no day to advance. |
| `409` | `no-game` | `GET /state` or `POST /scenes/<sceneId>/choice` when there is no game. | There is no game yet. |
| `409` | `no-game` | `GET /lots/next/<itemId>` without `asOf` when there is no game and no season is active. | There is no game yet. |
| `400` | `bad-request` | The body of `POST /scenes/<sceneId>/choice` is not `{"option": "<option id>"}`: it is missing, is not JSON, is not an object, or has no `option` that is a non-empty string. | The request could not be understood. |
| `400` | `bad-request` | The item id of `GET /lots/next/<itemId>` is not 1 to 50 letters, digits, dots, hyphens or underscores. | The item id must be 1 to 50 letters, digits, dots, hyphens or underscores. |
| `400` | `bad-request` | `asOf` is given and is not a real date written `YYYY-MM-DD` from 2000-01-01 to 2099-12-31. | The asOf date must be a real date written YYYY-MM-DD, from 2000-01-01 to 2099-12-31. |
| `400` | `bad-request` | `minDays` is given and is not a whole number from 0 to 365. | The minDays value must be a whole number of days from 0 to 365. |
| `400` | `no-such-option` | The scene has no option with the id that `POST /scenes/<sceneId>/choice` names. | This scene has no such option. |
| `404` | `not-found` | `POST /scenes/<sceneId>/choice` names no scene of today. | There is no such scene today. |
| `404` | `not-found` | `GET /lots/next/<itemId>` finds no good lot of the item, or the warehouse does not stock it. | No lot of this item in stock expires more than minDays days after the asOf date. |
| `409` | `not-ready` | The scene of `POST /scenes/<sceneId>/choice` is not open for a choice: the day is not open, the scene is neither `ready` nor `applied`, or the product no longer holds the scene's issue. | This scene is not open for a choice. |
| `409` | `choice-made` | `POST /scenes/<sceneId>/choice` names another option than the one already chosen for the scene, while that choice is `pending` or `applied`. The decision does not change. | Another option was already chosen for this scene. |
| `409` | `season-over` | `POST /day/advance` after the season's last day. | The season is over: its last day has been played. |
| `409` | `game-moved-on` | The game changed while the day was being prepared. | The game moved on while the day was being prepared, so the day was not advanced. |
| `404` | `not-found` | A `GET` to any path other than `/health`, `/state` and `/lots/next/<itemId>`. | There is no such route. |
| `405` | `method-not-allowed` | A `POST`, `PUT`, `PATCH` or `DELETE` that is not one of the routes. | This route does not take that method. |
| `500` | `server-error` | Any other failure. No detail of it is sent. | The server could not answer. |

A `409` never moves the game to a new day. `busy` and `reset-in-progress` run nothing. `GET /state` is also served while a reset is in progress: its phase is then `resetting`. The refusals of `POST /day/advance` (`day-in-play`, `no-game`, `season-over`, `game-moved-on`) may follow the work that finishes the day that was already played, such as raising its issues, settling its scenes and the repair of an earlier choice's `productStatus`. Requests that change or read the game are served one at a time; `GET /state` waits its turn and may answer `busy`. A GET /state answered with the queue is never answered busy; such a read waits its turn only when it still held the seat as it arrived (see "The seat"). `GET /lots/next/<itemId>` does not wait its turn and is never answered `busy`.

A `500` may follow a change that was already made: an advance can fail after the game has moved to the new day, and a new game can stop part way and leave a reset in progress (another `POST /game` ends it). So a `500` does not mean that nothing changed.

## The next good lot

`GET /lots/next/<itemId>` answers task 2: which lot of this item should be packed next? It needs no seat and no sign-in. It only reads: it changes nothing in the game or in the product. Like every call the game makes to the product, the read is recorded in the game's call log, which a new game clears.

- It reads the warehouse's stock from the product at the moment of the call. The game packs from the same stock.
- A lot is good when it holds some stock and the date it expires is more than `minDays` days after `asOf`. A lot that has already expired, or that expires on or before that day, is skipped. Of the item's good lots, the answer is the one that expires first. Lots that expire at the same moment are taken in order of their uid. The game packs by the same rule, in the same order.
- `asOf` is a date written `YYYY-MM-DD`, from 2000-01-01 to 2099-12-31. Without it, the route uses the game date, or the season's day-0 date when there is no game yet. `asOf` moves only the date the rule is applied on: the stock is always the stock as it stands now.
- `minDays` is a whole number of days from 0 to 365. It is 21 when left out.
- An empty `asOf=` or `minDays=` counts as left out.
- The item id is matched exactly, so upper and lower case differ. An item the warehouse does not stock answers `404`, the same as an item with no good lot.
- The route does not wait for other requests. An answer given while a day is being advanced may show the stock from just before or just after that day's step.

The answer is `{"itemId", "asOf", "minDays", "lot"}`: the item id, and the date and days the rule was applied with. The lot is `{"uid", "productId", "siteLocationId", "quantity", "expirationDate", "daysLeft"}`: its uid, item and location as the product holds them; the units in stock, a whole number; when it expires, as the product gives it (ISO 8601 UTC with `Z`); and the whole days from `asOf` to the date it expires. For example, at day 0 of `fixture-3day`, `GET /ocurush/api/lots/next/PART010?asOf=2026-12-11&minDays=21` answers:

```json
{"itemId": "PART010", "asOf": "2026-12-11", "minDays": 21, "lot": {"uid": "6742eed0-28ce-41d8-9e13-4f691b079fe2", "productId": "PART010", "siteLocationId": "LOC-WARE-001", "quantity": 1804, "expirationDate": "2027-01-03T11:24:00Z", "daysLeft": 23}}
```

## The state

`GET /state` answers `{"seat", "game", "scenes", "board", "result", "weather", "overnight", "dashboard"}`. `tests/contract/state-shape.json` is the same shape in a machine-readable form (JSON Schema): it lists the keys a reader may rely on and the values of the fixed lists. New keys may be added to the state; a key is not renamed or removed without changing this file and the shape file together.

- `seat` is the visitor's seat (see "Answers").
- `game` is `{"season", "day", "date", "phase"}`: the season being played, the game day (0 before the first advance), the game date (`YYYY-MM-DD`) and the phase.
- `scenes` is an array with one entry for each scene of the game's day, in the order of their ids; `[]` at day 0, while a reset is in progress and when the day has no scene.
- `board` is `null` until every scene of the day is settled (carried out or failed). From then on it is the day's board `{"day", "date", "figures"}`, made once and kept until the next advance. If the server cannot make the board, `board` stays `null` and the day can still be advanced. The server tries once on each read of the state, at most three times for the day, and records the first failure in its log. Each figure is `{"slot", "label", "value", "text", "source"}`, in this order:
  - `today`: the sum of the day's ledger lines;
  - `sales`, `stock`, `fees` and `purchases`: each account's sum so far this game;
  - `score`: the season's starting score (`rules.score.start`) plus the sum of every ledger line;
  - `share`, `onTime` and `delivered`: the product's on-time KPI over all suppliers.

  The ledger figures are the product's KPI `OcuRushLedger` over the ledger cube. Its source names the KPI call and field, or the rule.
- `result` is `null` until the season's last day is settled, and it stays `null` when the board of that day cannot be made. Then it is `{"season", "lines", "figures"}`: `lines` is `[{"id", "text"}]` (`end`, `score`, `madeOf`, `suppliers`), each a plain line filled from `figures`. `figures` are the board's figures without `today`: `score`, `sales`, `stock`, `fees`, `purchases`, `share`, `onTime` and `delivered`, with `days`, `first`, `last` and `start` added, each `{"slot", "value", "text", "source"}`.
- `weather` is `null` at day 0, while a reset is in progress and when the game day has no reading. Otherwise it is `{"date", "peakHumidity", "threshold", "damp", "mode", "source", "fetchedAt", "peakAt", "fallback", "text"}`: the game date, the day's peak humidity as a whole percent, the season's damp-air line (`null` when the season has none), whether the peak is at or above that line, how the reading was made (`live` or `recorded`), the address of the forecast, when it was fetched (ISO 8601 UTC with `Z`), the hour of the peak, the code of the fallback when a recorded sample stood in for the live forecast (`null` otherwise), and `text`, the plain line for a day with no damp air, its humidity figures shown with a percent sign, for example "peaks at 82% humidity, under the 88% line" (`null` on a damp day and when the season has no damp-air line). The humidity scene's text shows its `peak` and `threshold` figures the same way, for example "peaks at 93%".
- `overnight` is `null` at day 0 and while a reset is in progress. Otherwise it is `{"day", "date", "consequences"}`: the game day and date, and what earlier choices brought about overnight, before the day's events, in the order of the scenes that made them (`[]` when nothing came back that night). A consequence is `{"scene", "option", "verb", "decidedOn", "text", "figures", "ledger"}`: the id of the scene whose choice made it, the option chosen, the effect's verb, the game date the choice was made on, the plain line that says what happened, its figures (`{"slot", "value", "text", "source"}`, as in a scene's `real.figures` without `label`) and the uids of the ledger lines it wrote. A consequence that came to nothing, such as a write-off of a lot with no units left, is not listed. A consequence that cannot be applied makes the advance fail; after two such failures it is marked failed, recorded in the server's log and not listed, and the next advance goes on without it.
- `dashboard` is the link to the warehouse dashboard: a path on the instance's web port, which the page shows on the result screen, or `null` when the install profile stores no link. Only a `local` install stores one, so it is `null` on the `demo` and `test` profiles, and in the queue's view.

### The phase

`phase` is one of these, by the first rule that fits:

| Phase | When |
| --- | --- |
| `queue` | The request does not carry the seat's token. The state is then the queue's: game is the active season at day 0 on its day-0 date, scenes is [], and board, result, weather, overnight and dashboard are null. |
| `resetting` | A reset stopped part way and `POST /game` has not ended it yet. The state then has no scenes and the server asks the product nothing. |
| `dayStart` | The game is at day 0, or the day's issues are still being raised, or a scene of the day is still `raising` or `raised`. |
| `scenes` | The day is open, no scene is `raising` or `raised`, and at least one scene is `ready` (waiting for a choice). |
| `outcome` | The day is open, every scene of it `applied` or `failed`, or it has none, and it is not the season's last day. |
| `seasonEnd` | The same, on the season's last day. |

### A scene

A scene is `{"id", "kind", "status", "message", "art", "mood", "text", "options", "decision", "real"}`.

- `id` is the scene's id, which is the uid of the day's event. `kind` is `supplier`, `expiry` or `humidity`.
- `status` is `raising`, `raised`, `ready`, `applied` or `failed`. `applied` means the choice made for the scene has been carried out. `message` is the plain words that say why a scene `failed`, and `""` otherwise.
- `art`, `mood`, `text` and `options` come from the scene's composed view and are `null` until it is written. `text` is `{"situation", "stakes", "recommendation"}`. `options` is an array of `{"id", "letter", "label"}` in the order of the content, with the letters `A`, `B` and `C`. An option does not carry its outcome.
- `decision` is `{"status", "productStatus", "outcome", "option"}`. Before a choice every member is `null`. After one, `option` is `{"id", "letter"}` of the chosen option, `status` is `pending`, `productStatus` is `awaiting` and `outcome` is `null`. Once the server has carried the choice out on the warehouse, `status` is `applied` and `outcome` is the chosen option's outcome in plain words; until then `outcome` is `null`. `status` is `failed` when the choice was not carried out within 15 seconds; the scene then stays `ready`, and the day cannot advance until a new choice of it is `applied`, unless the product no longer holds the scene's issue (see `POST /day/advance`). If the server cannot carry out the choice of a scene a second time, the decision and the scene both read `failed`, and the day can advance. `productStatus` is the product's confirmation of the choice: `awaiting` while the server waits for it; `confirmed` once the product has closed the scene's issue, usually about 5 seconds after the choice and sometimes 10; `actionError` when the product marks the issue's workflow action as an error, or still has not closed it 20 seconds after it completed the choice's workflow; and `repaired` once a later `POST /day/advance` has found the issue closed or has had the product close it.

### The `real` block of a scene

`real` shows what the product holds for the scene. It is `{"issue", "kpi", "figures", "rules", "calls", "dayCalls", "weather"}`. The page's "What is real here" panel shows it as it is.

- `issue` is `null` while the scene has no issue. Otherwise it is `{"uid", "status", "kpi"}`: the issue's uid, its status in the product (`open`, `workflow` and so on) and the name of the KPI that raised it. When the product holds no such issue, `status` and `kpi` are `null`.
- `kpi` is `null` when there is no issue or the product names no KPI for it. Otherwise it is `{"name", "value", "watchingThreshold", "warningThreshold"}`: the KPI's current value as the product answers it (`null` when it answers none) and the two thresholds of its definition. It also has `"asOf"` (a real date, `YYYY-MM-DD`, UTC) when the KPI counts something the product works out from the real clock, and has no such key otherwise.
- `figures` is an array of `{"slot", "label", "value", "text", "source"}`, the figures the server composed for the scene, one for each slot of its kind, the game date among them (`[]` before the view is written). `label` is the figure's words, such as "Value at cost". `value` is a string or a number. `source` says where the figure comes from: a product record read (`{"method", "path", "field"}`) or a rule of the game (`{"rule", "from"}`, the rule in words and the product paths it reads). A figure whose value the product works out from the real clock also has `"asOf"`, a real date (`YYYY-MM-DD`, UTC); no figure of the game has it today.
- `rules` is an array of `{"id", "text"}`, the rules of the game that apply to the scene's kind, each worded by the server with its numbers filled in from the season's rules, such as the damp-air line, or from the engine's own rule, such as the days of good stock. They are the game's own rules, not something the product holds. It is present for every scene, also before its view is written.
- `calls` is the scene's own calls to the product, in the order they were made: `{"method", "path", "status", "ms"}`, with the HTTP status and the milliseconds the call took.
- `dayCalls` is the same list for the calls of the day that belong to no scene of that day: those with no event uid, such as the reads of the world step and the raise of the day's KPI issues, and those whose uid names no scene of that day: the product reads of a later effect on the day it runs (they carry the uid of the earlier scene that set it) and the reading of a dry day's weather (an event with no scene).
- `weather` is `null` for a scene that has no weather, and for a humidity scene until its view is composed. For a humidity scene it is then `{"mode", "fetchedAt", "source", "peakAt", "fallback"}`: how the day's reading was made (`live` or `recorded`), when its forecast was fetched (ISO 8601 UTC with `Z`), the address of that forecast, the hour of the peak, and the code of the fallback when a recorded sample stood in for the live forecast (`null` otherwise).

The state's own reads of the product (the issue, the KPI value, the KPI definition and the day's weather reading) are not in either list, so they do not change them. A read of the state first settles the day's scenes, and while a scene is still `raised` that can add the scene's own settling reads to its `calls`. The KPI, and the issue's status except as said next, are read from the product on every request. While a choice's `productStatus` is `awaiting` or `actionError`, `issue` is not read from the product: it is the server's own copy, taken when the choice was made and kept up to date as the server checks for the product's confirmation (for example `workflow`, then `workflow action triggered`, then `closed`). Once `productStatus` is `confirmed` or `repaired`, the issue is read from the product again.

### Example

The state of day 1 of `fixture-3day` once its scenes are ready, trimmed: the day's humidity scene is left out, the texts are cut, the figures and the calls are shortened, the uids are shortened and the day's calls are left empty.

```json
{
  "seat": {"status": "seated", "position": null},
  "game": {"season": "fixture-3day", "day": 1, "date": "2026-12-14", "phase": "scenes"},
  "scenes": [
    {
      "id": "OCR-3-D1-expiry-1",
      "kind": "expiry",
      "status": "ready",
      "message": "",
      "art": "short-dated-shelf",
      "mood": "urgent",
      "text": {"situation": "...", "stakes": "...", "recommendation": "..."},
      "options": [
        {"id": "whole-lot-markdown", "letter": "A", "label": "..."},
        {"id": "whole-lot-donate", "letter": "B", "label": "..."},
        {"id": "whole-lot-keep", "letter": "C", "label": "..."}
      ],
      "decision": {"status": null, "productStatus": null, "outcome": null, "option": null},
      "real": {
        "issue": {"uid": "...", "status": "workflow", "kpi": "OcuRushExpiry"},
        "kpi": {"name": "OcuRushExpiry", "value": 1, "watchingThreshold": 0, "warningThreshold": 1},
        "figures": [
          {"slot": "units", "label": "Units in the lot", "value": 1804, "text": "1,804", "source": {"method": "GET", "path": "/api/SC/scdata/v1/productinventories/...", "field": "quantity"}},
          {"slot": "date", "label": "Game date", "value": "2026-12-14", "text": "December 14, 2026", "source": {"rule": "the game date", "from": []}}
        ],
        "rules": [
          {"id": "good-stock", "text": "A lot is good stock while it expires more than ... days after the game date."},
          {"id": "expiring-lot", "text": "The scene is about the largest lot that stopped being good stock on this game day."}
        ],
        "calls": [
          {"method": "GET", "path": "/api/SC/scdata/v1/products/PART010", "status": 200, "ms": 6.2}
        ],
        "dayCalls": [],
        "weather": null
      }
    }
  ],
  "board": null,
  "result": null,
  "weather": {
    "date": "2026-12-14", "peakHumidity": 93, "threshold": 88, "damp": true, "mode": "recorded",
    "source": "https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly", "fetchedAt": "2026-12-06T10:57:29Z",
    "peakAt": "2026-12-07T05:00:00Z", "fallback": null, "text": null
  }
}
```
