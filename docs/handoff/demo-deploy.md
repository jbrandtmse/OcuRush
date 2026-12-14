# Deploying the demo: a note for the Contest Planner

What the demo profile does on its own, and what the host has to do. Written for Story 8.2. Nothing here was deployed or published by the build; the Planner deploys.

## Start the demo

1. On the host, in the folder that holds the repository, put `OCURUSH_PROFILE=demo` in the `.env` file next to `docker-compose.yml`.
2. Start it with the demo override:

   `docker compose -f docker-compose.yml -f docker-compose.demo.yml up -d --build --wait`

   The override changes one thing: the restart policy is `unless-stopped`. The base file already binds the web port to `127.0.0.1:52773`, where the proxy points. The command returns when the instance's health says `ready`, that is, when the game can be played.
3. The image of the demo profile holds no test classes and no password that signs in. At every start of the production the engine gives its service user a new password and keeps it only in the instance.

A restart starts a new game. At every start of the instance or of its production, the engine clears the seat and the queue, starts a new game unless the game is still at day 0, and purges the engine log of rows older than 3 days. The next visitor is seated at day 0.

## The proxy

`deploy/nginx-ocurush.conf` is a sample for nginx's `conf.d` folder (tested with nginx 1.28.0). Adapt the `server_name`.

The proxy reaches the instance at `127.0.0.1:52773` on the host. That address comes from `docker-compose.yml`, which publishes the instance's web port as `127.0.0.1:${OCURUSH_WEB_PORT-52773}:52773`; the demo override changes only the restart policy, so the address is the same under it (checked with `docker compose -f docker-compose.yml -f docker-compose.demo.yml config`). If `.env` sets `OCURUSH_WEB_PORT`, the host port is that value and `proxy_pass` must use that port; an empty value lets Docker pick a free port, so on the demo host leave it unset or give it a number.

- TLS on 443. The certificate is read from `/etc/nginx/tls/fullchain.pem` and the key from `/etc/nginx/tls/privkey.pem`. Behind another proxy or TLS terminator, the listen port and the certificate lines follow what that terminator forwards to.
- Only `/ocurush/` is forwarded to `http://127.0.0.1:52773`, and the lots path and the `/seat` path below in any letter case. `/ocurush` answers 301 to `/ocurush/`. Every other path, including `/csp/sc/`, `/csp/sys/...`, `/api/...`, the two forms of `..` and `/ocurushx`, answers 404.
- `GET /ocurush/api/lots/next/...` is limited to 5 requests a second for each client address, with a burst of 10 and status 429 beyond it, whatever the letter case of the path: the product answers `/ocurush/API/lots/next/...` and `/OCURUSH/api/lots/next/...` as the same route, so the sample's lots location matches in any case and limits them all. The cost of those reads is also capped in the engine: past 1000 of them in one run, a read is answered and writes no call-log row.
- `POST` and `DELETE /ocurush/api/seat` are limited to 1 request a second for each client address, with a burst of 5 and status 429 beyond it, whatever the letter case of the path. `GET /ocurush/api/state`, which the page repeats, is not limited. Behind one shared address, 6 visitors can join in the same second (the request the rate allows and the burst of 5) and one more each second after; a seventh in that second sees "The game could not be reached. Try again." and the Join button, and a press a second later succeeds. A request that the proxy answers with 429 never reaches the game, so it counts as no activity. Redeploying the sample is the Planner's step.
- `/` answers 301 to `/ocurush/` and forwards nothing. `/index.html` and every other path still answer 404.
- Switch on the sample's two commented lines, `set_real_ip_from <the terminator's address>;` and `real_ip_header X-Forwarded-For;`, when another proxy or TLS terminator forwards to this nginx: without them every visitor shares the terminator's address, and so its one budget of 5 requests a second for the lots path and its one budget of 1 request a second (burst 5) for `/seat`.
- `proxy_read_timeout 120s` in every proxying location.

### The timeout

The longest wait of a request that the code allows is about 88 seconds: the turn lock (5 s), two clears of the scene work of at most 30 s each plus the last locked delete (about 10 s each), and the wait for the issue analyses (3 s). Set `proxy_read_timeout 120s`, above both that bound and the measured maximum (DW-239).

The measured maximum is 23.77 seconds. How it was reached: on a throwaway stack of the test profile, through the sample above (nginx 1.28.0 in the container's network namespace, TLS), a seated player advanced to day 1 and chose an option of the expiring-stock scene; half a second later a job closed that scene's issue over the data API, so the scene's process stayed inside the product's 25-second wait for the issue's action status. Once the choice read `applied`, and 1.5 seconds after the cache noted the issue as triggered, the request was sent and timed with curl. POST /game took 23.60 to 23.75 s in 10 trials (maximum 23.75 s). DELETE /seat with a visitor waiting, whose handover starts a new game, took 23.60 to 23.67 s in 10 trials (maximum 23.67 s). Measured again through the final form of the sample (its lots location matches in any letter case): POST /game 23.64 to 23.77 s in 4 trials (maximum 23.77 s), DELETE /seat 23.69 to 23.70 s in 3 trials. In every trial the process was still held when the request was sent.

A new game, or a handover to the next visitor, that starts within about 5 seconds of a choice waits about 4.8 seconds for the product to finish that choice's workflow (DW-235). The page says that it is waiting.

## The outside check

Poll `https://<host>/ocurush/api/health`. The answer is `{"status":"ok","version":"0.1.0","ready":true,"weatherMode":"live","seat":"free","queue":0,"logFull":false}`.

- `ready` is false from a start until the start duty has finished. It stays false when the duty keeps failing; the engine log then holds `restart-failed` rows and the duty is tried again every 30 seconds. Alarm on `ready` false for more than a few minutes.
- `logFull` is true while the engine log has stopped writing rows. A start or a new game purges rows older than 3 days; a log that stays full within 3 days needs a look.
- `weatherMode` stays `live` when the forecast service cannot be reached; the day's reading then names its fallback and the page shows the stand-in text.
- `seat` and `queue` say whether the seat is taken and how many places wait. Reading them counts as no activity.

## Measuring the host's timings

AD-17's numbers are measured on the machine that runs the demo: an advance reads 2 s at best and 4 s at most, a click 0.5 s and 1 s, a reset 1 s and 2 s, and the install 180 s after the base image is pulled. `ci/host-timings.sh` measures them on a throwaway stack of the demo profile that it starts and removes, and prints what it measured. It is the Planner's action item. Nothing in the build waits on it. A number past a limit is a defect for the Planner (U-139): the script prints it and never excludes or raises anything.

1. **Stop the live demo first, and start it again after the run.** The host had 3.9 GB of memory plus 2 GB of swap before its resize to 4 vCPU and 8 GB (platform facts, Story 8.2c, M3) and the live instance holds about 1.5 GB (the Planner's figures), so the live instance and the test stack do not run together. The script refuses to start, with one plain line and exit 1, when another IRIS container is running (any running container whose image is the Dockerfile's `FROM` image or a build of it, or, when the host does not hold that image, any running container of an InterSystems image). It never stops, starts or changes a container, project, network, volume, image or port that it did not start, and it never calls the public address.
2. **Run it from a fresh export of the release commit**, in a folder other than the live demo's, at a quiet time. The script needs no git and no `.git` folder: `git archive <release commit> | tar -x -C <new folder>` is enough.
3. **The one command**, from that folder: `bash ci/host-timings.sh`. It needs docker with the compose plugin, curl, jq, `sha256sum` or `shasum`, and `pgrep`. `OCR_HOST_RUNS` (default 3) and `OCR_HOST_LIVE` (default 5) set the number of content-gate runs and of live-weather trials. Do not set `OCR_HOST_ALLOW_OTHER_IRIS` on the demo host: it exists only so that the script can run on a development machine that keeps other IRIS containers, and when it is set the script prints `host: other_iris_check=skipped`.
4. **How long it takes and what it needs.** Measured on a Mac (arm64, Apple M4 Max, 16 CPUs, Docker with 16 CPUs) with the defaults: 348 s in all, of which the install of the demo-profile stack took 74 s and each of the three content-gate runs about 85 s; the base image was already on that machine, so its pull was a check of 1 s. On that machine `docker system df` grew by about 0.7 GB of images and 1.3 GB of build cache during the run, and the stack's image reads 7.2 GB in total, most of it the base image's 6.5 GB (platform facts). The script removes the stack's own image but leaves the base image, the nginx image and the build cache on the host, since they can be shared with the live demo's. A host that does not hold the base image downloads about 1.6 GB first (the hosted runner's pull took 55 to 75 s). Keep 10 GB or more free (inference: the base image and one build). Expect a longer run on a slower CPU: on the hosted runners the install step without the pull read 99 to 155 s (platform facts, "Timings on slower CPUs"), and on the demo host the whole run took 873 s at 2 vCPU and 756 s at 4 vCPU (platform facts, Story 8.2c, M2 and M3).
5. **What it starts**: the compose project `ocr-host-timings` through `ci/stack.sh` (the demo profile; the web port is bound to `127.0.0.1` on a port Docker picks, not on a port the script chooses), and one stub container named `ocr-host-timings-stub`, the pinned nginx image in that stack's own network namespace on `127.0.0.1:18080` with no published port, which serves a damp forecast for the live-weather trials. On every exit, also on INT and TERM, it removes the stub and the stack with its network, volumes and image, and puts the clone's report file `content/rush-week/playthrough.json` back as it found it.
6. **What it prints**: the `host:` lines (architecture, CPUs, CPU model, memory total and available, free disk, load average, what docker sees); `pull_seconds=`; `install_seconds=`; for each gate run the advance, click and reset maxima against their targets and limits with their slowest steps and probes, printed only after the instance has found the service password nowhere in that run's report; for each live trial the advance seconds, scenes, kinds, `call`, `queue`, `reraised` and the reading's mode and fallback code; `output_scan=`, which asks the instance whether the service password occurs in the result lines the script printed before the summary (the last lines of a failed gate run go to the error output only after the same check in the instance; those of a failed pull or install, docker's own output, go there unchecked); the `summary:` block, with each number against its AD-17 target and limit and `over-limit` for any number past its limit and `not-ok` for a gate run that did not pass, a number nothing measured or a trial whose reading was not live; and `three_kind_trials=<n> of <m>`. An advance over its limit prints its probe and the engine-log rows written during it, which are withheld, with one line, when they hold the password. A step that cannot measure prints `host-timings: <step> could not be measured: <reason>` and the script exits 1.
7. **What to send back**: the `host:` lines, `pull_seconds=`, `install_seconds=`, `output_scan=`, the `summary:` block and `three_kind_trials=`, and any `over-limit` block, as printed.

## At the first deployment

- Check that `docker compose up` accepted the sysctl: `/proc/sys/net/ipv4/ip_local_reserved_ports` inside the container must list `53274` (DW-193). `ci/demo-test.sh` asserts it on a throwaway demo stack.
- The Planner opens the demo once in Firefox and once in Safari, plays a day and checks that the snow pause works (U-160, item 38 part 6). The build's browser tests run in Chromium only.
- The amd64 check: the first demo deployment, no later than December 15, runs the install on the host's architecture. That check is the Planner's action item.
- Journals on the demo are kept for 1 day (`Config.Journal` `DaysBeforePurge` 1); the instance's default is 2.
