# OcuRush

## Install

You need Docker with the `docker compose` plugin (v2 or later), on arm64 or amd64 (an Apple silicon Mac, or a Linux machine). The build downloads the supplied data files over HTTPS from raw.githubusercontent.com, so the machine needs internet access. Leave room for the 6.5 GB contest image and about 2.3 GB more in use while it runs. If your Docker needs `sudo`, put it before each `docker` command below.

Clone this repository, then from its folder run:

<!-- install-commands -->
```
docker compose up -d --build --wait
```
<!-- /install-commands -->

The first run builds the image on top of the contest image. During the build, the installer fetches the 17 supplied data files at the pinned commit, checks each one against a committed SHA-256 manifest, loads them with the product's own loader, compares every table's row count with the manifest, and rebuilds the product's cubes. If any of that fails, the build stops with a plain message that names the file or table. The command returns when the container is healthy.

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

## Install with IPM

Needs IPM 0.10.11 (InterSystems Package Manager) on a Supply Chain Orchestrator instance.
In an IRIS terminal, in the namespace SC:

<!-- ipm-commands -->
```
zpm "install ocurush"
```
<!-- /ipm-commands -->

## The warehouse dashboard

On a local install, the season's result screen links to the warehouse dashboard, which shows the state of the warehouse on one screen. The dashboard is also at `http://127.0.0.1:52773/csp/sc/_DeepSee.UserPortal.DashboardViewer.zen?DASHBOARD=OcuRush/Warehouse.dashboard` (use the port you chose in place of 52773).

Sign in as `ocurushviewer` with the password `ocurush-dashboard`. The account is a read-only viewer for a local install, and the install's web port is reachable on 127.0.0.1 only.

The online demo has no dashboard link. It shows the same score and on-time figures on the board and on the result screen.
