# OcuRush API

The page calls only `/ocurush/api`. The routes are unauthenticated, hold no session and set no cookie, and none of them reads a request body. Every answer is JSON with camelCase keys. This file lists the routes that exist today; the others the page will need are added with the stories that build them.

## Routes

| Method and path | What it does | Answer |
| --- | --- | --- |
| `GET /health` | Says the server is up. | `200` `{"status": "ok", "version": "<release version>"}` |
| `POST /game` | Starts a new game: the world goes back to the season's starting state, the run number goes up by one and the game is at day 0. It is also accepted while a reset is in progress, because a new game is the way out of a reset that stopped. | `200` `{"run", "game"}` |
| `POST /day/advance` | Moves the game to the next day and raises the day's events. | `200` `{"run", "game", "events"}` |

A `GET` to any path other than `/health` answers `404` `not-found`, also `GET /game` and `GET /day/advance`. `POST`, `PUT`, `PATCH` or `DELETE` to a path and method that are not listed above answers `405` `method-not-allowed`, for example `PUT /game` or `POST /health`. An `OPTIONS` or `HEAD` request is answered by the web framework itself, with no JSON body.

## Answers

- `run` is the run number: a whole number that goes up by one with every new game.
- `game` is `{"season": "<season id>", "day": <whole number>, "date": "<YYYY-MM-DD>"}`: the season being played, the game day (0 before the first advance) and the game date.
- `events` is an array of `{"id": "<event uid>", "kind": "<event kind>"}`, one for each event of the day the advance made.

For example, in `fixture-3day` a new game started when the run number was 2 answers `{"run": 3, "game": {"season": "fixture-3day", "day": 0, "date": "2026-12-11"}}`. The first advance after it answers day 1, its date and the day's events. New keys may be added to an answer; a key is not renamed or removed without changing this file.

## Errors

An error is `{"error": {"code": "<kebab-case code>", "message": "<plain words>"}}` with the status below.

| Status | Code | When | Message |
| --- | --- | --- | --- |
| `409` | `reset-in-progress` | A reset is running or stopped, and the route is not `POST /game`. If the reset stopped, `POST /game` starts a new game and ends it. | The game is being reset; try again when the reset has finished. |
| `409` | `busy` | Another request is still changing the game. The request waited about 5 seconds and changed nothing. | Another change to the game is still running; try again in a moment. |
| `409` | `day-in-play` | `POST /day/advance` while a scene of the day is not settled. | Today's scenes are not settled yet, so the day cannot advance. |
| `409` | `no-game` | `POST /day/advance` when there is no game. | There is no game yet, so there is no day to advance. |
| `409` | `season-over` | `POST /day/advance` after the season's last day. | The season is over: its last day has been played. |
| `409` | `game-moved-on` | The game changed while the day was being prepared. | The game moved on while the day was being prepared, so the day was not advanced. |
| `404` | `not-found` | A `GET` to any path other than `/health`. | There is no such route. |
| `405` | `method-not-allowed` | A `POST`, `PUT`, `PATCH` or `DELETE` that is not one of the routes. | This route does not take that method. |
| `500` | `server-error` | Any other failure. No detail of it is sent. | The server could not answer. |

A `409` never moves the game to a new day. `busy` and `reset-in-progress` run nothing. The refusals of `POST /day/advance` (`day-in-play`, `no-game`, `season-over`, `game-moved-on`) may follow the work that finishes the day that was already played, such as raising its issues and settling its scenes. Requests that change the game are served one at a time.

A `500` may follow a change that was already made: an advance can fail after the game has moved to the new day, and a new game can stop part way and leave a reset in progress (another `POST /game` ends it). So a `500` does not mean that nothing changed.
