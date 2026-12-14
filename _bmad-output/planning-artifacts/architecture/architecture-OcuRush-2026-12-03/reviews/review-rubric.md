# Review: ARCHITECTURE-SPINE.md (OcuRush), against the good-spine checklist

Reviewer: independent rubric review, 2026-12-03.
Inputs read: the spine; `docs/handoff/ocurush-bmad-handoff.md`, `contest-facts.md`, `platform-facts.md`, `spike-findings.md`; `_bmad/custom/unattended.yaml` (owner_fixed, licences_allowed); Rule 21 in `_bmad/custom/skill-rules.md`.

## Verdict

A strong spine: the paradigm is right, the engine/content split is real (one schema, one loader, one play-through), all seven questions of handoff section 5 are answered, and the owner's decisions are carried with `[ADOPTED: owner]` tags. It is not yet a safe contract for about forty stories built by separate agents. Several ADs contradict each other (AD-1 against AD-2 and AD-5; AD-6 against AD-4 and AD-15; the dependency diagram against AD-3, AD-6 and AD-15), a few real divergence points are not fixed at all (the game clock, the page's API contract, how our items enter the product's production, where the run number lives), and the operational envelope of the online demo is almost empty. Several quiet requirements from the inputs were dropped. All are fixable with wording; no AD needs to be reversed.

## Checklist summary

| Check | Result |
| --- | --- |
| Fixes the real divergence points, misses none | Partly. Missing: one game clock and determinism (F3), the page/Api contract (F4), production configuration (F5), the run counter (F6), the scene trigger model (F12), the content edit loop (F13) |
| Every AD's Rule is enforceable and prevents its divergence | Mostly. AD-1's closed exception list is incomplete, so it cannot be obeyed as written (F1). AD-6's text check is too weak (F15). AD-7 has no mechanical check (F16) |
| Nothing under Deferred lets two units diverge | No. The dashboard's access (F9), thresholds and timing targets (F11, F19) and the amd64 check (F20) each can |
| Covers handoff sections 3 to 7 | Mostly. Task 4's named widgets, the "ten minutes" play length, the README requirements and the end-of-day board are thin or missing (F12, F18, F26) |
| Every owned dimension decided, deferred or open, incl. the operational envelope | No. Demo hosting, restart recovery, journal and log growth, license units under a queue, and the post-freeze window are not addressed (F7, F8) |
| Reconciliation of quiet requirements | Gaps: public-text rules (F17), font licenses (F21), NWS samples' license (F22), the generated dataset never committed (F14), "No AI model" and originality (F25), README (F18) |

## Findings

### F1. HIGH. AD-1: the closed exception list contradicts AD-2 and AD-5, so it cannot be obeyed

**What is wrong.** AD-1 ends with "No other in-process call into `SC.*` ...". But AD-2 requires the scene process to call `SC.Core.Util.IssueUtil.WorkflowActionStatus` in-process, and AD-5's reset must delete the product's issues, analyses, options, workflow tasks and waiting scene processes, none of which has a documented REST call. Production configuration (AD-15: items and the shipped item's poll setting) and the security setup in `%SYS` are also in-process. Under Rule 6 an AD violation is HIGH, so every story touching these either violates AD-1 or invents its own route.

**Fix.** Extend AD-1's list, in the same style:
> (f) the scene process's `SC.Core.Util.IssueUtil.WorkflowActionStatus` call, the documented workflow pattern; (g) reset's deletion of the game's issues, analyses, options and workflow tasks (SQL on the product's tables, through the gateway, listed in the reset registry) and of waiting scene processes (Ens APIs); (h) production configuration at install (`Ens.Config.*`, `Ens.Director`); (i) security setup at install (`Security.*` in `%SYS`). Each exception is one gateway method whose doc comment names its letter; a unit test lists the gateway's methods that call `SC.*`, `Ens*` or `Security.*` in-process and fails on any not tagged with a letter.

### F2. HIGH. AD-4, AD-6, AD-15: the generator reads `season.json` before the loader has checked it

**What is wrong.** AD-6: "`OcuRush.Content.Loader` is the only code that reads content files." AD-4: the generator takes "the season's design" from `season.json`. AD-15 runs "generate the active season's dataset" at step 5 and "load and check the seasons' content" near the end. So the generator must read an unchecked content file itself, which breaks AD-6, and a bad design can produce a dataset before any check runs. Two readers of `season.json` is exactly the drift AD-6 prevents.

**Fix.** In AD-4: "The generator takes the season's design from the loaded copy the Loader returns, never from the file." In AD-15, move "load and check the seasons' content" to before "generate the active season's dataset". If the KPIs take thresholds from the season (F11), that order also serves them.

### F3. HIGH. Missing AD: one game clock, and a deterministic engine

**What is wrong.** The spine fixes game dates for the rows the engine writes, but not what "today" is for everything else. The product and IRIS compute date-relative values from the real clock (expired, expiring within 21 days, late orders), and judges will play from December 21 into 2027, so the product's real "today" drifts away from the game's Monday to Friday. Separate stories will each pick `$Horolog`, the game date or the kit's December 11. Task 2's `asOf` has no stated default. Nothing says the engine is deterministic, yet AD-7's "every scene that can occur" and AD-5's fingerprint test both assume it.

**Fix.** Add an AD:
> **AD-16: One clock; the engine is deterministic.** `OcuRush.Engine.Clock.Today()` (the current game date, from content) is the only "today" in business logic; no OcuRush class reads `$Horolog`, `$ZTimeStamp`, `NOW()` or Python `datetime.now()` except for provenance timestamps and the seat timeout. Every KPI, cube filter, detector and query we define takes the game date as a parameter or filters on dates the engine stamps. `GET /ocurush/api/lots/next/<itemId>` defaults `asOf` to the game date. A product-computed value that depends on the real clock is either not quoted or shown in the `real` block with "computed by the product as of <real date>". Given the same season, seed and choices, the engine produces the same days; any variation uses a generator seeded with the season seed and the day number. The play-through and all gating tests run weather in recorded mode. A unit test greps `src/OcuRush` for clock reads outside the allowed list.

### F4. HIGH. AD-9, AD-10: the page/Api contract is not fixed

**What is wrong.** The Page and the Api will be built by different stories, but the spine fixes only the choice route, the lots route and the error envelope. The routes for new game, advance, seat join, give up and queue position, the seat token's transport (header, cookie, storage), and the top-level shape of `GET /state` (phase, day, scenes, decision statuses, board, result, `real`, seat/queue) are all left open. Also AD-10 restricts reads to the seated player, which as written also covers task 2's lots API that a judge runs with `curl`.

**Fix.** Add to AD-9 a route table and a state skeleton:
> Routes (all under `/ocurush/api`): `POST /seat` (join; returns `{token, position}`), `DELETE /seat` (give up), `GET /state`, `POST /game` (new game), `POST /day/advance`, `POST /scenes/<sceneId>/choice`, `GET /lots/next/<itemId>`. The seat token travels in the `X-OcuRush-Seat` header and the page keeps it in `sessionStorage`. `GET /state` returns `{seat:{status,position}, game:{season, day, date, phase}, scenes:[{id, kind, art, text, options, decision:{status, outcome}}], board, result, real}`; adding a key is allowed, renaming or removing one is an Api story that updates the page in the same story. `GET /lots/next/...` is public and not seat-gated (it reads the seated game's world, which is the point of the demo). A contract test checks the Api's routes and the state keys against a committed `docs/api.md`.

### F5. HIGH. AD-15 and AD-2: how our items get into the product's production is undecided

**What is wrong.** The production is the product's own class `SC.Core.BP.SCDefaultProduction`, whose XData defines it. AD-15 says "production items and settings (analysis queue poll 1 s, ...)", and the poll setting is on a shipped item. One story may edit the product's production class (which puts our changes into an `SC.*` class, against CLAUDE.md), another may change the configuration tables (which do not last), another may use System Default Settings. These give different results after a production restart.

**Fix.** Add to AD-15:
> Our items (`OcuRush Scene`, `OcuRush Decisions`, `OcuRush Decisions Out`, `OcuRush Weather`) are added to the product's production with the `Ens.Config.Production` API at install, idempotently, and the production is updated in place, never by editing the product's class source. Settings on shipped items (the `Queue Issue Analysis` poll interval) are System Default Settings that the installer creates. No file under `src/OcuRush` contains production XData for the product's production. An install test restarts the production and checks that the items and the 1 s poll remain.

### F6. HIGH. AD-5: where the run number lives, and that reset never clears it

**What is wrong.** Run-scoped ids (`OCR-<run>-...`) exist only to defeat the product's one-issue-per-record rule. AD-5 says reset "clears the engine's store", and the spine does not say where the run counter is kept. If a story keeps it in `OcuRush.Store.Game`, every new game restarts at run 1 and the product may quietly suppress the second game's events, which is the exact failure AD-5 prevents.

**Fix.** Add to AD-5:
> The run number is `^OcuRush.Run`, incremented once by every new game. Reset and a rerun of the installer never clear or lower it. A test plays two games in a row with the same choices and checks that the second raises the same number of issues as the first.

### F7. HIGH. Operational envelope: the online demo has almost no architecture

**What is wrong.** The demo is a scored bonus and must run unattended through voting (December 21 to 27) on code that cannot change after the December 20 freeze. The spine does not cover: how the demo host is deployed (same compose file? a reverse proxy with TLS that exposes only `/ocurush`?); what happens when the container or the production restarts during a game (stale `Store` state, scene processes waiting on dead workflow tasks); journal and log growth from repeated resets over a week; a health check; how the installer knows it is the demo (seat timeout, live weather, dashboard exposure); and what happens when `api.weather.gov` fails during a live game.

**Fix.** Add an AD:
> **AD-17: The demo runs the release unattended.** The demo host runs the release tag's `docker-compose.yml` with an override file that only changes ports and a restart policy, behind a reverse proxy that serves TLS and forwards only `/ocurush` (and the dashboard path if F9 allows it). The installer takes one profile, `local`, `demo` or `test`, which sets `OcuRush.Engine.Config` (weather mode, seat timeout, dashboard link); nothing else differs. On instance or production start the engine resets the world (AD-5) and clears the seat and queue: a game does not survive a restart. Live weather that fails or takes longer than 3 s falls back to the recorded sample for that day, and the scene says so. `OcuRush.Engine.Log` keeps at most a set number of days; the demo profile sets journal purge to one day. `GET /ocurush/api/health` answers 200 with the version, the weather mode and the seat status. Because nothing can change after the freeze, every one of these is in the frozen code and tested on a throwaway stack with the `demo` profile.

### F8. HIGH. AD-10: license units under a queue are not addressed

**What is wrong.** The Community Edition allows 8 users at once. The spike found that an unauthenticated browser game held 1 to 2 units, and many visitors at once was not verified. Queued visitors polling `GET /state` may each hold a unit, so a busy demo could lock out even the seated player.

**Fix.** Add to AD-10:
> `/ocurush/api` uses no CSP session (`UseSession` = 0), so a visitor holds no license unit between calls. Queued visitors poll no faster than every 5 s, and the seated player's page no faster than every 250 ms. The queue is capped (config, default 20); beyond the cap the Api answers `503` with a plain message. A throwaway-stack test with 10 simulated visitors checks that license use stays at or below 4 units.

### F9. MEDIUM-HIGH. Deferred, AD-13, AD-14: the dashboard's access can make units diverge

**What is wrong.** "The dashboard's access on the public demo" is deferred as a question, but it decides AD-13's roles, the installer's users, the README and the page's end-of-season screen. Also: `/csp/sc` needs a login, so the unauthenticated page cannot embed the dashboard on a local install either. AD-14 calls the dashboard "also the end-of-season result", while handoff item 4 puts the result on the page. And on the demo a public dashboard shows the seated player's game to everyone, which is what AD-10 prevents.

**Fix.** Decide now in AD-14:
> The page's end-of-day board and end-of-season result come from the Api (AD-9), computed by `OcuRush.Engine.Score` from `RushLedger`. The IRIS BI dashboard is a separate view linked from the result screen. It shows the same score through a KPI over the `RushLedger` cube, and a test checks that both give the same figure. The installer creates `ocurushviewer` with a role that holds only IRIS BI viewing and the cubes' resources. On a local install its password is generated and printed once by the install script for the person installing, never committed. The demo exposure remains an open question for the planner; until it is answered, the demo does not expose `/csp/sc`.

### F10. MEDIUM. Layer diagram: arrows missing for Install, Api to Production, Content to the art catalog

**What is wrong.** "Arrows are the only allowed dependencies", but the following are missing. (a) The installer calls Engine (snapshot, reset, Config), Production (items), BI (compile cubes) and Api (web applications); none of these arrows is drawn. (b) AD-3 has the Api queue a request into the production. That needs a business service, and the conventions list `OcuRush Decisions`, yet the Production layer row has no such service and there is no Api or Engine to Production arrow. (c) AD-6 has `OcuRush.Content.Vocabulary` read the art ids from `web/art/catalog.json`, so Content depends on Page, which contradicts "Content depends on nothing of ours. Nothing depends on Api or Page." Reviewers applying Rule 6 will flag correct code.

**Fix.** Add the arrows `Install --> Engine`, `Install --> Production`, `Install --> BI`, `Install --> Api` (or state "Install may depend on every layer"), and `Engine --> Production` (through the entry service only). Add `DecisionService (OcuRush Decisions)` to the Production row: "the only way into the production from outside it; the Engine sends with `Ens.Director.CreateBusinessService`". Move the art id list to `content/art-ids.json`, owned by Content. `web/art/catalog.json` must list exactly those ids, checked by a test.

### F11. MEDIUM. Deferred "thresholds": the humidity threshold has no single home, and AD-15's order conflicts

**What is wrong.** The humidity peak is deferred to "season content or the planner". The KPI that raises the humidity issue is created at install, at the "KPIs" step, before content is loaded. One story will hard-code 95% into the KPI definition and another will put it in `season.json`, and they will disagree.

**Fix.** Add to AD-4 or AD-14: "Every threshold a KPI uses (humidity peak, late-truck cutoff) is a game rule in `season.json`. The installer creates or updates the KPI definitions from the loaded season after content is loaded, and switching the active season updates them." Reorder AD-15 so that content load comes before KPIs (see F2).

### F12. MEDIUM. AD-6 and AD-2: how a scene binds to an event, and how many scenes a day

**What is wrong.** The schema stories, the composer story and the play-through story must agree on how the engine chooses a scene for an event: by kind only, by a condition, by designed event id, in what order, and with one scene or several. AD-7's "every scene that can occur" is only decidable if this is fixed. No cap on events per day is set either, though the spike's design has "two to four late trucks a day" plus expiry and humidity. That could mean six scenes a day, against a scene process pool of 3 and the handoff's "ten minutes" for the season.

**Fix.** Add to AD-6:
> Each scene declares `on`: one event kind plus optional conditions from a closed condition vocabulary (`OcuRush.Content.Vocabulary`). The composer takes the first matching scene in the season's declared order. An event with no matching scene is a loader error where it can be detected statically, and a play-through error otherwise. The season's rules set `maxScenesPerDay` (default 3). Detectors write at most that many `RushEvent` rows a day and group like events into one (a payload list). Target: the season plays in about ten minutes.

### F13. MEDIUM. AD-6 and AD-7: the content-session edit loop is not defined

**What is wrong.** Content is written in live sessions with the owner playing. The spine says content is loaded at install, and that changing the design means regenerate and reload. It does not say how a scene edit reaches a running instance without a reinstall, or on which instance sessions run (Rule 21 slots have no OcuRush installed). One story may make content loadable only by the installer.

**Fix.** Add to AD-6:
> `OcuRush.Content.Loader.Reload(seasonId)` reloads and checks a season's scenes and rules on a running instance. The next "New game" plays them, with no reinstall. An edit to the generator's design needs `OcuRush.Install.Installer.Reseason(seasonId)` (regenerate, reload, snapshot). Content sessions run on a local install of the current build, not on a dev slot.

### F14. MEDIUM. AD-4: the generated dataset's location, and the rule that it is never committed

**What is wrong.** AD-15 says the kit's CSVs are never committed. But the generated dataset is also CSV derived from kit rows (the same masters), and the spine names neither where it is written nor whether it may be committed. Staff asked that the CSV files stay out of the repository.

**Fix.** Add to AD-4: "The generated dataset is written only inside the container (under the instance's `mgr/ocurush/season/<id>/`) and is never committed. `.gitignore` excludes `*.csv` everywhere except recorded test fixtures. The bonus claim points to the generator, the design and the reproducibility test."

### F15. MEDIUM. AD-6: "no `$` or `%` figure" does not enforce "every figure fills a slot"

**What is wrong.** "17,204 units", "three trucks" and "12 lots" all pass a `$`/`%` check, yet AD-8 says every figure fills a slot. The check is too weak to prevent text from claiming figures the product never computed.

**Fix.** Change it to: "Narrative text fields contain no ASCII digit and no spelled-out count from a closed list (one to twenty). Numbers, dates and day names come from slots. A field may opt out only with `"literal": true`, which the play-through report lists."

### F16. MEDIUM. AD-7: "committed only with a passing play-through" has no mechanical check

**What is wrong.** Nothing ties a commit to a passing run, so the rule depends on discipline. Because content is written by hand in live sessions, this is where it will slip.

**Fix.** Add: "The play-through writes `content/<season>/playthrough.json` with the season's content hash (SHA-256 over the season folder, report excluded) and the result. It is committed with the content. `ci/gate.sh` fails if any season's current hash differs from its committed passing report."

### F17. MEDIUM. Conventions, "Public text": quiet rules dropped

**What is wrong.** Handoff section 10 has five rules, and the row keeps three. Dropped: the owner is "the owner", with they/them, and no employer is named; and "No file describes how an account that ships with the image can be taken over". The second matters here, because the README's troubleshooting will meet the fresh-instance 401 (tracker issue 2).

**Fix.** Change the row to: "US English, plain words; the owner is 'the owner' (they/them), no employer named; no other entry or entrant named; reference source cited by class and method, never pasted; no file describes how a shipped account can be taken over (the README may say only that the installer changes no shipped account)."

### F18. MEDIUM. README requirements are not captured

**What is wrong.** The capability map points item 8 at `README.md`, but no AD or convention carries the contest's README requirements. These are: a TL;DR at the top, the same on GitHub and Open Exchange; platform requirements; any step that needs `sudo` highlighted; a video or a description of how the app works; the mandatory bonus table; and the "README alone gets it running" rule.

**Fix.** Add a convention row "README": "TL;DR first (the same text as the Open Exchange listing), then the one-command install, then platform requirements (Docker Compose v2, about 7 GB disk for the image, 3 GB RAM, arm64 or amd64), with any `sudo` step marked. Then the task-2 `curl` line, the dashboard's access, a 'What is real here' section, and the bonus table. Every claim matches the code (`product_defaults`: text claims only what the product does). The clean-clone install test follows the README's commands verbatim."

### F19. MEDIUM. Deferred "timing targets": these are architecture, not content

**What is wrong.** AD-3's design rests on the measured timings (advance under 2 s, outcome in about 0.1 s, reset under 1 s). Leaving the targets to "season content or the planner" lets an engine story regress them unnoticed, for example by waiting for `confirmed`.

**Fix.** Decide them in AD-3 or a new row: "Targets on a warm instance: advance to scene ready at most 2 s; choice to outcome shown at most 0.5 s; reset at most 1 s; clean install to playable at most 60 s. The play-through report records each, and the gate fails past 2 times the target."

### F20. MEDIUM. Deferred "amd64 image and a Linux host" is scheduled after the demo must be done

**What is wrong.** The demo is due December 16, and a demo server is very likely amd64 Linux. The spine schedules the amd64 check for December 18 to 19.

**Fix.** "The amd64 check runs at the first demo deployment, no later than December 15. The install rehearsal of December 18 to 19 repeats it."

### F21. MEDIUM. AD-11: fonts and the licence list

**What is wrong.** `tokens.css` owns "type". Most display and web fonts are under the SIL Open Font License, which is not in `licences_allowed`. Adding one is owner_only and would park a page story.

**Fix.** Add to AD-11: "Type uses system font stacks only; no font file ships. Any later font needs an owner ruling (owner_only: licence not in `licences_allowed`)."

### F22. MEDIUM. AD-11 and AD-14: the recorded NWS samples' license is not on the allowed list

**What is wrong.** AD-11 requires every asset not written here to carry a license from `licences_allowed`. The recorded NWS forecasts in `content/weather/` are US government public domain, which is not on the list. The same applies to the kit data if any sample is derived from it.

**Fix.** Make it an open question to the owner: "Recorded NWS samples are public domain (US government work), which is not in `licences_allowed`. Owner ruling needed before the weather story commits them; they are listed in `ASSETS.md` as 'public domain, National Weather Service, fetched <date>'." Alternatively, synthesize the samples from the NWS response shape with invented values, written here.

### F23. MEDIUM. AD-5 and AD-10: reset must also reset the cubes and the KPI values

**What is wrong.** Task 1's KPI "changes as the season is played", and the dashboard reads cubes. After reset deletes rows, the cubes still hold the last game until the next sync, so the next player's first scene and the dashboard can show the previous player's game. The fingerprint does not check it.

**Fix.** Add to AD-5: "Reset ends with a synchronization of every cube the game or the dashboard reads. The starting fingerprint includes the task-1 KPI value for each supplier and the `RushLedger` cube's fact count."

### F24. LOW-MEDIUM. Day 0 against "a clean day 1"

**What is wrong.** AD-5 and AD-15 reset to "day 0" (December 11, the kit's snapshot). AD-10 and the capability map say "a clean day 1". The page and the engine may disagree on what the first screen is.

**Fix.** Add to AD-4: "Day 0 is the starting state (December 11, no scenes, the overnight summary screen). The first advance plays day 1, Monday, December 14. 'A clean day 1' (owner) means a game at day 0 that has not advanced yet."

### F25. LOW. owner_fixed values not restated: "No AI model", originality, audio

**What is wrong.** Two owner_fixed lines are not restated: "No AI model in the product" is absent from the spine, and AD-11 covers original art but not names, music or look. Sound is neither decided nor deferred.

**Fix.** Stack: add "No AI model or AI service in the product (owner)." AD-11: add "Nothing is taken from an existing game: no character, art, music, level, name or look (owner). The game has no audio."

### F26. LOW. AD-14 task 4: the dashboard's minimum content

**What is wrong.** The contest names % expiring inventory, number of late sales orders and total revenue by product, plus "the above functionality". The spine names none of them, and the handoff's "end-of-day board" is not mapped.

**Fix.** "The dashboard shows at least: % of inventory expiring within 21 days (as of the game date), late sales orders, revenue by product, supplier on-time (task 1), current humidity and its issue (task 3), and the season score."

### F27. LOW. AD-15: steps that the inputs require are not listed

**What is wrong.** Three steps are missing from AD-15's list: turning IRIS BI on for `/csp/sc` (platform-facts); creating `ocurushsvc` with no forced password change, given the fresh-instance 401; and confirming that unauthenticated `/ocurush` works on a fresh image without changing `UnknownUser`, which is a shipped account.

**Fix.** Add the steps "enable IRIS BI for `/csp/sc`" and "create `ocurushsvc` with no forced password change". Add an open question: "Confirm on a throwaway stack that unauthenticated `/ocurush` works without changing any shipped account; if it does not, the owner decides."

### F28. LOW. Deferred cites figures absent from its sources

**What is wrong.** The Deferred list cites "the spike's values (95% peak, $100,000 budget)", but neither figure appears in `spike-findings.md` or the other inputs (`product_defaults`: measure, don't guess).

**Fix.** Cite the spike's final report where these figures were measured, or mark them "(inference)".

### F29. LOW. Smaller gaps

- **Stack, IPM `0.10.x`:** not an exact version. Write "tested with IPM 0.10.<n>; the README states the minimum".
- **AD-12 stack names:** `ocr-<purpose>-<n>` does not say where `n` comes from. Use "`n` = the story key". Also add "at most two throwaway stacks at once (about 2.3 GB each), removed by `trap` on failure".
- **Concurrency convention:** name the lock (`^OcuRush.Lock("world")`) and its timeout, and add "no holder of the lock waits on the production" (advance must not hold it while scenes are composed).
- **AD-3:** say how `confirmed` is observed (the decision operation sets it when `completeissueworkflow` returns OK). Add that a decision still `pending` after 15 s becomes `error`, and the page offers a retry.
- **AD-14 task 3:** NWS covers the United States only. Add a check at install that the kit's warehouse coordinates resolve at `api.weather.gov/points`, and otherwise fall back to recorded mode with a README note.
- **Known product defects:** the platform-facts list (issues 4, 5, 7, 8, 10) and the SQL leads (`TIMESTAMP` against `DATETIME`, `%EXACT`, Python `None`) are traps that every gateway story will meet. Add a conventions row "Product defects: guard percentage KPIs against a zero denominator; never search the data API with ISO date-times; never list a custom-object KPI through the listings call; take close time from our ledger; read Boolean attributes through one gateway helper; insert into `SC_Data` without `recordCreatedTime` and `lastUpdatedTime` and check `SQLCODE`."
- **No "Open questions" section:** the dashboard access is phrased as a question under Deferred. Add an Open questions section for it, F22 and F27.
