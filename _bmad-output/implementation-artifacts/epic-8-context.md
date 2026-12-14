# Epic 8 Context: Ship it: IPM, the single-seat demo, the README

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Make OcuRush releasable and judgeable. A judge who uses IPM installs it with one command. The online demo runs through the voting week with nobody watching and always offers a working game. Its timings are measured on the hosts where it runs, not assumed. The README takes a judge from a clean clone to playing in five minutes. The milestone is Wednesday, December 16. The amd64 check runs at the first demo deployment, no later than December 15.

## Stories

- Story 8.1: The IPM package
- Story 8.2: The demo profile runs unattended
- Story 8.2b: The demo's timings are measured and its gates hold
- Story 8.3: The README
- Story 8.2c: The page's motion and the public demo's edges are hardened (planned after 8.3)

## Requirements & Constraints

- **IPM (8.1).** `module.xml` sits at the repo root (IPM 0.10.11, namespace `SC`). It calls the same `Installer.Run` with `package` set to 1, outside IPM's install transaction, and running it twice changes nothing. An IPM install never creates `ocurushviewer`, whatever its profile. Nothing that ships carries `OcuRush.Test` or the test probe web application, and a check fails if either comes back.
- **Unattended demo (8.2).** On an instance or production start the engine clears the seat and queue and starts a new game. An untouched day-0 game is kept. Live weather that fails falls back to the recorded sample, and a forecast fetch that hangs never makes that fallback silent. The engine log keeps 3 days, purged oldest first, and clears `log-full`. The demo keeps 1 day of journals. The public `lots/next` call log is capped, and the proxy rate-limits that route per client address. `GET /ocurush/api/health` reports the version, the weather mode, the seat status, `ready`, the queue length and whether the log is full. No image that goes to a demo host holds a service password that signs in.
- **Idle rule.** While someone waits, a holder who makes no game action for 5 minutes sees a notice. The seat passes to the next visitor 60 s later unless the holder acts. Polls, `GET /state` and the heartbeat do not count as game actions. No limit applies while nobody waits.
- **Measured, not assumed (8.2b, and 8.2c for the demo host).** Each measurement is written down with AD-17's numbers unchanged:
  - the amd64 install step against 180 s, with the demo host's `pull_seconds=` and `install_seconds=` recorded in `docs/handoff/platform-facts.md`;
  - click maxima against the 1 s gate;
  - live advances with all three problems against the 4 s limit;
  - any over-limit advance, investigated with the advance probe and that advance's engine log rows;
  - a click over 1 s whose time lands in `Board.Close`, measured and fixed. Add the board sync's attempts and lost-lock rows to the click probe first.
  - A number past a limit goes to the Planner. A bare limit raise is not a fix.
- **Public-demo hardening (8.2c).**
  - A visible control pauses the snow and the string-light twinkle (WCAG 2.2.2, level A). The story rules its words.
  - A queued handover tries the turn lock without waiting.
  - A tab that is seated while hidden gets a cue.
  - `POST` and `DELETE /seat` are limited per client address.
  - Config values are range-checked.
  - There is no `data:` favicon.
  - Playwright runs a second browser.
  - `/ocurush` keeps its `default-src 'self'` CSP, and the page still plays under it.
- **README (8.3), in this order:**
  1. A TL;DR, the same text as the Open Exchange listing.
  2. Near the top, the link "Teaser (30 s)" with its provenance line ("made by the author with Google Gemini (Veo), AI-generated."). It is a link only: no video file ships. It is not the Video bonus, and nothing suggests Santa is in the game.
  3. The one-command install, `docker compose up -d --build --wait`.
  4. Platform requirements: Docker with the `docker compose` plugin, a 6.5 GB image and about 2.3 GB in use, arm64 or amd64, with any `sudo` step marked.
  5. The task-2 `curl` line with `asOf`.
  6. Opening the dashboard with the viewer account. It must either tell the reader to come back to the game tab within the idle time, or keep the result screen's seat while the tab is hidden. The story decides which.
  7. "What is real here".
  8. What the season adds to the supplied data.
  9. The bonus table.
- **README bonus criteria.**
  - A walk-through of a warehouse task after the Docker launch.
  - How to verify the IPM install. The IPM section says a package install serves the game's pages and API without sign-in on the instance's own web port.
  - The demo URL and any credentials.
  - The seeded season named as the entry's own dataset.
  - No BI-visualization claim unless something qualifying ships.
- **Bonus table.** Three columns, `Bonus Title | Proof | Added`, with all 12 rows in this order: Build Your Own Dataset; Business Intelligence Visualization; Embedded Python; Docker Container Usage; IPM Package Deployment; Online Demo; Implement an InterSystems Community Idea; Find a Bug in Supply Chain Orchestrator; Complete the Survey; First Article on Developer Community; Second Article on Developer Community; Video. A claimed row gets a `+`, and an unclaimed row stays empty.
- **Wording and supporting docs.**
  - The on-time score is described as the product's on-time KPI value as the product rounds it.
  - The content guide and `docs/season-dataset.md` must:
    - say the one-problem-off rule holds in recorded weather only;
    - give one unambiguous reload-then-play path;
    - name the re-advance fault and the later-effect gate line;
    - say a `dayZero`-only change takes the slow reload;
    - describe check 10 as a per-day check.
  - `ASSETS.md` is complete and lists the teaser as the author's own asset, with the same provenance line.
- **Claims.** Every README claim matches the code. The clean-clone test runs the README's Docker and IPM commands verbatim.
- **Public text.** Plain US English. Reader-facing teaser text says "the author". Elsewhere the owner is "the owner" (they/them). No other entry or entrant is named, no reference source is pasted, and no text claims more than the product does.

## Technical Decisions

- **One installer (AD-15).** Docker, IPM and the test stacks all call `Installer.Run(root, profile, package, image)`, which is idempotent. Shell scripts only start containers and call it. Production items go through the `Ens.Config` API. The installer never compiles the product's production class.
- **Profiles (AD-18).** `local`, `demo` and `test` differ only in:
  - `OcuRush.Engine.Config` (weather mode, seat timeout, queue cap, dashboard link);
  - the image's contents (the test-only folder is in `test` alone);
  - the demo's journal days.

  The demo host runs the release compose file with an override for ports and the restart policy only, behind a TLS proxy that forwards only `/ocurush`. `/csp/sc` and the portal are unreachable through it.
- **Security (AD-13).**
  - `/ocurush` and `/ocurush/api` run unauthenticated with only `OcuRushPlayer`, which never gets `%All` and is never widened to fix a failure.
  - Secrets are never printed, logged or committed, and no shipped account is changed.
  - Ports bind to 127.0.0.1 by default.
  - Only `local` gets a viewer.
  - `ocurushsvc` gets a new random password, set in the user and its credential together, at every production start.
- **Seat (AD-10).** One seat with a FIFO queue capped at 20. The idle timeout is 3 minutes while someone waits and 30 minutes otherwise. A queue place lapses after 120 s. Every handover is a reset (AD-5). Queued visitors poll at most every 5 s, and the seated page at most every 250 ms.
- **Locks.** The turn lock is always taken before the world lock, never under it. `lots/next` takes neither lock.
- **Contract (AD-9).** The page calls only `/ocurush/api`. Adding a key is allowed. Renaming or removing one changes the Api, the page and `tests/contract/state-shape.json` in one story.
- **Motion (8.2c).** One motion module. With reduce-motion set there is no snow, no twinkle and no fades. Snow and the string-light twinkle are the only loops.
- **Tests (AD-12).**
  - Gates run on throwaway `ocr-<story-key>-<purpose>` stacks, at most two at once, never on the dev slot. `ci/gate.sh` is the local gate.
  - The demo-profile suite (`ci/demo-test.sh`) plays in live weather. Every other gate uses recorded weather.
  - The one amd64 workflow runs only on `ci-check/**` and `main`, on included minutes, with no secrets.
- **Engine hash (AD-7).** Any change under `src/OcuRush` outside `Test/` changes it. The committed play-through reports must then be regenerated on fresh stacks, or `ci/gate.sh content` fails.
- **Timing never relaxes (AD-17).** Advance 2 s, click 0.5 s, reset 1 s, activation 30 s, install to playable 3 minutes. The gate fails past twice each target. Never rerun a red result to green.
- **One clock (AD-19).** Business logic reads only `Clock.Today()`. The real clock serves only provenance times, call timings and the seat timeout.

## Cross-Story Dependencies

- 8.1, 8.2 and 8.2b are done. 8.3 and then 8.2c remain.
- 8.3 documents what 8.1 and 8.2 delivered: the IPM command and how to verify it, the demo URL, the idle and viewer behavior, and the teaser line shared with the demo's queue view.
- 8.2c starts from Part B of the 8.2b spec. Its host measurements wait on the Contest Planner's `ci/host-timings.sh` run on the demo host.
- If 8.2c changes code under `src/OcuRush` outside `Test/`, the engine hash changes and the play-through reports must be regenerated. Any README claim it touches must stay true.
- Epic 10 (a Tableau stretch, on the Contest Planner's margin call) and Epic 9 (a second season) open only after Epic 8. The README claims no bonus for either unless it ships.
