# Epic 8 Context: Ship it: IPM, the single-seat demo, the README

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Make OcuRush releasable and judgeable. A judge who uses IPM installs it with one command. The online demo runs through the voting week with nobody watching and always offers a working game. The README takes a judge from a clean clone to playing in five minutes. This epic carries the release gates from earlier epics' ledgers: security hardening for the public demo, the unattended behavior, and timing measured on the demo host. Its milestone is Wednesday, December 16. The amd64 check must run at the first demo deployment, no later than December 15. Code freezes on Sunday, December 20, at 8:59 pm Pacific.

## Stories

- Story 8.1: The IPM package
- Story 8.2: The demo profile runs unattended
- Story 8.3: The README

## Requirements & Constraints

- **IPM install.** `module.xml` sits at the repository root and targets IPM 0.10.11 in namespace `SC`. It calls the same `OcuRush.Install.Installer.Run`, outside IPM's install transaction. The installer compiles the cubes in `BI/Late/`. After install the health check and the fixture's play-through pass, and running the command a second time changes nothing.
- **Installer guards.** The installer checks that it runs in `SC`, stops if `UnknownUser` holds `%All`, reads the web port instead of assuming 52773, and reports OcuRush classes that are no longer under `src/`.
- **What ships.** The IPM package, the demo image and the local image leave out `OcuRush.Test` and the test probe web application, and a check fails if either comes back. The Dockerfile validates `PROFILE` against `local`, `demo` and `test` before it starts `iris session`.
- **Viewer account.** An IPM install, whose web port may be reachable from the network, never creates `ocurushviewer` with the password the README publishes: it creates no viewer, or gives it a password of its own. `Viewer.ViewerState` must report a failed read, and the "no viewer" checks assert that the read succeeded.
- **Warm-up robustness.** A phase-2 miss on the season's last day must not fail the install's warm-up. The play-through accepts the `season-over` refusal of the re-advance once the scene has left `raising`, and `StepWarm` prints the re-advance count on its `Warm:` line. A fresh install that misses one scene's issue for 10 s is handled the same way.
- **Unattended demo.** On an instance or production restart, the engine resets the world and clears the seat and the queue. Live weather that fails falls back to the recorded sample. A forecast fetch that is claimed but never finishes expires or becomes visible, so the fallback is never silent. `GET /ocurush/api/health` reports the version, the weather mode, the seat status and when the engine log is full.
- **Log and journal limits (release gates).** The engine log keeps the configured number of days. Its purge removes the oldest rows first and clears the `log-full` marker, with tests, and it must land before the demo's 24-hour unattended run. Journals are purged after one day. The public `lots/next` call log is capped the same way, and the proxy rate-limits that route per client address. A flood must not grow the call log past its cap or slow the seated player.
- **Long-running instance.** Reset pages or filters the product's issue list. The issue count on a long-running instance is measured.
- **Public-demo hardening.**
  - `/ocurush` is served with a `default-src 'self'` Content-Security-Policy and no `data:` favicon. A test shows the page still plays. This is mandatory.
  - A visible control pauses the snow and the string-light twinkle (WCAG 2.2.2).
  - A queued handover tries the turn lock without waiting.
  - A queued tab that is seated while hidden gets a cue.
  - `POST` and `DELETE /seat` are limited per client address.
  - Config values are range-checked.
  - The Playwright run uses a second browser.
- **Idle rule.** While someone waits, a holder who makes no game action for 5 minutes sees a notice. The seat passes to the next in the queue 60 s later unless the holder acts. Polls, `GET /state` and the heartbeat do not count as a game action. No limit applies while nobody waits, and an active player is never cut off. The story rules the notice's words.
- **Secrets.** No image that holds `ocurushsvc`'s password goes to a demo host. The service password arrives at container start, or the image otherwise never carries it. `EnsureServiceUser` never lets the user and its stored credential end up with different passwords.
- **Measure on the demo host before the demo profile ships, and write the results down:**
  - the amd64 install step against 180 s, then fixed or given a budget with its basis (a bare limit raise is not a fix);
  - Rush Week's clicks against 0.5 s (the 1 s gate stays);
  - a live-weather day with all three problems against the 4 s advance limit;
  - any repeat of the 6 s first-advance outlier, investigated with the advance probe and that advance's engine log rows;
  - the scene pool on the busiest day, now that a scene job can be held longer.
- **Gate and test additions.**
  - `ci/content-gate.sh` refuses a report whose later effect was applied in no game, and gives up the seat on EXIT, INT and TERM.
  - One smoke test plays the season the default `local` install ships.
  - A stack test runs the product's real cube sync tasks and asserts that every event row they wrote has a finish time.
- **README content and order:**
  1. A TL;DR, the same text as the Open Exchange listing.
  2. The teaser link "Teaser (30 s)" with its provenance line. It is a link only, is not the Video bonus, and does not suggest Santa is in the game.
  3. The one-command install.
  4. Platform requirements: Docker with the `docker compose` plugin, room for a 6.5 GB image and about 2.3 GB in use, arm64 or amd64, with any `sudo` step marked.
  5. The task-2 `curl` line with `asOf`.
  6. How to open the dashboard with the viewer account. It must also either tell the reader to come back to the game tab within the idle time, or keep the result screen's seat while the tab is hidden. The story decides which.
  7. "What is real here".
  8. What the season adds to the supplied data.
  9. The bonus table.
- **Bonus criteria.** The README walks the judge through trying a warehouse task after the Docker launch. It explains how to verify the IPM install, gives the demo's URL and any credentials, and names the seeded season as the entry's own dataset. It claims no BI-visualization bonus unless the owner's BI decision delivers something that qualifies.
- **Bonus table.** Three columns, `Bonus Title | Proof | Added`, with exactly 12 rows in the contest's template order. A claimed row gets a `+`, and an unclaimed row stays empty.
- **On-time wording.** Wherever the README explains the on-time score, it says the score is the product's on-time KPI value as the product rounds it.
- **Supporting docs.** The content guide and `docs/season-dataset.md` must:
  - say that the one-problem-off rule holds in recorded weather only;
  - give one unambiguous reload-then-play path;
  - name the re-advance fault and the later-effect gate line;
  - say that a `dayZero`-only change takes the slow reload;
  - describe check 10 as the per-day check it is.
- **Claims and assets.** Every README claim matches the code. `ASSETS.md` is complete and lists the teaser as the owner's own asset. The clean-clone test runs the README's commands verbatim.
- **Timing never relaxes.** Advance 2 s, click 0.5 s, reset 1 s, activation 30 s, install to playable 3 minutes. The gate fails past twice each target. Never rerun a red result to green.
- **Public text.** Plain US English. The owner is "the owner" (they/them). No other entry or entrant is named, no reference source is pasted, and no text claims more than the product does.

## Technical Decisions

- **One installer (AD-15).** Docker, IPM and the test stacks all call `Installer.Run(root, profile)`, which is idempotent. Shell scripts only start containers and call it. Docker runs it at image build, and `PROFILE` comes from `OCURUSH_PROFILE` (default `local`). Production items and settings go through the `Ens.Config` API. The installer never compiles the product's production class, because a compile drops those items.
- **Profiles (AD-18).** `local`, `demo` and `test` differ only in `OcuRush.Engine.Config`: weather mode, seat timeout, queue cap and dashboard link. The demo host runs the release's `docker-compose.yml` with an override that changes only ports and the restart policy. A proxy in front serves TLS and forwards only `/ocurush`, so `/csp/sc` and the portal are unreachable through it. A game does not survive a restart.
- **Security (AD-13).**
  - `/ocurush` and `/ocurush/api` run unauthenticated with only `OcuRushPlayer`. They never get `%All`, and that role is never widened to fix a failure.
  - Secrets are never printed, logged or committed, and no shipped account is changed.
  - Ports bind to 127.0.0.1 by default.
  - The viewer exists in `local` only. `demo` and `test` have no viewer and no dashboard link.
- **Seat (AD-10).** One seat with a FIFO queue capped at 20 by default. The idle timeout is 3 minutes while someone waits and 30 minutes otherwise. A queue place lapses after 120 s. A reset runs before each new player. The 5-minute game-action rule above is part of AD-10.
- **Contract (AD-9).** The page calls only `/ocurush/api`. Adding a key is allowed. Renaming or removing one changes the Api, the page and `tests/contract/state-shape.json` in one story.
- **Tests (AD-12).**
  - Gating suites run on throwaway `ocr-<story-key>-<purpose>` stacks, at most two at once, never on the dev slot. `ci/gate.sh` is the local gate.
  - The one amd64 GitHub Actions workflow triggers only on `ci-check/**` and `main`, has no secrets, and runs on included minutes only.
  - The demo-profile suite runs on a throwaway stack with the `demo` profile.
- **Engine hash.** Any change under `src/OcuRush` outside `Test/` changes it. The `rush-week` and `fixture-3day` play-through reports must then be regenerated on fresh stacks, or `ci/gate.sh content` fails.
- **One clock (AD-19).** Business logic reads only `Clock.Today()`. The real clock serves provenance times, call timings and the seat timeout, so log purges and journal age may use it.

## Cross-Story Dependencies

- 8.2 builds on Epic 4's seat, queue and page, Epic 6's Rush Week (the active season in `local` and `demo`), and Epic 7's reset fix: every handover is a reset.
- 8.2 carries the most items. Planning splits it, with the demo-profile part first.
- 8.3 documents what 8.1 and 8.2 deliver: the IPM command and how to verify it, the demo URL, and the viewer behavior. The clean-clone test runs both the README's Docker and IPM commands verbatim, so write 8.3 last.
- Epic 10 (external BI, a stretch item that the Contest Planner's margin call decides) and Epic 9 (a second season) open only after Epic 8. The README claims no bonus for either unless it ships.
