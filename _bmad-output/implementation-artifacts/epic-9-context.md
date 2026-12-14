# Epic 9 Context: Epic 8 deferred cleanup

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Finish the release work that Epic 8's retrospective found, and merge it into the feature branch before the release, so the release does not wait on a second season. The work covers five items. The public demo's API routes get a per-address limit. The README states plainly what a package install does to an instance. A bad config value leaves a visible log line. The install checks read the test-only folder from its one definition. A new game is timed over an aged engine log. The epic holds Story 9.0 only and merges on its green hosted run. The second season is Epic 11, Story 11.1, and is out of scope here.

## Stories

- Story 9.0: Epic 8 Deferred Cleanup

## Requirements & Constraints

- **Common bar.** Every item holds with AD-17's numbers unchanged. If the engine hash changes, both play-through reports (`fixture-3day`, `rush-week`) are regenerated. The demo-profile suite, the content gates and the browser suite stay green.
- **API rate limit at the proxy (DW-276).**
  - The demo proxy sample limits each client address on `/ocurush/api/`.
  - The limit is generous enough for a seated page's real poll intervals, measured from the page.
  - `ci/demo-test.sh` floods `GET /state` from one address. It shows that address being limited while another address and a seated page keep playing.
  - Why: every gated route takes the world lock in the seat gate with a wait of up to 10 s, so one flooding address can delay the seated player's turn.
  - The Contest Planner redeploys the proxy sample.
- **README package-install caveats (DW-265).** This is public text in the owner's voice and goes through the veto window. The section says:
  - install on a fresh instance of the contest image;
  - the install changes the instance: a service user, web apps without sign-in, production items, KPIs and cubes;
  - the kit load needs internet access;
  - the install stops part way if the kit tables hold other rows;
  - there is no uninstall: remove the instance instead;
  - running the install again changes no setting and starts a new game. It does not "change nothing": a rerun rotates the service password, plays a warm-up game and starts a new game.
  - The README and the installer's last line use one shared wording for the dashboard sign-in.
- **Config fallback is visible (DW-274).**
  - An out-of-range config value still falls back to its default.
  - The server logs one line naming the key, the value given and the default used. This is a log line only, never public text.
  - The lower bounds of `QueueIdle` and `SeatIdleWaiting` sit above the page's poll intervals: 5 s while queued, 250 ms while seated, and the heartbeat at most every 30 s.
  - This is an engine change, so both play-through reports are regenerated.
- **One definition of the test folder (DW-277).** `ci/ipm-test.sh` and `ci/install-test.sh` read the test folder from `Installer.TESTONLY` instead of typing `Test`.
- **Aged-log reset timing (DW-278).**
  - Time a new game over a full engine log whose rows are older than the kept days. Every reset's finish purges the log, and a demo that has been up for more than 3 days is in exactly this case.
  - Check it against AD-17's reset limit and write the number down.
  - No limit is raised. A number past the limit goes to the Planner.

## Technical Decisions

- **Timing (AD-17).** The targets are: advance 2 s, click 0.5 s, reset 1 s, `ActivateSeason` 30 s, and install to playable in 3 minutes. The gate fails past twice a target. The reset's wait of up to 3 s for analyses to settle is not counted against the reset target. Never rerun a red result to green, and never raise a limit as a fix.
- **Engine log (AD-18).** It keeps 3 days in every profile and is purged oldest first. The purge clears `log-full`. The demo keeps 1 day of journals.
- **Seat and locks (AD-10).** There is one seat with a FIFO queue. Activity includes `GET /state` and the heartbeat. The turn lock is taken before the world lock (10 s timeout), never under it. `lots/next` takes neither lock and is already rate-limited at the proxy.
- **Demo proxy (AD-18, AD-13).**
  - The proxy serves TLS and forwards only `/ocurush`. `/csp/sc` and the portal stay unreachable through it.
  - nginx is pinned by digest and is not in the image.
  - The compose override changes only ports and the restart policy.
- **Security (AD-13).** `/ocurush` and `/ocurush/api` are unauthenticated and run with `OcuRushPlayer`, which never gets `%All`. A package install creates no viewer. Secrets are never printed or logged.
- **One installer (AD-15).** Docker, IPM and the tests all call `Installer.Run(root, profile, package, image)`. The `source` stage leaves `Installer.TESTONLY` out of the `local` and `demo` images.
- **Config.** Values live in `OcuRush.Engine.Config`, which each install rewrites from the profile. The ranges therefore guard hand edits only. Engine code never writes to the current device; logging goes to `OcuRush.Engine.Log`.
- **Engine hash (AD-7).** Any change under `src/OcuRush` outside `Test/` changes it. The play-through reports must then be regenerated on fresh stacks, or `ci/gate.sh content` fails.
- **Tests (AD-12).** Gates run on throwaway `ocr-<story-key>-<purpose>` stacks, at most two at once, never on the dev slot. `ci/gate.sh` is the local gate. Only `ci/demo-test.sh` plays in live weather. The amd64 proof runs through a `ci-check/` push.

## Cross-Story Dependencies

- Story 9.0 builds on Epic 8's merged tree: the demo profile and proxy sample (8.2), the 8.2c `/seat` limit and config ranges, and the README (8.3).
- The README edit must stay true to the code, and the clean-clone test must still run the README's commands verbatim.
- After 9.0 merges, the Contest Planner redeploys the proxy sample. Epic 11 (the second season, if time allows, green by December 19) follows on the owner's attended launch. Epic 10 is unchanged.
