# OcuRush

## TL;DR

**OcuRush** is a browser game built on InterSystems Supply Chain Orchestrator (SCO). You run a gift-basket warehouse through the holiday rush, one day at a time. Play the week before you work it.

- **The three problems are the game.** A day can bring a late truck, stock close to its expiry date, or damp air on the way. Each one is a real issue that SCO raises from a KPI. Your choice completes the issue's workflow in SCO, and a choice with effects changes the warehouse data that later days play on.
- **The four contest tasks are in it:** a supplier on-time KPI, an API that names the next lot to pack, humidity alerts from a weather forecast, and a warehouse dashboard.
- **You can see what is real.** Every scene has a "What is real here" panel: the product's issue, the KPI that raised it, where each figure comes from, and the calls the game made to SCO.
- **Play it now** at https://demo.ocurush.com/ocurush/, in your browser, with nothing to install. One player plays at a time, and anyone else waits in a short queue.
- **Or install it** with one command: `docker compose up -d --build --wait`.

[Teaser (30 s)](https://www.youtube.com/watch?v=Ejkxns9Mv6c): made by the author with Google Gemini (Veo), AI-generated.

## Install

OcuRush runs only on InterSystems Supply Chain Orchestrator. The Docker install brings it along: it builds on the Supply Chain Orchestrator Community Edition image, `containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3`.

Clone this repository, then from its folder run:

<!-- install-commands -->
```
docker compose up -d --build --wait
```
<!-- /install-commands -->

You need Docker with the `docker compose` plugin (v2 or later), on arm64 or amd64 (an Apple silicon Mac, or a Linux machine). The build downloads the supplied data files over HTTPS from raw.githubusercontent.com, so the machine needs internet access. Leave room for the 6.5 GB contest image and about 2.3 GB more in use while it runs. If your Docker needs `sudo`, put it before each `docker` command.

The first run builds the image on top of that Supply Chain Orchestrator image. During the build, the installer fetches the 17 supplied data files at the pinned commit, checks each one against a committed SHA-256 manifest, loads them with the product's own loader, compares every table's row count with the manifest, and rebuilds the product's cubes. If any of that fails, the build stops with a plain message that names the file or table. The command returns when the container is healthy.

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

Use your port in place of 52773 if you chose another. The game packs by the same rule.

## The warehouse dashboard

On a local install, the season's result screen links to the warehouse dashboard, which shows the state of the warehouse on one screen. The dashboard is also at `http://127.0.0.1:52773/csp/sc/_DeepSee.UserPortal.DashboardViewer.zen?DASHBOARD=OcuRush/Warehouse.dashboard` (use the port you chose in place of 52773).

Sign in as `ocurushviewer` with the password `ocurush-dashboard`. The account is a read-only viewer for a local install, and the install's web port is reachable on 127.0.0.1 only.

The link opens the dashboard in a new tab, and the game tab sends nothing while it is hidden. Come back to the game tab within 30 minutes, or within 3 minutes if someone else is waiting for the seat: after that the seat ends. The game tab then still shows the season's result, and taking the seat again starts a new game.

The supplier on-time figure is the product's on-time KPI value as the product rounds it.

## What is real here

Every scene has a "What is real here" panel. It shows what the product holds for the scene: the issue and its status, the KPI that raised it with its value and thresholds, each figure in the scene and where it comes from (a product record or a rule of the game), the game's own rules that apply, and the calls the game made to the product, with their status and time. For damp air it also shows how the forecast was read: live from the National Weather Service, or from a recorded sample.

## Rush Week: the entry's own dataset

Rush Week is this entry's own dataset. It is five game days, Monday, December 14 to Friday, December 18, 2026, played from the contest's supplied data as of Friday, December 11.

The season generator (`OcuRush.Season.Generator`) adds 20 rows to six of the supplied files, all with the prefix `RW`: four trucks with their lines and purchase orders, two lots and two firm orders. The supplied rows stay as they are.

The game also adds three tables of its own to the product's data model, as custom objects, and plays from them. `RushEvent` holds one row for each late truck or expiring lot of a game day, and a KPI raises one issue for each row. `RushLedger` holds what each decision cost or earned, and the score and the day's board read its total through a KPI. `HumidityReading` holds each game day's humidity, from the live forecast or from the recorded samples in `content/weather/`, and a KPI raises the damp-air issue from it.

The season sets which trucks may slip, which lots cross the 21-day line on which day, and which days are damp. In the recorded weather the play-through uses, every day keeps one of the three kinds of scene away: Monday to Wednesday raise a late truck and an expiring lot, Thursday and Friday a late truck and damp air. In live weather a damp forecast can bring damp air on any day.

[docs/season-dataset.md](docs/season-dataset.md) lists every row and every figure that moves.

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

## Bonuses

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
