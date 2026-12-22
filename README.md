# OcuRush

## TL;DR

**OcuRush** is a browser game built on InterSystems Supply Chain Orchestrator (SCO). You run CrunchCo's gift-basket warehouse through the holiday rush, one day at a time. It is made for Sam, the warehouse manager in the contest's scenario, and for the people Sam has to get ready for the rush.

**Would Sam use this on a Monday morning?** Yes, as the first ten minutes of the week. Sam or a new shift lead plays the coming week and meets Sam's three problems (a late supplier, expiring stock, damp air) as real SCO issues on the contest's CrunchCo data, then walks onto the floor with those calls already thought through. Play the week before you work it.

[Play the demo](https://demo.ocurush.com/ocurush/) | [How to play](#how-to-play-in-one-minute) | [The four tasks](#the-four-contest-tasks) | [What is real](#what-is-real-here) | [Install](#install) | [Bonus Table](#bonus-table)

![A late-truck scene: the receiving bay, the supplier's on-time share in the text, and three choices.](https://github.com/jbrandtmse/OcuRush/blob/main/docs/readme/scene.png?raw=true)

*A late-truck scene. SCO computes the supplier's on-time figures.*

- **The three problems are the game.** A day can bring a late truck, stock close to its expiry date, or damp air on the way. Each one is a real issue that SCO raises from a KPI. Your choice completes the issue's workflow in SCO, and a choice with effects changes the warehouse data that later days play on.
- **The four contest tasks are in it:** a supplier on-time KPI, an API that names the next lot to pack, humidity alerts from a weather forecast, and a warehouse dashboard.
- **You can see what is real.** Every scene has a "What is real here" panel: the product's issue, the KPI that raised it, where each figure comes from, and the calls the game made to SCO.
- **Play it now** at https://demo.ocurush.com/ocurush/, in your browser, with nothing to install. One player plays at a time, and anyone else waits in a short queue.
- **Or install it** with one command: `docker compose up -d --build --wait`.

[Teaser (30 s)](https://www.youtube.com/watch?v=Ejkxns9Mv6c): made by the author with Google Gemini (Veo), AI-generated.

## How to play in one minute

1. Open the [demo](https://demo.ocurush.com/ocurush/). The page takes the seat by itself, or a place in the queue. Press **Next day**.
2. A season is five game days. Each day brings up to three scenes, one for each kind of problem.
3. On your first scene, open **What is real here** to see SCO's side of it.
4. Choose an option. Its cost is not shown beforehand. SCO then takes about five seconds to complete the issue's workflow.
5. The day's board shows what the day cost or earned. The next morning's "Overnight" card shows what earlier choices brought about.
6. After the last day, the season's result shows your score.

![The day's board: the day's ledger total, four ledger sums, the score and the supplier on-time share.](https://github.com/jbrandtmse/OcuRush/blob/main/docs/readme/board.png?raw=true)

*The day's board. Its figures are read through SCO's KPI API.*

**What the score counts.** The score starts at 100,000 and adds every ledger line your choices write: sales, stock change at cost, fees and purchases. Read it as a ledger of what your choices cost, not as a grade: waiting for a late truck or leaving a lot in damp air writes no ledger line. The stakes of waiting are in each scene's text and in the next morning's Overnight card: half of a lot kept on the shelf on Monday is written off on Tuesday.

![The season's result: the score, the starting score and the four ledger sums.](https://github.com/jbrandtmse/OcuRush/blob/main/docs/readme/result.png?raw=true)

*The season's result: a ledger of what your choices cost and earned.*

## The four contest tasks

| Task | SCO feature | Class | Where to see it |
| --- | --- | --- | --- |
| 1. Supplier on-time KPI | The Business KPI `OcuRushSupplierOnTime` over SCO's own `SupplyShipmentCube`, by supplier | `OcuRush.Install.KpiDefinitions`, `OcuRush.Engine.Suppliers` | A late-truck scene quotes its supplier's figures, and the board shows all suppliers together. By supplier: the table below |
| 2. Next-expiring-lot API | A REST route over SCO's inventory records | `OcuRush.Api.Game`, `OcuRush.Engine.Lots` | By `curl`, on the demo (below) or on an install. An expiring-stock scene names the next good lot |
| 3. Humidity alerts | A production item fetches the National Weather Service forecast with Embedded Python. The reading is an SCO record, and the KPI `OcuRushHumidity` raises the issue | `OcuRush.Engine.Weather`, `OcuRush.Engine.Humidity` | A damp-air scene, whose panel shows the forecast's address and fetch time |
| 4. Warehouse dashboard | An IRIS BI dashboard of six scorecards over SCO's cubes and the entry's own | `OcuRush.BI.Dashboard` | The picture under "The warehouse dashboard"; a local install |

Task 2 on the public demo, with nothing installed and no sign-in:

```
curl "https://demo.ocurush.com/ocurush/api/lots/next/PART010?asOf=2026-12-11"
```

On a new game it gives the answer shown under "Try a warehouse task". The stock is that of the game in play, so while someone plays, the lot or its quantity can differ.

Task 1 by supplier at day 0, as SCO rounds it:

| Supplier | On time | Delivered | Share |
| --- | --- | --- | --- |
| Cocoa Ridge Chocolatiers | 247 | 276 | 90% |
| Golden Oven Bakery | 186 | 292 | 64% |
| Harvest Hollow Nut Co. | 240 | 259 | 93% |
| North Pole Confections | 287 | 304 | 95% |
| Prairie Crunch Snacks | 159 | 267 | 60% |
| Ribbon & Box Packaging | 262 | 269 | 98% |

On time means delivered no more than 8 hours after the requested time.

## What is real here

Every scene has a "What is real here" panel. It shows SCO's side of the scene and says which rules are the game's own.

![The "What is real here" panel after a choice: the issue with the status closed, its KPI, the figures with their sources, and the calls to the product.](https://github.com/jbrandtmse/OcuRush/blob/main/docs/readme/what-is-real.png?raw=true)

*The panel after a choice. The issue's status, `workflow` while the scene waited, now reads `closed`.*

- **SCO's own:** the issue (its status, its analysis and options, its workflow); the KPI that raised it, with its value and thresholds; the warehouse records behind the figures (stock, shipments, purchase orders); and the calls the game made to SCO, which the panel lists with their status and time. For damp air, the panel also shows how the forecast was read: live from the National Weather Service, or from a recorded sample.
- **The game's own:** the scene texts and options, with each option's fee or markdown; the rules (a truck the season marks as late slips a day when its supplier's on-time share is under 89 percent; a day is damp when its forecast peaks at 88 percent or more); the day's step, which lands trucks and packs stock in SCO's records; the event tables that the issue KPIs count; the ledger and the score; and the 20 rows Rush Week adds to the supplied data.

The issue KPIs count the game's event rows, not the stock itself: SCO raises one issue for each matching record, and at day 0 a KPI over the inventory would match the 54 lots that expire within 21 days. The [first article](https://community.intersystems.com/post/how-late-truck-becomes-game-event-raising-issues-your-own-kpis-supply-chain-orchestrator) explains this.

The life of one issue:

1. The day's advance (`OcuRush.Engine.Advance`) finds the day's events in SCO's records and writes each one as a row of the game's event tables.
2. It asks SCO to raise the KPI's issues (`POST /api/SC/scbi/v1/kpiissues`) and to analyze the new issue (`.../runissueanalysis/<issue>`).
3. SCO hands the analysis to the entry's process, `OcuRush.Production.SceneProcess`, which writes the scene into the issue's analysis and options and sends a workflow task. The status is `workflow`.
4. Your choice goes to `OcuRush.Production.ChoiceOperation`, which completes the workflow in SCO (`.../completeissueworkflow/<issue>`).
5. The process carries the choice out (`OcuRush.Engine.Choice`) and reports the action's status.
6. SCO closes the issue. The status is `closed`.

## Install

OcuRush runs only on InterSystems Supply Chain Orchestrator. The Docker install brings it along: it builds on the Supply Chain Orchestrator Community Edition image, `containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3`.

Clone this repository, then from its folder run:

<!-- install-commands -->
```
docker compose up -d --build --wait
```
<!-- /install-commands -->

You need Docker with the `docker compose` plugin (v2 or later), on arm64 or amd64 (an Apple silicon Mac, or a Linux machine). The build downloads the supplied data files over HTTPS from raw.githubusercontent.com, so the machine needs internet access. Leave room for the 6.5 GB contest image and about 2.3 GB more in use while it runs. If your Docker needs `sudo`, put it before each `docker` command.

The first run builds the image on top of that Supply Chain Orchestrator image. During the build, the installer fetches the 17 supplied data files at the pinned commit, checks each one against a committed SHA-256 manifest, loads them with the product's own loader, compares every table's row count with the manifest, and rebuilds the product's cubes. If any of that fails, the build stops with a plain message that names the file or table. The command returns when the container is healthy. With the image already pulled, the build took 143 to 262 seconds on the three hosts measured (`docs/handoff/host-timings/`).

When the command returns, open http://127.0.0.1:52773/ocurush/ in your browser to play. Restarting the container starts a new game.

If port 52773 is taken on your machine, pick another one:

```
OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait
```

With `sudo`, put the variable after `sudo`, which drops variables set before it:

```
sudo OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait
```

To remove the container and the image the build made:

```
docker compose down --rmi local
```

## Try a warehouse task

Contest task 2 is an API that names the next lot to pack. With the game installed, ask it which lot of the part PART010 to pack next on the season's day 0, December 11, 2026. It needs no seat and no sign-in:

<!-- task-2-commands -->
```
curl "http://127.0.0.1:52773/ocurush/api/lots/next/PART010?asOf=2026-12-11"
```
<!-- /task-2-commands -->

On a new game, it answers with the lot that expires first among those with more than 21 days left on that date:

<!-- task-2-answer -->
```
{"itemId":"PART010","asOf":"2026-12-11","minDays":21,"lot":{"uid":"6742eed0-28ce-41d8-9e13-4f691b079fe2","productId":"PART010","siteLocationId":"LOC-WARE-001","quantity":1804,"expirationDate":"2027-01-03T11:24:00Z","daysLeft":23}}
```
<!-- /task-2-answer -->

Use your port in place of 52773 if you chose another. The game packs by the same rule. The same call works on the public demo: see "The four contest tasks".

## The warehouse dashboard

On a local install, the season's result screen links to the warehouse dashboard, which shows the state of the warehouse on one screen. The dashboard is also at `http://127.0.0.1:52773/csp/sc/_DeepSee.UserPortal.DashboardViewer.zen?DASHBOARD=OcuRush/Warehouse.dashboard` (use the port you chose in place of 52773).

![The warehouse dashboard in IRIS BI: six scorecards on one screen.](https://github.com/jbrandtmse/OcuRush/blob/main/docs/readme/dashboard.png?raw=true)

*The dashboard on a local install: the score, late sales orders, supplier on-time, stock expiring within 21 days, the day's humidity and its issue, and revenue by product.*

Sign in as `ocurushviewer` with the password `ocurush-dashboard`. The account is a read-only viewer for a local install, and the install's web port is reachable on 127.0.0.1 only.

The link opens the dashboard in a new tab, and the game tab sends nothing while it is hidden. Come back to the game tab within 30 minutes, or within 3 minutes if someone else is waiting for the seat: after that the seat ends. The game tab then still shows the season's result, and taking the seat again starts a new game.

The supplier on-time figure is the product's on-time KPI value as the product rounds it.

## Rush Week: the entry's own dataset

Rush Week is this entry's own dataset. It is five game days, Monday, December 14 to Friday, December 18, 2026, played from the contest's supplied data as of Friday, December 11.

The season generator (`OcuRush.Season.Generator`) adds 20 rows to six of the supplied files, all with the prefix `RW`: four trucks with their lines and purchase orders, two lots and two firm orders. The supplied rows stay as they are.

The game also adds three tables of its own to the product's data model, as custom objects, and plays from them. `RushEvent` holds one row for each late-truck or expiring-stock event of a game day, and a KPI raises one issue for each row. `RushLedger` holds what each decision cost or earned, and the score and the day's board read its total through a KPI. `HumidityReading` holds each game day's humidity, from the live forecast or from the recorded samples in `content/weather/`, and a KPI raises the damp-air issue from it.

The season sets which trucks may slip, which lots cross the 21-day line on which day, and which days are damp. In the recorded weather the play-through uses, every day keeps one of the three kinds of scene away: Monday to Wednesday raise a late truck and an expiring lot, Thursday and Friday a late truck and damp air. In live weather a damp forecast can bring damp air on any day.

[docs/season-dataset.md](https://github.com/jbrandtmse/OcuRush/blob/main/docs/season-dataset.md) lists every row and every figure that moves.

### Gingerbread Week, a second season

Gingerbread Week has four game days, Monday, December 14 to Thursday, December 17, 2026, from the same supplied data as of Friday, December 11. It is a second season in the same game, built with the same generator and loaded the same way.

The generator adds six rows to five of the supplied files, with the prefix `GW`: one truck with its line and purchase order, and two firm orders for the gingerbread house kit basket. It adds no lot, so every figure at day 0 is the supplied data's, with no exception.

Its trouble differs from Rush Week's. Only Cocoa Ridge's trucks run late: two due on Tuesday, one on Wednesday and the designed one on Thursday. The two firm orders, for Wednesday and Thursday, are 1,200 gingerbread house kit baskets each, and they can run two of the basket's parts short by Thursday. The recorded weather is damp on Monday and Thursday and dry on Tuesday and Wednesday. In that weather each day raises two of the three kinds of scene. In live weather a damp forecast can bring damp air on any day.

The install plays Rush Week. To play Gingerbread Week instead, run this from the repository root with the container running and no player holding the seat (it needs bash, docker, tar and jq), and it takes about a minute and a half:

```
bash ci/content-reload.sh "$(docker compose ps -q iris)" gingerbread-week
```

The script loads the season, starts a new game and plays the season through, and it ends with `content-reload: PASS gingerbread-week`. Run it with `rush-week` in place of `gingerbread-week` to go back.

## Install with IPM

On your own Supply Chain Orchestrator instance, OcuRush also installs as an IPM package. It does not install on plain InterSystems IRIS. It needs IPM 0.10.11 (the InterSystems Package Manager), loaded in the namespace %SYS and mapped to every namespace with `zpm "enable -map -globally"`. In an IRIS terminal, in the namespace SC, run:

<!-- ipm-commands -->
```
zpm "install ocurush"
```
<!-- /ipm-commands -->

It installs OcuRush from the community package registry. If `zpm "repo -list"` in SC shows no repository, add the registry first:

```
zpm "repo -r -n registry -url https://pm.community.intersystems.com/"
```

Install it on a fresh instance of the Supply Chain Orchestrator Community Edition image, `containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3`. The install changes the instance: it adds a service user with its roles and a stored credential, web applications without sign-in, production items, KPIs, cubes, a dashboard in the BI library, and the kit's and the season's rows. It also turns on IRIS BI for the product's web application, adds objects and attributes to the product's data model, and gives the game's engine a routine application and SQL privileges. The kit load needs internet access. If the kit tables already hold other rows, the install stops part way. There is no uninstall: to remove OcuRush, remove the instance.

The install has worked when IPM prints `Activate SUCCESS` with no `ERROR!` and the installer's lines include `Install: done`. Then `/ocurush/api/health` on the instance's web port answers with `"status":"ok"` and `"ready":true`, and `/ocurush/` plays the game. Running the command again starts a new game, puts the game's settings back to the install's values and gives the service user a new password.

A package install serves the game's pages (`/ocurush`) and its API (`/ocurush/api`) without sign-in on the instance's own web port. The Docker install binds its port to 127.0.0.1. On your instance, anyone who can reach the web port can play the game and call its API.

The install stops before any of its steps, on purpose, in four cases: in a namespace other than SC, inside a transaction, when UnknownUser holds %All, and when the instance's web server is off or has no port. Its message says what to change.

A package install makes no viewer account. Open the dashboard at `/csp/sc/_DeepSee.UserPortal.DashboardViewer.zen?DASHBOARD=OcuRush/Warehouse.dashboard` on the instance's web port, and sign in with an administrator account of the instance.

## The online demo

Play at https://demo.ocurush.com/ocurush/. There is nothing to sign in to. One player plays at a time, and up to 20 more wait in a queue. Every player starts a new game at the start of the season. While someone is waiting, the seat passes on after 3 minutes without activity, or after 5 minutes without a game action and a one-minute notice. The demo reads the humidity from the National Weather Service forecast for the warehouse, and from a recorded sample when the forecast cannot be read. It has no dashboard link. It shows the same score and supplier on-time figures on the board and on the result screen.

The demo runs the December 14 build (its health route reports version 0.1.0) and plays the same Rush Week as `v1.0.2`, which adds Gingerbread Week, a stricter check of season files, two small fixes to the page's status line and buttons, one shared function for the 21-day rule (the rule is the same), and the version number.

The demo's host serves the game's paths and not SCO's own pages, so the dashboard cannot be opened there. In live weather, Monday reads the first 24 hours of the real forecast, Tuesday the next 24, and so on.

## For developers

- **Code:** `src/OcuRush/` (ObjectScript: `Engine` holds the game's rules, `Product` the gateway to SCO, `Production` the production items, `BI` the cubes and the dashboard), `web/` (the page) and `content/` (the seasons).
- **Docs:** [docs/api.md](https://github.com/jbrandtmse/OcuRush/blob/main/docs/api.md), [docs/content-guide.md](https://github.com/jbrandtmse/OcuRush/blob/main/docs/content-guide.md) (how to write a season) and [docs/season-dataset.md](https://github.com/jbrandtmse/OcuRush/blob/main/docs/season-dataset.md).
- **Tests:** 824 unit-test methods in `src/OcuRush/Test/`, shell suites in `tests/ci/`, and Playwright contract and browser tests in `tests/contract/` and `tests/e2e/`. `ci/gate.sh` runs them. The README checks in `tests/ci/repo.test.sh` describe this file as it stood at the code freeze, so some of them fail on this later text.
- **CI:** on each push to `main`, a clean amd64 Linux runner runs this README's install command, checks the health route and plays Rush Week through the engine ([its runs](https://github.com/jbrandtmse/OcuRush/actions/workflows/amd64-install.yml)).
- **Comments:** the "AD", "DW" and "U" numbers are the architecture's decisions, the deferred-work ledger and the author's rulings, all under `_bmad-output/`.

## How this was built

The author built OcuRush with Claude Code agents, working to the BMAD Method: an architecture and a list of epics first, then story by story (specify, build, review, test). The idea, the product decisions and the final review are the author's. The agents wrote most of the code and the tests.

The working records are in this repository on purpose: `docs/handoff/` (the hand-over the build started from), `_bmad-output/` (the architecture, the epics, the stories' specifications, and each epic's log and retrospective), and `_bmad/`, `.claude/` and `CLAUDE.md` (the method's settings and the agents' rules). None of them is in the Docker image or the IPM package.

For the decisions of the week itself, see the author's other entry in this contest, [OcuDocket](https://github.com/jbrandtmse/OcuDocket), a decision list for the same scenario.

## Bonus Table

Bonus points this entry claims, in the contest's table. A bonus is listed once it is complete.

| Bonus Title | Proof | Added |
| --- | --- | --- |
| Build Your Own Dataset | Rush Week, the entry's own dataset. The entry adds three tables of its own to the product's data model and uses them: `RushEvent` (a KPI raises one issue for each row), `RushLedger` (what each decision cost or earned) and `HumidityReading` (each game day's humidity, from the recorded weather samples in `content/weather/` or the live forecast). The season generator (`OcuRush.Season.Generator`) also adds the season's trucks, lots and orders to the supplied data. See "Rush Week: the entry's own dataset" and `docs/season-dataset.md` | + |
| Embedded Python | Python methods fetch and read the weather forecast (`OcuRush.Engine.Weather`), generate the season (`OcuRush.Season.Generator`), and download and check the supplied data (`OcuRush.Install.Kit`) | + |
| Docker Container Usage | `Dockerfile` and `docker-compose.yml`: see "Install" | + |
| IPM Package Deployment | `module.xml`: see "Install with IPM" | + |
| Online Demo | https://demo.ocurush.com/ocurush/ | + |
| Find a Bug in Supply Chain Orchestrator | Reported by the author: [issue 12](https://github.com/intersystems-community/sco-bug-reports/issues/12) and [issue 13](https://github.com/intersystems-community/sco-bug-reports/issues/13), also [issue 14](https://github.com/intersystems-community/sco-bug-reports/issues/14) | + |
| Complete the Survey | The contest survey was completed on December 19, 2026, with this entry's Open Exchange link. | + |
| First Article on Developer Community | [How a late truck becomes a game event: raising issues from your own KPIs in Supply Chain Orchestrator](https://community.intersystems.com/post/how-late-truck-becomes-game-event-raising-issues-your-own-kpis-supply-chain-orchestrator) | + |
| Second Article on Developer Community | [How fast is Supply Chain Orchestrator? What a game measured](https://community.intersystems.com/post/how-fast-supply-chain-orchestrator-what-game-measured) | + |
