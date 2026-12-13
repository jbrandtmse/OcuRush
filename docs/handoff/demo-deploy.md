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
- Only `/ocurush/` is forwarded to `http://127.0.0.1:52773`, and the lots path below in any letter case. `/ocurush` answers 301 to `/ocurush/`. Every other path, including `/csp/sc/`, `/csp/sys/...`, `/api/...`, the two forms of `..` and `/ocurushx`, answers 404.
- `GET /ocurush/api/lots/next/...` is limited to 5 requests a second for each client address, with a burst of 10 and status 429 beyond it, whatever the letter case of the path: the product answers `/ocurush/API/lots/next/...` and `/OCURUSH/api/lots/next/...` as the same route, so the sample's lots location matches in any case and limits them all. The cost of those reads is also capped in the engine: past 1000 of them in one run, a read is answered and writes no call-log row.
- Switch on the sample's two commented lines, `set_real_ip_from <the terminator's address>;` and `real_ip_header X-Forwarded-For;`, when another proxy or TLS terminator forwards to this nginx: without them every visitor shares the terminator's address, and so its one budget of 5 requests a second.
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

## At the first deployment

- Check that `docker compose up` accepted the sysctl: `/proc/sys/net/ipv4/ip_local_reserved_ports` inside the container must list `53274` (DW-193). `ci/demo-test.sh` asserts it on a throwaway demo stack.
- The amd64 check: the first demo deployment, no later than December 15, runs the install on the host's architecture. That check is the Planner's action item.
- Journals on the demo are kept for 1 day (`Config.Journal` `DaysBeforePurge` 1); the instance's default is 2.
