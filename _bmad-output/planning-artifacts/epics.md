---
status: final
stepsCompleted: [1, 2, 3, 4]
inputDocuments:
  - docs/handoff/ocurush-bmad-handoff.md
  - docs/handoff/contest-facts.md
  - docs/handoff/platform-facts.md
  - docs/handoff/spike-findings.md
  - _bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md
---

# OcuRush - Epic Breakdown

## Overview

This document breaks OcuRush into epics and stories. By the owner's choice there is no PRD and no UX document: the requirements come from the planning handoff (`docs/handoff/ocurush-bmad-handoff.md` and its three companion files), and the technical decisions from the architecture spine (`AD-1` to `AD-19`). The look arrives later as a one-page art direction plus tokens (`docs/art-direction.md`, `web/theme/tokens.css`).

The epics follow the handoff's build order, which is also the cut line: cuts come from the end. One change to that order, asked for by the Contest Planner: the content schema, the loader, the three-day fixture season and the play-through come inside Epic 2, as early as the engine allows, because every later story is tested through them. Epic 5 then completes the content tooling for the owner's content sessions.

Every story runs its gating tests on throwaway `ocr-*` stacks (AD-12), never on the dev slot. "The fixture" means the season `fixture-3day`.

## Requirements Inventory

### Functional Requirements

FR1: One command from a clean clone, on the required image, installs OcuRush; the setup fetches the contest kit at its pinned commit, loads it with the product's loader and checks the row counts.
FR2: A new game returns the warehouse to day 0 (Friday, December 11, 2026) with nothing of an earlier game left: no issues, analyses, workflow tasks, waiting processes, changed stock or orders, ledger rows or score.
FR3: The player advances the warehouse one game day at a time; the advance writes the day's records into the product's tables.
FR4: Each game day's events are raised as the product's own issues by the product's own issue-raising KPIs.
FR5: Each event is a scene: an illustration, a short text and two or three choices, written into the issue's analysis by a process in the product's production.
FR6: The player's choice goes back through the product's workflow (`completeissueworkflow`), is carried out on the product's data, and is recorded in a ledger.
FR7: The next day differs because of earlier choices (consequences land on later days).
FR8: Late suppliers: late-truck scenes quote and use a supplier on-time KPI (contest task 1), which changes as the season is played.
FR9: Expiring stock: an API takes an item and returns the in-stock lot that expires next, skipping expired lots and lots expiring within 21 days (contest task 2); packing and the expiry scenes use the same rule, and a judge can call it.
FR10: Humidity: a weather source is ingested for the warehouse location and an issue is raised when humidity is high (contest task 3); the scene shows the live forecast with its real time, and a recorded sample covers offline play.
FR11: A warehouse dashboard in IRIS BI shows the KPIs Sam cares about (contest task 4); the game's end-of-day board and end-of-season result show the same figures.
FR12: At the end of the season the player sees how they did, in figures the product computed.
FR13: Every scene can show "what is real here": the product's issue, the KPI that raised it, the figures behind the choice and where each came from.
FR14: The season "Rush Week" is five game days, Monday, December 14 to Friday, December 18, 2026, on a designed dataset built by a seeded generator in the kit's CSV format; the number of days is content.
FR15: At day 0 every figure the four tasks report equals what the supplied data gives; the season adds only what lies after the snapshot date, and the README says what it adds.
FR16: The season's content (scenes, choices, effects, text, illustration names, game rules) is data files with one schema and one loader that checks them.
FR17: An automated play-through of the whole season runs every scene and every choice before any content change is saved.
FR18: A content change reloads into a running instance with one command, without a reinstall, followed by the play-through.
FR19: The game plays in a browser page served by the instance; the page has a holiday theme with original vector art drawn in code.
FR20: The online demo is single-seat: one player at a time, a short queue, an idle rule, and a reset between players.
FR21: OcuRush is also an IPM package.
FR22: A README with a TL;DR, the install, the platform requirements, the task-2 call, the dashboard's access, "What is real here" and the bonus table.
FR23: The installer leaves a local install with a read-only viewer account for the dashboard; the demo has none.
FR24: If time allows, a second season from the same generator.

### NonFunctional Requirements

NFR1: Timing on a warm instance (AD-17): advance to every scene ready at most 2 s; click to outcome shown at most 0.5 s; reset at most 1 s; season activation at most 30 s; clean install to playable at most 3 minutes after the image pull.
NFR2: The install works from a clean clone on arm64 macOS and amd64 Linux.
NFR3: Security (AD-13): no `%All` on an unauthenticated application; secrets are never printed, logged or committed; no shipped account is changed; ports bind to 127.0.0.1 by default.
NFR4: Accessibility: motion honors `prefers-reduced-motion`; every illustration has a text equivalent and the game plays without pictures; the game plays by keyboard.
NFR5: Determinism (AD-19): the same season, seed and choices give the same days; gating tests use recorded weather.
NFR6: Public text: US English, plain words; the owner is "the owner" (they/them); no other entry or entrant named; reference source never pasted; no file describes how a shipped account can be taken over.
NFR7: Licenses: every asset not written here is listed with its source and a license from `licences_allowed`; system fonts only.
NFR8: The game is original and has no AI model.
NFR9: The demo runs unattended through voting after the code freeze (AD-18).
NFR10: License use stays at or below 4 of 8 units with 10 visitors (AD-10).

### Additional Requirements

- The architecture spine's 19 decisions bind every story (Rule 6). The ones most stories meet: AD-1 (one gateway, documented REST first, lettered exceptions), AD-2 (two-phase advance), AD-3 (decision status fields), AD-5 (run-scoped ids, reset registry, fingerprint), AD-6 (one loader, closed vocabularies), AD-7 (play-through report with content hash), AD-9 (routes and state contract), AD-12 (throwaway stacks), AD-15 (one installer, its step order), AD-19 (one clock).
- No starter template: the base is the contest image `supplychainorchestrator-community:2026.1-1.7.3` and the spike's measured patterns.
- Custom objects are create-only: `RushEvent`, `RushLedger`, `HumidityReading` are final at the first install.
- The kit's CSV files and the generated dataset are never committed.
- The GitHub Actions workflow runs only on `ci-check/**` and `main`, on the repository's included minutes only (owner ruling); its first run comes right after Epic 1, and more than 10 runs to get it green goes back to the planner.
- Recorded National Weather Service forecast samples may be committed as US government public-domain data, each listed in `ASSETS.md` with its source, fetch time and that status (owner ruling); the ruling adds no license for anything else.

### UX Design Requirements

UX-DR1: `web/theme/tokens.css` holds every color, type, spacing and motion value, from the owner's art direction; components use tokens only.
UX-DR2: The theme's frame comes first: the warehouse in December, palette, snow and lights; the number of illustrated scenes is what flexes.
UX-DR3: One motion module honors `prefers-reduced-motion`.
UX-DR4: Original SVG art drawn in code, one module per art id, listed in `web/art/catalog.json` with alt text, source and license; undrawn art shows its alt text in a framed placeholder.
UX-DR5: The screens follow the spike's flow: overnight summary, then the scene, then an instant result, then the day's board, then the next day; the season ends with the result.
UX-DR6: A "What is real here" panel on every scene.
UX-DR7: Keyboard and tablet use.

### FR Coverage Map

FR1: Epic 1 - install from a clean clone, kit fetched, loaded and checked
FR2: Epic 2 - new game and reset to day 0
FR3: Epic 2 - advance a day
FR4: Epic 2 - events raised as product issues
FR5: Epic 2 - the scene process writes the scene
FR6: Epic 2 - the choice through the workflow, carried out, ledgered
FR7: Epic 2 (mechanism), Epic 3 (consequences across days)
FR8: Epic 3 - supplier events and task 1
FR9: Epic 3 - expiry events and task 2
FR10: Epic 3 - humidity events and task 3
FR11: Epic 7 - IRIS BI dashboard; Epic 3 - the game's board from the same KPIs
FR12: Epic 3 - score and season result
FR13: Epic 2 (the `real` block), Epic 7 (the panel)
FR14: Epic 2 (generator foundation), Epic 6 (Rush Week design and content)
FR15: Epic 2 (day-0 test), Epic 6 (designed week, README text)
FR16: Epic 2 (schema and loader), Epic 5 (complete checks)
FR17: Epic 2 (play-through), Epic 5 (full coverage and gate)
FR18: Epic 5 - reload in one command
FR19: Epic 4 - the page and its theme
FR20: Epic 4 - seat, queue, reset between players
FR21: Epic 8 - IPM package
FR22: Epic 8 - README
FR23: Epic 7 - viewer account
FR24: Epic 11 - a second season [AMENDED 2026-12-14, owner decision U-171 (relayed by the Contest Planner): Epic 9 holds Story 9.0 only and merges on its green hosted run; the second season moved to Epic 11, Story 11.1.]

## Epic List

### Epic 1: Install from a clean clone
A judge clones the repository, runs one command, and has the contest image running with the kit loaded and checked, OcuRush's product objects in place and a health page answering, on arm64 macOS and amd64 Linux.
**FRs covered:** FR1, NFR2, NFR3 [AMENDED 2026-12-03, Epic 1 retro: FR23's viewer account is made in Story 7.1; no Epic 1 story prepared it]
**Depends on:** none. **Opens after:** nothing; it is first.

### Epic 2: One game day, end to end
A player (through the API and the scripted play-through) starts a new game on the three-day fixture, advances a day, sees the day's issue raised by the product as a scene, chooses, sees the choice carried out at once and confirmed behind it, and finds the next day changed. The content schema, the loader, the generator's kit-passthrough and the play-through exist from here on.
**FRs covered:** FR2, FR3, FR4, FR5, FR6, FR7, FR13 (data), FR14 (foundation), FR15 (day-0 test), FR16, FR17
**Depends on:** Epic 1. **Opens after:** Epic 1.

### Epic 3: The three problems bite
Late suppliers, expiring stock and humidity each raise their scenes on their contest task (supplier on-time KPI, next-expiring-lot API, weather ingestion and humidity KPI), consequences land on later days, and the season ends with a score from the product's KPIs. The engine is complete.
**FRs covered:** FR7, FR8, FR9, FR10, FR11 (board), FR12
**Depends on:** Epic 2. **Opens after:** Epic 2.

### Epic 4: The game in a browser, with the holiday theme
A visitor plays the season in a themed browser page: they take the single seat or wait in the queue, and every player starts from a clean day 1. The frame, palette and snow come first; illustrations follow as time allows.
**FRs covered:** FR19, FR20, NFR4, NFR7, NFR10, UX-DR1 to UX-DR5, UX-DR7
**Depends on:** Epic 3. **Opens after:** Epic 3.

### Epic 5: Content sessions toolkit
The owner edits scenes or the season's design in a live session, reloads it into a running instance with one command, and gets a play-through report that covers every scene and choice before the change is saved.
**FRs covered:** FR16, FR17, FR18
**Depends on:** Epic 2. **Opens after:** Epic 4 (one lane).

### Epic 6: Rush Week
The five-day season exists: the generator designs the week on top of the unchanged supplied data, and a complete first draft of the season's scenes plays start to finish and passes the play-through, ready for the owner's sessions to rewrite.
**FRs covered:** FR14, FR15
**Depends on:** Epic 3, Epic 5. **Opens after:** Epic 5.

### Epic 7: The dashboard and "What is real here"
A judge on a local install opens the IRIS BI warehouse dashboard with the viewer account and sees the same figures as the game's board; every scene shows where its figures came from.
**FRs covered:** FR11, FR13, FR23, UX-DR6
**Depends on:** Epic 3, Epic 4. **Opens after:** Epic 6.

### Epic 8: Ship it: IPM, the single-seat demo, the README
OcuRush installs through IPM, the demo profile runs unattended, and the README gets a judge from clone to playing in five minutes.
**FRs covered:** FR21, FR22, NFR9
**Depends on:** Epic 4, Epic 6, Epic 7. **Opens after:** Epic 7.

### Epic 10: External BI report (Superset)
A judge opens a prebuilt Apache Superset dashboard over the game's SC data and, with a native filter, picks what Sam must act on and decides. Added by the owner on 2026-12-04 (inbox U-24) for the external-BI bonus; not a release gate.
**FRs covered:** the contest's external-BI bonus (owner decision U-24)
**Depends on:** Epic 8. **Opens after:** Epic 8; runs before Epic 9.

## Epic 9: Epic 8 deferred cleanup
The release work Epic 8's retrospective found (Story 9.0 only), merged into the feature branch before the release. [AMENDED 2026-12-14, owner decision U-171 (relayed by the Contest Planner): Epic 9 holds Story 9.0 only and merges on its green hosted run; the second season moved to Epic 11, Story 11.1.]
**FRs covered:** none new (Epic 8's cleanup)
**Depends on:** Epic 8. **Opens after:** Epic 8.

### Epic 11: A second season (if time allows)
A second, shorter season from the same generator, chosen at install or by reload. [ADDED 2026-12-14, owner decision U-171: moved from Epic 9. If time allows: done and green by December 19, otherwise it waits until after the contest; no partial season ships. It runs in a run of its own, on the owner's attended launch.]
**FRs covered:** FR24
**Depends on:** Epic 6. **Opens after:** Epic 9.

## Epic 1: Install from a clean clone

A judge clones the repository, runs one command, and has the contest image running with the kit loaded and checked, OcuRush's product objects in place and a health page answering. Governing decisions: AD-1, AD-12, AD-13, AD-15.

### Story 1.1: Throwaway stacks and the one-command form

As a builder of OcuRush,
I want committed scripts that start and remove a throwaway instance of the contest image, and a decided one-command form,
So that every later story installs and tests on a fresh instance, never on the dev slot.

**Acceptance Criteria:**

**Given** a clean clone on a machine with Docker and the `docker compose` plugin
**When** `ci/stack.sh up <story-key> <purpose>` runs
**Then** a compose project named `ocr-<story-key>-<purpose>` starts from the pinned image with its ports bound to 127.0.0.1 on free ports, and the script prints the project name and ports
**And** `ci/stack.sh down <name>` removes the project and its volumes, and a failing script removes what it started (trap)

**Given** the repository's `docker-compose.yml`
**When** it is read
**Then** every published port is bound to 127.0.0.1 by default (AD-13)

**Given** how the image keeps its durable data (measured on a throwaway stack and recorded in the story)
**When** the story closes
**Then** the one-command form (install at image build, at first start, or by a wrapper script) is decided, written into the spine's Deferred item as resolved (Rule 20), and `ci/gate.sh` exists as the local gate's entry point (running whatever suites exist so far)

**And** `.gitignore` excludes `*.csv` outside test fixtures, and the repository has the folder layout of the spine's Structural Seed

### Story 1.2: The installer loads the supplied data

As a judge,
I want the one command to fetch the contest kit at its pinned commit and load it with the product's own loader,
So that the instance holds exactly the supplied data, checked.

**Acceptance Criteria:**

**Given** a fresh throwaway stack
**When** the one command runs `OcuRush.Install.Installer.Run(root, profile)`
**Then** the kit's 17 files are fetched at commit `90f15b90705043aab2cd79092db925acc3604a62` and each is checked against the committed SHA-256 manifest; a mismatch stops the install with a plain message
**And** the BOM file is fixed (file name, headers, YES/NO to 1/0) and the data is loaded with `SC.Core.Util.DataLoader`, and the row counts are checked against the kit's (e.g. 120 inventory lots, 1,777 supply shipments); a short count stops the install
**And** a cube build that fails on its lock is retried

**Given** the installer has already run
**When** it runs again
**Then** it finishes without error and the counts are unchanged (idempotent)

**Given** the install test (`ci/install-test.sh`)
**When** it runs from a clean clone with the README's commands verbatim
**Then** it reports the elapsed time and the counts, and removes its stack
**And** no CSV file is committed

- DW-6: create a minimal README install section here (1.2's and 1.5's tests run its commands verbatim); 8.3 completes it (ledger; routed by readiness 2026-12-03)
- DW-13: confirm whether the kit's CSV headers load unchanged through the product's loader or need mapping, and record which route needs it (ledger; routed by readiness 2026-12-03)
- DW-16: when this story adds `build:` to `docker-compose.yml`, make `ci/stack.sh` remove a built image left by a failed `up`, make `down` remove the built image, and bound the build by a timeout (ledger; routed by harvest 2026-12-03)
- DW-18: add a `.dockerignore` so the build context takes only what a clean clone has (ledger; routed by cr 2026-12-03)
- DW-19: say and test how OcuRush's classes are loaded into the image before `Installer.Run` runs at build (ledger; routed by cr 2026-12-03)
- DW-20: the README's install names `OCURUSH_WEB_PORT` for a judge whose port 52773 is taken (ledger; routed by cr 2026-12-03)

### Story 1.3: The product gateway and the service user

As a builder of OcuRush,
I want one gateway that calls the product's documented REST API as a dedicated service user,
So that every later story reaches the product one way, with every call logged.

**Acceptance Criteria:**

**Given** the installer
**When** it runs
**Then** it creates `ocurushsvc` with a random password, no forced password change and only the product API roles the gateway needs, stores the password as an interoperability credential, and never prints, logs or writes it (AD-13)
**And** it changes no shipped account

**Given** `OcuRush.Product.Gateway`
**When** it calls a documented route (for example `GET /api/SC/scmodel/v1/objects`) over loopback
**Then** it returns the parsed reply and records the call (method, path, status, milliseconds, run, day, event uid when known) in the call log
**And** a non-2xx reply becomes an error status with the product's message, without its `ERROR #` prefix repeated

**Given** the gateway's source
**When** the lettered-exception unit test runs
**Then** it fails on any gateway method that calls `SC.*`, `Ens*` or `Security.*` in-process without an AD-1 letter in its doc comment, and on any such call outside `OcuRush.Product.*`

- DW-26: decide whether test classes may query product tables outside the gateway; the gateway-boundary test enforces the answer, and an exemption is written into the spine (Rule 20) (ledger; routed by cr 2026-12-03)

### Story 1.4: OcuRush's product objects and a health page

As a judge,
I want the install to create the game's production items and web applications,
So that the instance is ready for the game and answers a health check.

**Acceptance Criteria:**

**Given** the installer on a fresh stack
**When** it runs
**Then** the installer's production step adds items from one list through the `Ens.Config` API, idempotently, without editing the product's production class; this story adds `OcuRush Workflow` (`EnsLib.Workflow.Operation`, with its role) and sets the `Queue Issue Analysis` poll interval to 1 s, and each later story that writes a production host adds its item to the same list (`OcuRush Scene` in 2.5, `OcuRush Entry` and `OcuRush Choice` in 2.6, `OcuRush Weather` in 3.3)
**And** after a production restart every listed item and the 1 s poll remain (test)

**Given** the web applications `/ocurush` (static) and `/ocurush/api`
**When** a browser on the host opens `/ocurush/` and `GET /ocurush/api/health`
**Then** the page placeholder loads and the health route answers `200` with the version (later stories add the weather mode and seat status)
**And** both applications are unauthenticated with the role `OcuRushPlayer`, never `%All`, and `/ocurush/api` uses no CSP session

**Given** a fresh image
**When** the unauthenticated applications are tried without changing any shipped account
**Then** the result is recorded in the story; if they cannot work that way, the story stops with a question for the owner (AD-13)

- DW-11: the installer enables IRIS BI for /csp/sc (AD-15 step 2) (ledger; routed by readiness 2026-12-03)

[AMENDED 2026-12-03, unattended ruling: split. The custom objects and the cube classes over them moved to Story 1.6, because they are created through the gateway's REST call, which Story 1.3 builds.]

### Story 1.5: The amd64 install check on GitHub Actions

As the owner,
I want one small workflow that installs OcuRush from a clean clone on amd64 Linux and runs the scripted check,
So that the judges' most common platform is proven early, not at the release.

**Acceptance Criteria:**

**Given** `.github/workflows/amd64-install.yml`
**When** it is read
**Then** it runs on `ubuntu-24.04`, triggers only on pushes to `ci-check/**` and `main`, has `permissions: contents: read`, and uses no secrets
**And** it runs the README's one command from a clean clone, then the health check (and the scripted play-through once it exists), and fails on any error

**Given** the owner's ruling (included Actions minutes only)
**When** the story closes
**Then** the workflow has run green at least once from a push to a `ci-check/` branch, on amd64 Linux, and the run's link is recorded in the story
**And** if getting it green takes more than 10 runs, the story stops with a question for the planner

- DW-27: the README's port override for a judge who needs `sudo` reads `sudo OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait` (sudo drops a variable set before it) (ledger; routed by unattended veto ruling 2026-12-03)

### Story 1.6: The game's custom objects and their cubes

[ADDED 2026-12-03, unattended ruling: split from Story 1.4. It uses Story 1.3's gateway and service user.]

As a builder of OcuRush,
I want the install to create the game's custom objects and the cubes over them,
So that later stories can write events, ledger rows and humidity readings that the product's KPIs read.

**Acceptance Criteria:**

**Given** the installer on a fresh stack
**When** it runs
**Then** the custom objects `RushEvent` (with a `payload` JSON attribute), `RushLedger` and `HumidityReading` are created through the documented data model API, through the gateway as the service user (AD-1, AD-13), then the cube classes in `src/OcuRush/BI/Late/` are loaded and compiled by the installer
**And** a second run finds the objects and changes nothing (create-only)

- DW-4: decide HumidityReading's record shape so the humidity KPI raises one issue per day (daily row, or payload JSON) before the create-only object is made; record it in the spine (ledger; routed by readiness 2026-12-03)
- DW-5: list RushLedger's and HumidityReading's attributes in the spine before they are created (create-only), or give each a payload JSON attribute (ledger; routed by readiness 2026-12-03)
- DW-35: after this story commits, the lead pushes the epic head to `ci-check/epic1-amd64` again so the amd64 workflow proves the whole install epic (AD-12) (ledger; routed by cr 2026-12-03)

### Story 1.7: Epic 1 gap-fill

[ADDED 2026-12-03, unattended ruling: gap-fill (doctrine U10), chartered while Story 1.3 waits on the owner and Story 1.6 waits on Story 1.3. Its acceptance criteria are ledger entries this epic owns that do not need Story 1.3.]

As a builder of OcuRush,
I want the install and the unit suite free of the two known flakes,
So that a red gate or a red amd64 run always means a real defect.

**Acceptance Criteria:**

- DW-34: find out whether the install's cube rebuild can lose a lock race with the product's every-minute synch task (a cube `build` event row with no size, EventStatus #20005) and make the install retry or fail on it with a plain message, so a fresh install never ends with a cube left unbuilt and "Install: done" printed (ledger; routed by unattended gap-fill ruling 2026-12-03)
- DW-31: make `OcuRush.Test.Production`'s `TestDriftedSettingIsCorrected` wait for a documented readiness signal of the `Queue Issue Analysis` job before it asks the job to stop, or restructure the test so it no longer races the restart; the test passes repeatedly on a long-lived stack (ledger; routed by unattended gap-fill ruling 2026-12-03)

## Epic 2: One game day, end to end

A player, through the API and the scripted play-through, starts a new game on the fixture, advances a day, sees the day's issue raised by the product as a scene, chooses, and finds the next day changed. Governing decisions: AD-2 to AD-9, AD-16, AD-17, AD-19. Milestone: one game day plays end to end in the real code by Tuesday, December 8.

### Story 2.0: Epic 1 Deferred Cleanup

[ADDED 2026-12-03, unattended: Story X.0 from Epic 1's retrospective (epic-1-retro-2026-12-03.md).]

As a builder of OcuRush,
I want the product gateway split by concern before Epic 2 adds more lettered calls,
So that each AD-1 letter lives in a small class and the letter test stays readable.

**Acceptance Criteria:**

**Given** `OcuRush.Product.Gateway` (about 1,360 lines, 58 methods, every product call of Epic 1)
**When** this story is done
**Then** its methods are split into per-concern classes under `OcuRush.Product.*` (for example kit and cubes, production, security and the service user, REST and the call log), each lettered method keeps its AD-1 letter, and every caller (installer, tests, `ci/install-test.sh`) uses the new homes
**And** the package-wide letter test (`OcuRush.Test.Boundary`) still passes and still fails on an unlettered call, the unit, shell and install gates pass, and no behavior changes (the install output and the call log are the same)

- Source: epic-1-retro-item-1 (split the gateway before Story 2.4 adds AD-1 letters (a), (e), (f) and (g)) (retro; x0 2026-12-03)

### Story 2.1: The content schema, the loader and the fixture

As the season's author,
I want one schema for seasons and scenes and one loader that checks them,
So that content can never break the engine.

**Acceptance Criteria:**

**Given** the `OcuRush.Content.*` schema classes (all extending `%JSON.Adaptor`, unknown fields refused) and `OcuRush.Content.Vocabulary` (event kinds `supplier`, `expiry`, `humidity`; trigger conditions; effect verbs with parameter shapes; text slots per kind)
**When** `OcuRush.Content.Loader` loads `content/fixture-3day/`
**Then** it accepts it and returns the loaded copy (days, design, rules including `maxScenesPerDay`, scenes in declared order)

**Given** a season folder with several faults (a duplicate id, an unknown field, a bad reference, a scene with one option, an unknown verb, slot or art id, an ASCII digit in narrative text not marked `literal`)
**When** the loader runs
**Then** it reports every fault, each with its file and JSON path, and accepts nothing

**And** `content/art-ids.json` exists; a unit test fails if the vocabulary's verbs and the `OcuRush.Engine.Effect.*` classes differ
**And** the loader is the only code that opens content files (a test searches the source)

### Story 2.2: Season activation and the generator's kit passthrough

As a judge who knows the supplied data,
I want the active season's dataset to come from a deterministic generator that keeps every kit row,
So that day 0 shows exactly the figures the supplied data gives.

**Acceptance Criteria:**

**Given** `OcuRush.Season.Generator` (Embedded Python, standard library only) and the fixture's design
**When** `OcuRush.Install.Installer.ActivateSeason("fixture-3day")` runs
**Then** it loads and checks the season's content, generates a dataset in the kit's file names and headers that keeps every kit row, loads it with the product's loader and checks counts, syncs cubes; the KPI-definition step arrives with 2.4 (expiry) and 3.1 (task 1), and the starting snapshot with 2.3 [AMENDED 2026-12-03, Story 2.2 plan, unattended ruling U-17]

**Given** the same kit commit, design and seed
**When** the generator runs twice
**Then** the files are byte-identical; and a changed design field changes them (tests)
**And** the generator reads no clock and takes its design only from the loader's copy

**Given** an activated season at day 0
**When** the day-0 test reads the four tasks' figures through the product
**Then** they equal reference figures computed independently from the kit's files: 122,783 units in 120 lots; 8 expired lots with 5,091 units; 54 lots with 64,569 units expiring within 21 days; the next-expiring lot per item (each supplier's on-time share moved to 3.1, DW-2) [AMENDED 2026-12-03, Story 2.2 plan, unattended ruling U-17]
**And** the generated files are written only inside the container and never committed

- DW-2: the day-0 test and the 2.3 reset fingerprint read the task-1 KPI and the next-expiring lot, which exist only from 3.1 and 3.2: create them earlier or limit the tests to figures that exist and extend them in 3.1 and 3.2 (ledger; routed by readiness 2026-12-03)
- DW-7: measure what the product's loader does on a second load of every kit row (replace, append or upsert) and record the rule (ledger; routed by readiness 2026-12-03)
- DW-12: mark the spine's Deferred item on which kit rows the generator keeps as resolved by AD-4 (ledger; routed by readiness 2026-12-03)
- DW-29: once ActivateSeason adds rows to the kit tables, Kit.State reads partial and a repeat Installer.Run stops; define how the installer recognizes a loaded season so AD-15's repeat install keeps working (ledger; routed by readiness 2026-12-03)

### Story 2.3: New game, run number and reset

As a player,
I want "New game" to put the warehouse back exactly as the season starts,
So that no earlier game leaks into mine.

**Acceptance Criteria:**

**Given** `^OcuRush.Run`, `OcuRush.Store.*`, `OcuRush.Engine.Clock` and `OcuRush.Engine.ResetRegistry`
**When** a new game starts
**Then** the run number increases by one, the game is at day 0 on the season's day-0 date, and `Clock.Today()` returns it

**Given** a game whose day writes changed registry tables (inserted `OCR-<run>-` rows, changed columns)
**When** reset runs
**Then** it marks the game `resetting`, deletes the game's `OCR-` rows, restores the registry's columns from the snapshot, clears store, ledger and score, syncs the cubes, and leaves `^OcuRush.Run` untouched; the deletion of issues, analyses and options arrives with 2.4, and the queue purge, the abort of waiting scene processes and the deletion of workflow tasks with 2.5 [AMENDED 2026-12-04, Story 2.3 plan, unattended ruling U-18]
**And** the starting fingerprint (counts and unit and dollar totals per registry table, ledger cube fact count, zero issues and ledger rows) matches exactly; the task-1 KPI per supplier joins it in 3.1, zero analyses in 2.4, zero tasks and processes in 2.5 [AMENDED 2026-12-04, Story 2.3 plan, unattended ruling U-18]
**And** reset takes at most 1 s on a warm instance

**And** a unit test fails if any OcuRush class reads the real clock outside the allowed uses (AD-19), and another checks every gateway world-write declaration against the reset registry (AD-1 (e))
- `ActivateSeason` takes the starting snapshot of the reset registry's columns (moved from 2.2; unattended ruling U-17)
- DW-51: an activation stopped between loading its rows and keeping its record does not resume through Installer.Run (the kit step reads partial first); keep the record before the cube rebuild so a repeat Run resumes, and test it through Run (ledger; routed by lead 2026-12-04)

### Story 2.4: The product raises an event's issue, and reset removes it

[ADDED 2026-12-04, unattended ruling: split of the written Story 2.4 into 2.4, 2.4b, 2.4c, 2.4d; every AC kept]

As a player,
I want each event row to become the product's own issue, raised by its kind's KPI through the documented call, and every issue gone after a reset,
So that every scene stands on a real product issue and no issue reaches the next game.

**Acceptance Criteria:**

**Given** an installed instance
**When** `ActivateSeason` runs
**Then** it creates or updates the issue-raising KPI definition of each event kind its scenes use through the documented call (expiry: `OcuRushExpiry` over `OcuRushEventCube`) (moved from 2.2; U-17)

**Given** an expiry `RushEvent` row and the event cube rebuilt
**When** the gateway sends `POST /api/SC/scbi/v1/kpiissues` as `ocurushsvc`
**Then** the product holds one issue for the row, raised by that KPI (DW-41: a missing SQL `SELECT` on the cube's listing table, fixed within REST; letter (j) not used)

**Given** a game with issues and analyses
**When** reset runs
**Then** it deletes the game's issues, analyses and options (AD-1 (g)), and the fingerprint counts zero analyses (moved from 2.3; U-18)

- DW-41: diagnosed: a missing SQL SELECT on the event cube's listing table for the service user; fixed within REST, letter (j) not used (ledger; owner U-12)
- DW-55: the product cube sync checks its synch rows as BuildProductCubes checks its build rows (ledger; routed by harvest 2026-12-04)

### Story 2.4b: The day's world step

[ADDED 2026-12-04, unattended ruling: split of the written Story 2.4 into 2.4, 2.4b, 2.4c, 2.4d; every AC kept]

As a player,
I want each game day to move the warehouse's stock by a written rule,
So that every day starts from what the last one left.

**Acceptance Criteria:**

**Given** the recorded world-step rule (DW-1: the tables and columns written, a delivery becoming stock, packing need as daily demand times BOM quantity, packing from the oldest good stock first, order fulfilment, a late sales order) and the calendar rule (DW-9: what an advance does with the dates between day 0, Friday December 11, and day 1, Monday December 14, and the fixture's dates recorded)
**When** the engine's world step runs for a game day under the world lock
**Then** arrivals land and packing uses the oldest good stock first as the rule says, each write goes through one AD-1 (e) gateway method whose declaration is in the reset registry, and a reset afterwards returns the starting fingerprint
**And** the same season, seed and day give the same writes (test)

- DW-1: record the world-step rule: tables written, delivery to stock, packing need, order fulfilment, a late sales order (ledger; routed by readiness 2026-12-03)
- DW-9: state what the first advance does with the weekend between day 0 (Fri Dec 11) and day 1 (Mon Dec 14), and record the fixture's dates (ledger; routed by readiness 2026-12-03)

### Story 2.4c: An advance raises the day's issue

[ADDED 2026-12-04, unattended ruling: split of the written Story 2.4 into 2.4, 2.4b, 2.4c, 2.4d; every AC kept]

As a player,
I want "advance" to move the warehouse one day and have the product raise the day's issue,
So that every scene is the product's own issue.

**Acceptance Criteria:**

**Given** a new game on the fixture at day 0
**When** the engine's advance runs
**Then** phase 1 (under the world lock, in one transaction) applies the day's world writes (2.4b), writes the day's `RushEvent` rows with `OCR-<run>-D<day>-<kind>-<seq>` uids, chooses each event's scene by trigger (AD-16) and writes `Store.Scene` rows with `sceneId` = the event uid, and commits with the day `raising`
**And** phase 2 syncs cubes, raises the KPI issues through the documented `kpiissues` call and starts analysis, then marks the day `open`; rerunning phase 2 changes nothing
**Given** one event kind wired end to end (expiry, using a first version of the next-good-lot rule)
**When** the advance completes
**Then** the product holds one issue per event, raised by the event kind's issue-raising KPI
**And** an event whose issue has not reached `workflow` 10 s after phase 2 is marked `failed` with a plain message and does not block the day
- The advance plans the world step (`Engine.World.Plan`) before taking the world lock and, under it, rolls its whole transaction back whenever `Engine.World.Apply` returns an error (from 2.4b)
- DW-67: the advance refuses while a reset is in progress, because `Engine.Reset` restores the tables outside the world lock and an `Apply` in that window would insert lots the reset misses (ledger; routed by cr 2026-12-04)

### Story 2.4d: The game's routes

[ADDED 2026-12-04, unattended ruling: split of the written Story 2.4 into 2.4, 2.4b, 2.4c, 2.4d; every AC kept]

As a player,
I want to start a new game and advance a day through the API,
So that the page and the play-through drive the real engine.

**Acceptance Criteria:**

**Given** an installed instance
**When** `POST /ocurush/api/game` is sent
**Then** it starts a new game through `Engine.Reset.NewGame`, also while `Engine.Reset.InProgress()`, because a new game is the only recovery from a stopped reset (DW-58); `POST /ocurush/api/day/advance` runs the advance (2.4c), and every other mutating route answers `409 reset-in-progress` while `InProgress()` (moved from 2.3; U-18)

**Given** a request to `/ocurush/api` (`OcuRushPlayer`, `%DB_SC:R`)
**When** it writes the run, the game row, the store and the call log
**Then** it succeeds through the access the lead rules for DW-39, `OcuRushPlayer` never gains credential-store access, and a test runs `Gateway.Rest` from such a request (call-log row written, output captured, reply intact) (DW-39, DW-43)
**And** `Gateway.Refusal` sends only the methods and paths on an allowlist of the product routes the game uses (DW-43)

- DW-39: a player request writes the run, the game row, the store and the call log through the access the lead rules (ledger; routed by harvest 2026-12-03)
- DW-43: test Gateway.Rest from an OcuRushPlayer request and add a method-and-path allowlist to Gateway.Refusal (ledger; routed by x0 2026-12-03)
- DW-58: POST /game is never refused with 409 reset-in-progress (ledger; routed by cr 2026-12-04)
- DW-69: the routes run advance, new game and reset one at a time, so an advance's phase 2 never overlaps a second advance or a reset (ledger; routed by harvest 2026-12-04)
- DW-74: the full unit suite passes on a fresh stack three runs in a row; the advance and reset tests start from a reset and assert a clean start, so no test inherits a game, an analysis or a lock another left behind (ledger; routed by lead 2026-12-04, priority)

### Story 2.5: The scene appears

[ADDED 2026-12-04, unattended ruling: split of the written Story 2.5 into 2.5 and 2.5b; every AC kept]

As a player,
I want the day's issue to arrive as a scene with its situation, stakes and options,
So that I can decide.

**Acceptance Criteria:**

**Given** an issue raised for a `Store.Scene`
**When** `OcuRush Scene` runs its analysis
**Then** it looks the scene up by the issue's record uid (the story adds `OcuRush Scene`, pool at least 3, to the installer's item list), composes it from the content scene with every slot filled through the gateway, writes situation, stakes, recommendation and two or three options into the issue's analysis and action scenarios, and waits on a task to `OcuRush Workflow`
**And** it never chooses content and never opens the issue object before reporting an action status
**And** advance to every scene ready takes at most 2 s on a warm instance

- DW-44: EnsureProductionItems reconciles an existing item's ClassName, PoolSize and Enabled and updates the running production whenever it is out of date (ledger; routed by x0 2026-12-03)
- Reset purges the queue of every OcuRush production item that exists, aborts waiting scene processes and deletes their workflow tasks, and the fingerprint counts zero tasks and processes (moved from 2.3; U-18)
- A reset after a scene leaves none of its options (moved from 2.4; U-19)
- DW-73: reset deletes the game's analyses (any status, above all `created`) before or together with their issues, never leaving an analysis whose issue is gone; a test resets right after an advance with an analysis still `created` and then shows a later analysis completes (product tracker issue 13) (ledger; routed by lead 2026-12-04)

### Story 2.5b: The state shows the scene

[ADDED 2026-12-04, unattended ruling: split of the written Story 2.5 into 2.5 and 2.5b; every AC kept]

As a player,
I want to read the game and today's scenes from one route,
So that the page and the play-through see what the product holds.

**Acceptance Criteria:**

**Given** the scene is ready
**When** `GET /ocurush/api/state` is read
**Then** the reply matches `tests/contract/state-shape.json`: the game (season, day, date, phase) and the scene (id, kind, art, mood, text, options, decision, `real` block with the issue, the raising KPI, every figure with its source, and the calls made)
**And** `docs/api.md` describes the routes and the state shape
**And** advance to every scene ready, read through `GET /state`, takes at most 2 s on a warm instance

### Story 2.6: A choice is accepted at once

[ADDED 2026-12-04, unattended ruling: split of the written Story 2.6 into 2.6, 2.6b, 2.6c; every AC kept]

As a player,
I want my choice accepted the moment I make it,
So that I never wait five seconds for the product.

**Acceptance Criteria:**

**Given** a ready scene
**When** `POST /ocurush/api/scenes/<sceneId>/choice` is sent with an option
**Then** it answers `202`, records a `Decision` (`status` `pending`, `productStatus` `awaiting`, run-stamped) and sends a request through `OcuRush Entry` to `OcuRush Choice` (both added to the installer's item list, `OcuRush Choice` with pool at least 3), which calls `completeissueworkflow` through the gateway
**And** the same option posted again answers `202`; a different option answers `409`
**And** work stamped with an earlier run is refused, and a reset 100 ms after a choice leaves the starting fingerprint 15 s later (AD-5)

- While a choice is unconfirmed, `GET /state` reads the issue from the issue cache, not live from the product (AD-3) (from 2.5b)

### Story 2.6b: The choice is carried out

[ADDED 2026-12-04, unattended ruling: split of the written Story 2.6 into 2.6, 2.6b, 2.6c; every AC kept]

As a player,
I want my choice carried out on the warehouse,
So that tomorrow reflects what I did.

**Acceptance Criteria:**

**Given** a choice was accepted
**When** the product completes the workflow
**Then** the scene process resumes, the engine applies the option's effects under the lock (at least two effect verbs on the fixture), writes ledger rows, reports the action status, and `status` becomes `applied`
**And** effect work stamped with an earlier run is refused under the lock (the 2.6 reset test, with effects)
**And** the new day's world reflects the earlier choice (test)

- DW-14: align the timing bound with AD-17: 0.5 s target for the outcome shown, 2 s test bound for applied (ledger; routed by readiness 2026-12-03)
- DW-72: once a choice is applied, a scene whose issue has left `open` no longer blocks the next advance (ledger; routed by harvest 2026-12-04)

### Story 2.6c: The product confirms the choice

[ADDED 2026-12-04, unattended ruling: split of the written Story 2.6 into 2.6, 2.6b, 2.6c; every AC kept]

As a player,
I want to see that the product confirmed my choice,
So that a choice never hangs.

**Acceptance Criteria:**

**Given** `completeissueworkflow` has returned
**When** `OcuRush Choice` reads the issue every 0.5 s for at most 20 s
**Then** `productStatus` becomes `confirmed` when the issue is closed, or `actionError` otherwise; until then every read of that issue comes from the issue cache
**And** the next advance first repairs any `actionError` of earlier days and does not wait on `awaiting`

### Story 2.6d: A choice that was not carried out can be chosen again

[ADDED 2026-12-05, unattended ruling U-32: split of Story 2.6c; takes DW-10 and the "choose again" half of 2.6c's user story; no AC of the written Story 2.6 dropped]

As a player,
I want to choose again when my choice could not be carried out,
So that a choice never hangs.

**Acceptance Criteria:**

**Given** a decision still `pending` 15 s after the click
**When** the state is read
**Then** it shows `failed` and the scene stays `ready`
**And** a choice of any option of that scene answers `202` and records a new decision that is then carried out

**Given** a re-choice of a scene whose workflow task was already completed
**When** it is sent
**Then** `OcuRush Choice` has the product analyze the issue again, and the new choice is carried out and confirmed

- DW-10: AD-3's 15 s pending-to-failed rule and the re-choice semantics (vs the 409 for a different option) (ledger; routed by readiness 2026-12-03; moved from 2.6c by U-32)
- DW-89: a staged report that closes the issue after the confirmation gave up leaves the cache at `closed`, so the next advance marks the decision `repaired` without a product call (ledger; routed by 2.6c harvest 2026-12-05)
- DW-86: a test shows `SceneProcess.OnResponse` returning `ReportAction`'s error after an applied choice whose report fails (ledger; reopened 2026-12-05, 2.6c QA built the `workflow action error` fixture)

### Story 2.7: The play-through and the content gate

As the season's author,
I want a scripted play-through that runs every scene and every choice through the real product,
So that a content change that has never been played cannot be saved.

**Acceptance Criteria:**

**Given** the active fixture season and recorded weather mode
**When** `OcuRush.Engine.PlayThrough` runs (via `ci/content-gate.sh <stack> fixture-3day`)
**Then** it plays paths at machine speed through the real pipeline until every scene that can occur and every option of it has been taken, and reports unreachable scenes, unfilled slots, effect errors, scenes not reaching `workflow`, decisions not reaching `applied`, literal text fields, the AD-17 timings and the reset fingerprint
**And** it refuses to run if the season is not the active one or its dataset does not match the snapshot

**Given** a passing run
**When** it finishes
**Then** it writes `content/fixture-3day/playthrough.json` with the season folder's SHA-256 and the result, and `ci/gate.sh` fails if a season's current hash differs from its committed passing report

**And** two full games in a row raise the same issues, and the second starts from the starting fingerprint (test)

- DW-33: the amd64 workflow (`.github/workflows/amd64-install.yml`) runs the scripted play-through after its health check, and the workflow test's expected step list is updated (AD-12) (ledger; routed by unattended veto ruling 2026-12-03)
- DW-52: measure reset's time on a warm instance after the play-through against AD-17's 1 s (ledger; routed by harvest 2026-12-04)
- DW-53: measure a full play-through's row count per registry table and keep reset under ListRecords' 1000-row page (page through if needed) (ledger; routed by harvest 2026-12-04)
- DW-85: with every scene of the busiest day chosen, an advance at once and every next scene chosen too, each decision still shows `applied` within the 0.5 s target, or the `OcuRush Scene` pool is sized so it does (ledger; routed by 2.6b review 2026-12-04)
- DW-81: a reset stays clean when the product raises a stray issue during `POST /game` (an issue with an empty `impactedObjectId`, seen in 2.6c's plan; `Unclean()` failed until the product closed it a minute later) (ledger; reopened by 2.6c plan 2026-12-05)
- DW-97: the play-through's first advance on each fresh stack answers 200; any 500 is captured with the server's error record and the production log and its cause is fixed (ledger; routed by the 2.6d smoke 2026-12-05)

## Epic 3: The three problems bite

Late suppliers, expiring stock and humidity each raise their scenes on their contest task, consequences land on later days, and the season ends with a score. Governing decisions: AD-2, AD-4, AD-8, AD-14, AD-16. Milestone: the engine is complete by Sunday, December 13.

### Story 3.0: Epic 2 Deferred Cleanup

[ADDED 2026-12-05, Epic 3 start (Story X.0): the engine log the owner moved here (U-37), the boundary-scan gap, the owner's security conditions from the Epic 2 merge-gate review, and the platform-facts reconciliation. Split from the retro's Story 3.0 scope into 3.0, 3.0b and 3.0c (unattended ruling, retro action item 10)]

As the engine's maintainer,
I want every refusal and unexpected error written to one engine log, and the security conditions the owner set pinned by tests,
So that a failure can be diagnosed after the fact and the privilege rules cannot regress.

**Acceptance Criteria:**

- DW-68: `OcuRush.Engine.Log` exists and every AD-5 refusal (scene process, `Choice.Apply`, `OcuRush Choice`, the confirmation, `World.Apply`) and any unexpected route error is logged there (ledger; decision sheet 2026-12-05, owner ruling U-37)
- DW-96: `Test.Boundary` also flags SQL on `Ens`/`SC` tables passed as a string to a test helper (ledger; Epic 2 burn-down overflow 2026-12-05)
- A test shows the service password appears in no file, log, trace, global or REST reply, that the elevated access is gone after the one credential read, and that a player request without the privileged routine cannot read the credential (owner conditions U-8, U-9; existing tests count where they already show it)
- Every player route has a real-HTTP test as the unprivileged web user, a request outside the allowlist is refused with no write, and a test shows the role is dropped after the call (owner condition U-22; existing tests count where they already show it)
- A check shows `ci/content-gate.sh`'s capture prints no secret and refuses any stack that is not throwaway or CI (owner condition U-36)
- `docs/handoff/platform-facts.md` carries the measured product facts of Stories 2.6 to 2.7 that today live only in the spine's "Product defects" row (Epic 2 retro action item 6; the lead trims the spine row after)

### Story 3.0b: Every scene reaches a final state

[ADDED 2026-12-05, Epic 3 start: Epic 2 retro findings R1 and R3 (action item 2), split from Story 3.0]

As a player,
I want a day to move on even when the product never raises a scene's issue or a choice cannot be carried out,
So that one broken scene never stops the game.

**Acceptance Criteria:**

- A `raising` scene for which the product holds no issue after the scene time is marked `failed` instead of the advance throwing, and the day can advance (retro R1; Story 2.4c's "does not block the day")
- A `ready` scene whose issue has left the product's list, or whose `Apply` errors on every attempt, is marked `failed`, and the day can advance (retro R3; AD-16)

### Story 3.0c: Stale completions and the repair, hardened and pinned

[ADDED 2026-12-05, Epic 3 start: Epic 2 retro findings R2, R6, R7, R11, R12, R14, R15, R16 (action item 3), split from Story 3.0]

As the engine's maintainer,
I want late or repeated product work refused and the repair bounded,
So that a slow product never applies a stale choice or blocks every advance.

**Acceptance Criteria:**

- `ChoiceRequest` carries the decision's `ChosenAt`, a stale request is refused before `CompleteWorkflow`, and a letter mismatch in `Choice.Seen` is a refusal (retro R2)
- `Repair` reads the issue before it reports and caps its attempts (retro R6)
- `SceneProcess` skips a settled (`applied` or `failed`) scene and a request whose issue is not the scene's (retro R7)
- A retried advance on a day with no scenes does not play a second day (retro R11, low)
- `Store.Game.Current` fails closed on an SQL error (retro R12, low)
- Tests pin `Choice.Record`'s rollback and lock release, reset's cubes-before-issues order, and the content gate's time limit (retro R14, R15, R16)
- DW-116: a burst of failing public requests cannot grow the engine log without bound: a row cap or a rate limit on the `Turn.Failed` write, pinned by a burst test (owner condition U-41 (b); ledger; routed 2026-12-05)
- DW-117: a late completion with the current decision's letter is refused before it counts as an Apply error (ledger; routed by 3.0b harvest 2026-12-05)

### Story 3.1: The supplier on-time KPI (task 1)

[Split 2026-12-05 at Epic 3 sprint planning (unattended ruling, retro action item 10) into 3.1, 3.1b, 3.1c; every AC kept]

As a seasonal hire,
I want the warehouse to know each supplier's real on-time record,
So that late-truck scenes can quote it.

**Acceptance Criteria:**

**Given** the installer or `ActivateSeason`
**When** it runs
**Then** a Business KPI for on-time delivery by supplier over the product's supply shipment cube exists, created through the documented KPI API, and returns each supplier's share without a zero-denominator error

**Given** a game day with in-transit shipments
**When** the day step runs
**Then** the KPI's value moves as trucks land across the fixture's days (test)

- DW-2: at day 0 each supplier's on-time share read from the KPI equals the reference computed independently from the kit's files (moved from 2.2; unattended ruling U-17)
- The reset fingerprint includes the task-1 KPI per supplier (DW-2; moved from 2.3; unattended ruling U-18)

### Story 3.1b: Trucks from late suppliers slip

[ADDED 2026-12-05: split of Story 3.1]

As a seasonal hire,
I want trucks from unreliable suppliers to arrive late,
So that a supplier's record matters on the dock.

**Acceptance Criteria:**

**Given** a game day with in-transit shipments
**When** the day step runs
**Then** shipments from suppliers whose on-time share is under the season's threshold slip by the season's rule

- DW-8: one rule for late trucks: the season design's slips vs the KPI-threshold slips (ledger; routed by readiness 2026-12-03)

### Story 3.1c: A late truck is a supplier scene

[ADDED 2026-12-05: split of Story 3.1]

As a seasonal hire,
I want late-truck scenes that show the supplier's real on-time record,
So that I learn which suppliers to trust.

**Acceptance Criteria:**

**Given** a game day with in-transit shipments
**When** the day step runs
**Then** the supplier detector proposes the late-truck event with the most at stake, and the supplier scene quotes the KPI's figures through slots
**And** at least three supplier effect verbs exist (for example wait, reorder elsewhere, expedite), each writing ledger rows and changing product rows declared in the registry

- DW-80: a test checks that every issue-raising KPI description in `OcuRush.Install.KpiDefinitions` is 128 characters or fewer (product tracker issue 15) (ledger; routed by lead 2026-12-04)

### Story 3.2: The next-expiring-lot API (task 2)

[Split 2026-12-05 at Epic 3 sprint planning into 3.2 and 3.2b; every AC kept]

As a judge,
I want to call an API that returns the lot of an item that expires next, skipping expired and short-dated lots,
So that I can check the rule the game packs by.

**Acceptance Criteria:**

**Given** an activated season
**When** `GET /ocurush/api/lots/next/<itemId>?asOf=<date>&minDays=21` is called without a seat token
**Then** it answers `200` with the in-stock lot expiring next that is neither expired nor expiring within `minDays` of `asOf`, or `404` with a plain message when none exists; `asOf` defaults to the current game date (day 0's date when no game runs)
**And** at day 0 the answer equals the reference computed from the kit's files for every item (test)

### Story 3.2b: The expiry scene names the next good lot

[ADDED 2026-12-05: split of Story 3.2]

As a seasonal hire,
I want expiry scenes that pack by the same rule the API shows,
So that what I learn on the dock matches what judges can check.

**Acceptance Criteria:**

**Given** packing and the expiry detector
**When** a day is played
**Then** both use the same engine function as the API; the expiry scene names the next good lot through slots
**And** at least three expiry effect verbs exist (for example pack first, mark down, donate or write off), each writing ledger rows

### Story 3.3: Humidity readings from the weather service (task 3)

[Split 2026-12-05 at Epic 3 sprint planning into 3.3 and 3.3b; every AC kept]

As Sam,
I want the warehouse to know the day's real humidity,
So that damp weather can be caught before the candy canes get sticky.

**Acceptance Criteria:**

**Given** `OcuRush Weather` (no polling; added to the installer's item list) and a game day
**When** the day step calls it through the production once per advance with run, day and mode, before phase 1 and outside the world lock [AMENDED 2026-12-09 — see spec-5-0 change log]
**Then** in live mode it writes that day's `HumidityReading` rows (run uids, the game date, the real fetch time and the source) from the National Weather Service hourly forecast fetched ahead of the advance (Story 3.3c: Embedded Python, generic application `User-Agent`, coordinates rounded to 4 places, a hard 3 s bound on the fetch, never on the advance's path); when no kept forecast covers the day it falls back to the day's recorded sample, and the reading's source says which one it used
**And** in recorded mode it uses the sample; gating tests use recorded mode

**And** the installer checks that the warehouse's coordinates resolve at the forecast service and otherwise sets recorded mode
**And** the committed recorded samples (at least one wet and one dry) are National Weather Service forecasts for the warehouse, each listed in `ASSETS.md` with its source, fetch time and US government public-domain status

- DW-3: the weather call runs before phase 1, outside the advance lock, run-stamped; phase 1 detects humidity from readings already written (ledger; routed by readiness 2026-12-03)

### Story 3.3c: The live forecast is fetched ahead of the advance

[ADDED 2026-12-06: inserted after Story 3.3 by the owner's ruling on U-54 (kept with a condition); planned before Story 3.3b]

As Sam,
I want the day to move on as soon as I end it, whatever the weather service is doing,
So that a slow forecast never keeps the warehouse waiting.

**Acceptance Criteria:**

**Given** live weather mode
**When** a season is activated or a new game starts, and at most once per game day after that
**Then** `OcuRush Weather` fetches the warehouse's hourly forecast in the background, outside the advance and the world lock, and keeps the series for the game days it covers
**And** the advance writes the day's `HumidityReading` row from the kept series, falling back to the day's recorded sample when no kept series covers the day; the reading's source says which one it used

**And** a local stub that stalls past the 3 s bound shows the advance stays inside the content gate's limit; tests use the stub only and never reach the real service
**And** recorded mode and the gating tests behave as in Story 3.3
**And** the live-mode advance time is measured once against the real forecast service (one request, the generic `User-Agent`, outside every test and gate) and reported with the usual timings
- DW-132: the installer's Weather: line states only true reasons: a failed read of the product's locations prints "Weather: recorded (the product's warehouse list could not be read)", and a check that stopped with an error prints "Weather: recorded (the forecast check stopped with an error)" (ledger; ruled U-55)

### Story 3.3b: Damp weather is a humidity scene

[ADDED 2026-12-05: split of Story 3.3]

As Sam,
I want to hear about damp weather before the candy canes get sticky,
So that I can protect the soft goods in time.

**Acceptance Criteria:**

**Given** readings whose peak reaches the season's threshold
**When** phase 2 runs
**Then** the humidity KPI raises the issue and the humidity scene shows the reading's real time, source and mode; below the threshold no issue is raised and the day says so plainly
**And** at least two humidity effect verbs exist, each writing ledger rows
- DW-123: CustomCubes' OCRTEST- humidity rows move to a kind no KPI raises, so the humidity KPI cannot raise a stray issue the reset leaves (ledger; routed by 3.1c plan 2026-12-06)
- DW-135: a new game reuses the newest kept forecast fetched less than 60 minutes ago, so the install makes at most about one forecast request an hour however many games start; a test shows two new games inside the window make one request (owner condition on U-57, relayed by the Contest Planner 2026-12-06; ledger)

### Story 3.4: Choices come back on later days

[Split 2026-12-05 at Epic 3 sprint planning into 3.4 and 3.4b; every AC kept]

As a player,
I want my choices to come back on later days,
So that I learn what each choice really cost.

**Acceptance Criteria:**

**Given** an effect verb that schedules a consequence for a later day
**When** that day is advanced
**Then** the consequence is applied in phase 1 and shown in the overnight summary, and it is ledgered with the decision that caused it
- DW-109: where a scheduled consequence is stored, its AD-6 vocabulary term, and the reset registry covering it are decided and recorded (ledger; routed by Epic 3 readiness 2026-12-05)

### Story 3.4b: The day's board and the season's result

[ADDED 2026-12-05: split of Story 3.4]

As a player,
I want the day's board and the season to end with my result,
So that I see how the week went.

**Acceptance Criteria:**

**Given** the ledger
**When** `GET /ocurush/api/state` is read at the end of a day and at the season's end
**Then** the `board` and `result` carry figures read through the gateway from KPIs over the `RushLedger` cube and the task-1 KPI, with the score from the season's rule constants, never computed by the page
**And** the fixture's three days play to `seasonEnd` with a result (play-through)
**And** on the busiest fixture day every scene is ready within the advance limit (4 s, twice AD-17's 2 s target) of the advance and each decision is `applied` within the click limit (1 s, twice the 0.5 s target) of its click; the test asserts the limits and records the measured seconds (timing test) [AMENDED 2026-12-09 — see spec-5-0 change log]
- DW-108: the season's score rule (accounts, constants, how they combine) is decided and recorded in the season's rules (ledger; routed by Epic 3 readiness 2026-12-05)
- DW-107: reset syncs the issue cube the board reads (AD-1 (a), AD-5 step 4) (ledger; Epic 2 retro R10)

### Story 3.5: Epic 3 fix-forward: the content gate passes on two CPUs

[ADDED 2026-12-07, Epic 3 close: fix-forward of the amd64 proof's red (runs 47865473391 attempts 1 and 2 on `864d5c0`); unattended veto item; Epic 3 retro C1]

As the owner,
I want the engine's reset, click and advance to stay inside the content gate's limits on a 2-vCPU amd64 host,
So that the demo host, which has the same core count, plays the season within NFR1.

**Acceptance Criteria:**

**Given** a throwaway stack limited to 2 CPUs
**When** the content gate plays `fixture-3day`
**Then** where the reset, the click-to-applied and the advance-to-ready spend their time is measured and recorded, step by step, before any change
**And** after the change the content gate passes on the amd64 workflow (`ci-check/epic3-amd64`) on two consecutive runs: advanceToReady within 4 s, clickToApplied within 1 s, reset within 2 s (the gate's limits), each maximum recorded against NFR1's targets (2 s, 0.5 s, 1 s)
**And** NFR1's targets and the gate's limits stay as they are (product targets are the owner's)
**And** the unit gate, the shell suites and the local content gate stay green
- DW-121: the reset measured 1.768 s and 2.333 s on the amd64 runner (target 1 s) (ledger; reopened 2026-12-07)
- DW-85 and DW-124: the click and advance figures on two CPUs (ledger; Story 6.2 keeps the Rush Week busiest-day work; a change to AD-15's 1 s analysis poll or its queuing goes to the Planner as a veto item before the AD changes)

## Epic 4: The game in a browser, with the holiday theme

A visitor plays the season in a themed page, takes the single seat or waits, and every player starts from a clean day 1. Governing decisions: AD-9, AD-10, AD-11.

### Story 4.0: Epic 3 Deferred Cleanup

[ADDED 2026-12-07, Epic 4 start (Story X.0): the Epic 3 retrospective's engine findings (action items 23, 24, 25 and the item-32 deferrals that are small enough to do now). Split from the retro's Story 4.0 scope into 4.0 and 4.0b (unattended ruling, decide: two independent goals, the engine's fault bounds and the product guards with the docs). Action item 22 (the amd64 timing) was delivered by fix-forward Story 3.5.]

As the engine's maintainer,
I want a failure that repeats to stop costing every later request, and the retrospective's small engine findings closed,
So that one bad row cannot hold the game or the page hostage.

**Acceptance Criteria:**

- A `Board.Close` failure that repeats is bounded: after a set number of failures for one run and day the state answers with `board` null, one engine-log row is written per run and day, and the cube sync runs outside the turn lock where it can (retro action item 23; R1, R5, R7)
- The loader refuses an overnight line longer than `Composer.OVERNIGHTMAX`, and a later-effect (`Consequence`) row that keeps failing is marked failed so the advance goes on (retro action item 24; R2)
- `KpiDefinitions.Require(task)` replaces the five repeated KPI lookups, and the Engine/Install direction of the KPI list is decided and recorded: a spine amendment or the list moved to Content (retro action item 25; A6, A2)
- DW-158: `Store.WeatherCall.Unsent`/`Claim` and `Store.Decision.Unsent`/`Claim` share one queue implementation (ledger; Epic 3 retro A5, routed by x0 2026-12-07)
- DW-159: engine texts hold no literal figure: `Advance.NOISSUETEXT`/`FAILEDTEXT` no longer repeat `SCENESECONDS`, and one check enforces the no-digit rule for loader and engine texts (ledger; Epic 3 retro A11, routed by x0 2026-12-07)
- DW-160: `Board.Close` re-checks the run between its read and `Keep` (ledger; Epic 3 retro R8, routed by x0 2026-12-07)
- DW-161: the committed `content/fixture-3day/playthrough.json` is regenerated from the current engine, and the gate notices a stale report (ledger; Epic 3 retro R9, routed by x0 2026-12-07)

### Story 4.0b: Product guards, the handoff facts and repo-relative paths

[ADDED 2026-12-07, Epic 4 start (Story X.0, split from 4.0, unattended ruling): the ledger entries Epic 3's close routed to Epic 4's cleanup, with the owner's forward fix for local paths (U-66).]

As the project's maintainer,
I want the product's known traps guarded by tests, its facts recorded, and no local path in a committed file,
So that a season or a commit cannot break the product silently or leak the machine it was built on.

**Acceptance Criteria:**

- DW-139: `SupplierOnTimeGame` runs within the 140 s per-class budget, split if needed (ledger; Epic 3 burn-down 2026-12-07)
- DW-140: a test asserts every issue KPI names an existing cube with a listing, so a bad issue KPI cannot silently stop the product's minute task (ledger; Epic 3 burn-down 2026-12-07)
- DW-141: a test refuses a custom object name that equals a built-in object (ledger; Epic 3 burn-down 2026-12-07)
- DW-142: `docs/handoff/platform-facts.md` records the five public tracker facts (ledger; Epic 3 burn-down 2026-12-07)
- DW-143: `docs/api.md`'s result bullet is reworded: the result's figures are the board's ledger figures without the day's figure, plus the four result lines (ledger; decision sheet 2026-12-07, kept U-65)
- DW-144: committed BMAD artifacts carry repo-relative paths, and a check fails on any `/Users/` path in a committed file; no history rewrite (ledger; owner forward fix U-66)

### Story 4.1: The page plays the season

As a seasonal hire,
I want to play the week in a browser page,
So that I can learn the three rules in ten minutes.

**Acceptance Criteria:**

**Given** the static page at `/ocurush/` (HTML, CSS, ES2022 modules, no framework, no build step)
**When** a player opens it
**Then** it renders every phase of the state (`dayStart` with the overnight summary, `scenes`, `outcome`, the day's board, `seasonEnd`) from `GET /ocurush/api/state` only, holds no game rule, and computes or rewords no figure
**And** after a choice it polls until `status` is `applied` and shows the outcome, and shows `productStatus` as a quiet indicator

**Given** the Playwright suite (pinned `@playwright/test` 1.65.2) on a throwaway stack
**When** it runs
**Then** it plays the fixture from new game to the season's result by keyboard only, and the page's fixtures satisfy `tests/contract/state-shape.json`
**And** a contract test checks live replies against the shape file

- DW-15: a tablet viewport in the browser run (UX-DR7), or the reason it is not tested (ledger; routed by readiness 2026-12-03)
- U-72 (owner condition, 2026-12-08): when the day is settled but `board` is `null` (the server could not make the board), the page never goes blank or silent: it shows one plain line saying the day's board could not be loaded and that the player can still advance (exact words in this story's spec, under the public-text rules), and a test checks that the line is shown

### Story 4.2: One seat, a queue and a reset between players

[AMENDED 2026-12-08, Story 4.2 plan, unattended ruling: split. The page's seat experience (the queue view, the give-up, leave and join controls, the visible-only heartbeat, the keepalive leave at the season's end, and the live two-browser and heartbeat tests) moved to Story 4.2b. 4.2 keeps the server's seat, queue, `423`/`503`, idle rules and handover reset, DW-105, DW-163, the license test, `docs/api.md` and the shape file, and the page plumbing (the token in `sessionStorage`, the header on every call) that keeps the 4.1 page working. No AC is dropped.]

As a visitor to the online demo,
I want to take the seat or see my place in the queue,
So that I play my own game from a clean day 1.

**Acceptance Criteria:**

**Given** `POST /seat`, `DELETE /seat` and the `X-OcuRush-Seat` header (token kept in `sessionStorage`)
**When** a second visitor joins while a game runs
**Then** they get a queue position; their mutating calls answer `423` with it, they cannot read the seated game's state, and the queue is capped (config, default 20; past it `503`)

**Given** a seated player whose tab is visible
**When** they read a scene for several minutes
**Then** the page's heartbeat (at most every 30 s) keeps the seat; a hidden tab sends nothing
**And** the seat ends after 3 minutes without activity while someone waits, otherwise after 30 minutes (config values), or when the player gives it up or finishes and leaves

**Given** a seat that ends
**When** the next player is admitted
**Then** the world was reset first (test: a game with data-changing choices, then a handover, returns the starting fingerprint)
**And** a local install's "New game" does the same reset
**And** with 10 simulated visitors, license use stays at or below 4 units (test on a throwaway stack)
- DW-105: the turn lock's wait covers a new game started during a choice's completion (5-10 s) and the repair's report, or the route answers busy plainly; a quiet-only reset timing is measured (ledger; Epic 2 retro R5)
- DW-163: a new game about 1 s after a cold stack's first advance left 2 issue analyses at 0.75 CPU (the content gate's fingerprint check failed before play): a reset or new game between players leaves no analysis that arrives late from the previous game (ledger; routed by cr 2026-12-08)

### Story 4.2b: The page's seat, queue and heartbeat

[ADDED 2026-12-08, Story 4.2 plan (split from 4.2, unattended ruling): the page's side of the seat; its plan is Part B of `spec-4-2-one-seat-a-queue-and-a-reset-between-players.md`, taken as written unless the lead rules otherwise.]

As a visitor to the online demo,
I want the page to show my seat or my place in the queue and keep my seat while I read,
So that I know when I can play and do not lose my turn by reading a scene.

**Acceptance Criteria:**

**Given** a seated player whose tab is visible
**When** they read a scene for several minutes
**Then** the page's heartbeat (at most every 30 s) keeps the seat; a hidden tab sends nothing

**Given** each seat status the server answers (seated, queued with its position, none)
**When** the page renders
**Then** it shows the ruled words, the position as the server sent it, and only the controls that status allows (give up the seat, leave the queue, join the game); `423` and `503` show the server's message

**Given** two browser contexts over real HTTP as the unprivileged web user
**When** the seated player gives up the seat
**Then** the queued player is admitted to a fresh day-0 game
**And** at the season's end, leaving the page gives the seat up (keepalive `DELETE /seat`)

- DW-167: the page sends no heartbeat while docs/api.md says it reads every 30 s while visible; a seated reader loses the seat after 3 min while someone waits (ledger; routed by harvest 2026-12-08)
- DW-168: api.js leave(keepalive) has no caller or test; test the DELETE, the keepalive flag, the cleared sessionStorage key, and that a failed leave keeps the token (ledger; routed by harvest 2026-12-08)

### Story 4.3: The holiday frame: tokens, palette, snow and motion

As a player,
I want the warehouse in December around every screen,
So that the game feels like the holiday rush.

**Acceptance Criteria:**

**Given** the owner's art direction (`docs/art-direction.md`) and its tokens
**When** the frame is built
**Then** `web/theme/tokens.css` holds every color, type, spacing and motion value, components use tokens only (a test searches `web/` for literal colors outside the tokens file), and type uses system font stacks
**And** the frame shows the warehouse in December with its palette, snow and lights

**Given** a visitor whose system asks for reduced motion
**When** the page runs
**Then** the one motion module stops the snow and every animation (Playwright test with reduced motion emulated)

**And** if the art direction has not arrived when the story starts, it stops with a question for the planner rather than inventing a style

### Story 4.4: The art catalog and the key illustrations

As a player,
I want each scene illustrated, and the game fully playable without the pictures,
So that the story reads well for everyone.

**Acceptance Criteria:**

**Given** `web/art/catalog.json` and one SVG module per art id
**When** the catalog test runs
**Then** the catalog lists exactly the ids in `content/art-ids.json`, each with alt text, source and license
**And** a scene whose art is not drawn yet shows its alt text in a framed placeholder

**Given** the art direction's list of scenes and items to draw
**When** the story closes
**Then** the illustrations for the five key scenes (late truck, short-dated shelf, damp weather, the day's board, the season's end) are drawn in code, original, in the art direction's style
**And** `ASSETS.md` lists every asset not written here with its source and license from `licences_allowed`
- DW-172: art direction: a new scene's picture fades in over 250 ms (motion.css under data-motion, --motion-scene); none under reduced motion (ledger; routed by spec_gate 2026-12-09)

### Story 4.5: Illustrations for every scene kind and item

As a player,
I want every scene of the season and the products in the data drawn,
So that the whole week looks finished.

**Acceptance Criteria:**

**Given** the art ids that `rush-week` and the fixture use, and the products in the data (candy canes, gingerbread cookies, chocolate Santas, gift baskets)
**When** the story closes
**Then** each has an original illustration in the catalog with alt text, or remains a framed placeholder listed in the story as cut by schedule
**And** the Playwright suite checks that no scene renders without either an illustration or its alt text
- DW-174: the art placeholder text is outside frame.spec's contrast check: add a contrast state with an undrawn id and list the placeholder kind in TEXT_KINDS (ledger; routed by cr 2026-12-09)

### Story 4.5b: The packing line's baskets hold the drawn products

[ADDED 2026-12-09, owner decision U-102 (relayed by the Contest Planner; owner: "Go ahead with option 1 and make option 2 a stretch."): option 1, inside Epic 4.]

As a player,
I want the gift baskets on the packing line to hold the products the season is about,
So that the day's board shows candy canes, gingerbread cookies and chocolate Santas, not generic filler.

**Acceptance Criteria:**

**Given** the item drawings of Story 4.5 (candy cane, gingerbread cookie, chocolate Santa)
**When** the `packing-line` picture is drawn
**Then** its baskets hold small versions of those products through the kit's `basket(..., contents)`, replacing the apple, snowy-cookie and pine filler, simplified where needed but each readable as its product at the board's size
**And** the `packing-line` alt text in the catalog names what is now shown (public text, ruled by the lead)
**And** the change is art only: no change to `content/`, `src/`, the `GET /state` shape or any page element
**And** the existing art checks are extended (the picture is drawn; its alt text matches the catalog; the tree pin of Story 4.5 is updated to the new tree for `packing-line` only), and none is weakened

### Story 4.6: Epic 4 burn-down

As the project,
I want Epic 4's open ledger entries closed before the epic merges,
So that no known flake or timing gap rides into the next epic.

**Acceptance Criteria:**

**Given** the Epic 4 burn-down gate's charter (ledger entries owned by `burndown`, one with two occurrences)
**When** the story closes
**Then** each entry below is fixed with a test that pins it, or closed with evidence, at its ledger adjudication
- DW-165: SeasonActivation failed once (6 tests, 0 season rows where the generator wrote 1) in its fresh-stack gate batch 3 on a new stack's first run, twice now (4.0b, 4.1); reruns passed. Find the first-run cause on a fresh stack and fix it, or prove it is a test-order artifact and make the test hermetic (ledger; chartered by burndown 2026-12-09)
- DW-169: the content-gate reset after a played game includes the DW-163 settle wait (reset max 1.159 s once; 0.322 s and 0.937 s since). The unit test `Advance:TestAResetAfterAnAdvanceGivesTheStartingFingerprint` asserts 2 s while `Reset.SettleAnalyses` may wait 3 s: make the bound and the ceiling agree, measured (ledger; chartered by burndown 2026-12-09)
- DW-171: flake: `PlayThroughBoardFault:TestASeasonWithNoResultIsAFault` red once in the unit gate, green on an unchanged rerun. Find the race in the no-result fault path and fix it or make the test hermetic (ledger; chartered by burndown 2026-12-09)
**And** the product targets (advance 2 s, click 0.5 s, reset 1 s) and limits (4 s, 1 s, 2 s) are unchanged

## Epic 5: Content sessions toolkit

The owner edits the season in a live session, reloads it with one command, and gets a play-through report before the change is saved. Governing decisions: AD-4, AD-6, AD-7.

### Story 5.0: Epic 4 deferred cleanup

As the project,
I want the Epic 4 retrospective's fix-now findings closed before content sessions start,
So that the seat and queue behave safely when a reset fails or an answer is lost, and the page tests share one set of helpers.

**Acceptance Criteria:**

**Given** the Epic 4 retrospective (`_bmad-output/implementation-artifacts/epic-4-retro-2026-12-09.md`) and its action items
**When** the story closes
**Then** each item below is fixed with a test that pins it, or closed with evidence
- epic-4-retro-item-33 (retro R2, high): a handover whose reset failed is not re-run by every later gated request; a backoff (for example a stamp in `^OcuRush.Seat`) bounds the retries and the failure rows, and a queued visitor still sees an honest view (retro)
- epic-4-retro-item-34 (retro R3, R4): `POST /seat` leaves no place behind when the request fails after the place is stored; the season-end `pagehide` leave clears the page's stored token, and a reload after it is tested (retro)
- epic-4-retro-item-35 (retro S3): `Engine/Seat.cls`'s doc says truthfully when the seat state is cleared and what clock it reads (retro)
- epic-4-retro-item-40 (retro S4): proposed AD-10 wording that names the 120 s queue-place expiry and what counts as activity, for the lead's ruling (retro)
- epic-4-retro-item-41 (retro A1, A2): one shared "advance until not busy" helper in `tests/e2e/support.js`, shared `open`/`sleep`/`clone`, and the seat tests moved out of `phases.spec.js` into their own spec, with no test lost (retro)
- epic-4-retro-item-44 (carries epic-3-retro-item-28): `epics.md`'s Story 3.3 and 3.4b timing lines reconciled to the as-built values (retro)
**And** the product targets and limits (AD-17) and the seat rules' numbers (AD-10) are unchanged

### Story 5.1: Reload a season into a running instance

As the owner in a content session,
I want one command that reloads my edited scenes or season design into a running instance,
So that I can try a change in seconds, without a reinstall.

**Acceptance Criteria:**

**Given** a running instance with OcuRush installed (any instance named explicitly)
**When** `ci/content-reload.sh <container> <seasonId>` runs `OcuRush.Install.Installer.ReloadSeason(id)`
**Then** the loader checks the season; on errors it prints each with file and JSON path and changes nothing
**And** if only scenes or rules changed, the new copy is loaded and the game reset; if the design changed, `ActivateSeason` regenerates and reloads the dataset (at most 30 s); then the play-through runs and its report is printed

- DW-54: a season reload over a played game resets before taking the new snapshot, so Take and Reset do not refuse each other (ledger; routed by harvest 2026-12-04)
- DW-104: the installer's NewGame and EnsureSnapshot reset under the turn lock (ledger; Epic 2 retro R4)
- DW-120: an in-place upgrade that changes the reset registry must not let a reload keep trucks a game landed as Delivered in the new snapshot (reset with the current registry before retaking it, or refuse the reload; test it) (ledger; routed by 3.1 adjudication 2026-12-05)
- [AMENDED 2026-12-09: the content guide AC and DW-177, DW-178 moved to Story 5.1b (split, Rule 5 tier-2; see spec-5-1 R-b)]

### Story 5.1b: The content guide and the reset's settle wait

As the owner,
I want a plain-words guide to the content files and the reload command, and a reset whose settle wait is logged when it runs out,
So that I can write a season without reading code and a slow analysis is never hidden.

**Acceptance Criteria:**

**Given** `docs/content-guide.md`
**When** the owner reads it
**Then** it explains the season and scene files, the vocabularies (verbs, slots, conditions, art ids), the digit rule and `literal`, and the reload command, in plain words
- DW-177: flake: Production:TestADriftedItemIsReconciled red once in batch 3, green on reruns; find the cause (the next failure's line says whether a running update went unreported) or wait on a product readiness signal, never a sleep (ledger; routed by cr 2026-12-09)
- DW-178: the reset settle path: log an expired settle wait, test the late-analysis window (the second DeleteGameAnalyses), and propose AD-17 wording that names the settle ceiling (ledger; decided at the Epic 4 decision sheet 2026-12-09)
- DW-185: the product data API answers at most 1000 rows a page and ListRecords with a larger page size returns a cut list with no error; page through or guard it, and fix the three OcuRush.Test.World reads that ask for 2000 (ledger; found at the 5.1 plan 2026-12-09)

### Story 5.2: Full coverage and a hard gate

As the owner,
I want the play-through to prove every scene and choice of a five-day season and the gate to refuse unplayed content,
So that content can never break the build.

**Acceptance Criteria:**

**Given** a season whose scenes depend on earlier choices (trigger conditions over the payload and earlier decisions)
**When** the play-through runs
**Then** it searches paths until every reachable (scene, option) pair is covered, reports each unreachable scene with the reason, and finishes a five-day season within 5 minutes on a warm instance

### Story 5.2b: The hard gate

As the owner,
I want the gate to refuse a season whose play-through is missing, failed or stale, and to show the slowest steps,
So that content can never break the build. [Split from Story 5.2 by lead ruling R6, 2026-12-10, unattended run: the second acceptance criterion and DW-188 moved here.]

**Acceptance Criteria:**

**Given** a commit that changes `content/<season>/` without a matching passing `playthrough.json`
**When** `ci/gate.sh` runs
**Then** it fails and names the season
**And** the report lists literal text fields and the slowest steps against the AD-17 targets
- DW-188: The content gate's season hash covers the season folder only: an edit to a weather sample the season names or to `content/art-ids.json` leaves its `playthrough.json` current, so the gate passes content the season was never played with (ledger; routed by lead 2026-12-10; moved from 5.2 with the gate AC by ruling R6)
- DW-192: No repository check asserts the docker-compose.yml port 53274 reservation (DW-191's fix); add one to the gate (ledger; routed by harvest 2026-12-10)

## Epic 6: Rush Week

The generator designs the week on top of the unchanged supplied data, and a complete first draft of the season plays start to finish. Governing decisions: AD-4, AD-6, AD-7, AD-16. The scenes written here are a first draft that the owner's content sessions rewrite.

### Story 6.1: The generator designs the week

As the season's designer,
I want the generator to add a designed Monday-to-Friday week to the supplied data,
So that late trucks, expiring stock and damp weather all bite, and day 0 still equals the kit.

**Acceptance Criteria:**

**Given** `content/rush-week/season.json` with a design (seed; firm demand for two or three key parts above stock on set days; two to four late trucks a day carrying the short parts from flaggable suppliers; purchase orders to act on; lots crossing the 21-day line on at least three days, and no day raising all three problems at once [AMENDED 2026-12-11, Story 6.1, unattended ruling U-135: a day with all three scene kinds waits at least 2 s in the product's one-analysis-per-second queue and passes AD-17's 4 s advance limit on a 2-CPU host; measured in 6.1's code review]; the recorded weather sample per day)
**When** `ActivateSeason("rush-week")` runs
**Then** the generator keeps every kit row as it stands on the snapshot date and generates only what lies after it, with `RW-` ids, in the kit's file names and headers; the product's loader loads it unchanged and the counts check
**And** the day-0 test still passes against the kit's reference figures; any designed change that moves a snapshot-date figure is listed in the design as an exception and fails the test if unlisted

**Given** the same design and seed
**When** the generator runs twice
**Then** the dataset is byte-identical; `ActivateSeason` takes at most 30 s

**And** `docs/season-dataset.md` says in plain words what the season adds to the supplied data and how to reproduce it; the README draws on it in Epic 8
- `Installer.SEASONS` maps the `local` and `demo` profiles to `rush-week`; until this story every profile activates `fixture-3day` (from 2.2; unattended ruling U-17)
- 6.1's design names its two to four late trucks a day in `design.lateTrucks`, choosing trucks of suppliers expected to stay under `rules.slip.threshold`, and the generator's in-transit check accepts the shipments it designs (DW-8; Story 3.1b, U-48)
- The content gate checks that each Rush Week day really produces two to four slips (U-48)
- DW-128 (Planner, 2026-12-06): the design keeps a good lot of every part whose lot crosses the expiry line on a Rush Week day, and the content gate fails if any such part has no good lot that day (DW-128)
- Epic 5 retro R2 (AD-7): the play-through refuses, naming the season, when the active season's stored copy did not come from the folder it hashes, so a reload from another folder followed by the content gate on the same stack cannot write a passing report for files that were not played (retro; routed by Epic 6 retro review 2026-12-10)
- Epic 5 retro R3: `ci/content-gate.sh` gives up the seat when it ends, pass or fail, and stops if `POST /seat` does not answer with a seat (it may be queued), so a later reload on the same stack is not refused (retro; routed by Epic 6 retro review 2026-12-10)

### Story 6.2: A first draft of Rush Week, the whole week and the result

As the owner,
I want a complete first draft of the whole week, playable start to finish,
So that my content sessions rewrite a working season, and the entry is complete even if they run short.
[AMENDED 2026-12-10: Stories 6.2 (Monday to Wednesday) and 6.3 (Thursday, Friday and the result) merged into this story with all their acceptance criteria, owner decision U-78 (pace levers, kept 2026-12-08).]

**Acceptance Criteria:**

**Given** the designed week
**When** the story closes
**Then** `content/rush-week/` holds scenes for days 1 to 5 covering all three problems, each with two or three real choices whose effects use the engine's verbs and whose consequences land on later days, in plain words with every figure from a slot
**And** the season ends with a result screen whose score rules come from the season's rules, and the whole season plays in about ten minutes by a person
**And** the play-through passes with every scene and option covered and its report committed; the busiest day meets the AD-17 timing test; this story's content is a first draft (the story says so; the files carry no draft marker)
**And** cutting days 4 and 5 is shown to be a content edit only (test: a copy of the season with three days loads and plays)
- The season's text is original, plain US English, and names no real company or person (owner condition U-16, 2026-12-05)
- DW-175: scene text prints a lot's raw UUID; name a lot by something a person can read (its expiry date or a short label) or omit it (ledger; routed by lead smoke 2026-12-09)
- DW-176: every scene file names an art id from `web/art/catalog.json` (4.5's strict content check in `art.spec.js`; ruled U-103); 6.3's scenes likewise (ledger; routed by lead 2026-12-09)
- DW-201: the full unit suite runs on this story's final tree, covering 6.1's AC8 after its rework changed `PlayThrough.DayFault` and `Loader.CheckSeason` (ledger; routed by cr 2026-12-11)
- DW-202: plan to 6.1's amended AC (U-135): no Rush Week day raises all three problems, and `PlayThrough.ThreeKindFault` fails a day that does; each problem still shows at least once in the week (ledger; routed by cr 2026-12-11)
- U-136 (owner decision, 2026-12-11), interim note: a plain sentence at the scene limit (in `docs/season-dataset.md`, since `season.json` takes no comment) says Rush Week's `maxScenesPerDay` 6 sizes the AD-15 pools until DW-204 lands, so no reader takes it for game design
- [AMENDED 2026-12-11: the timing bullets (DW-85, both U-50 bullets, DW-124, DW-204 with U-136's amendment and cap return, DW-205, Epic 5 retro R1) moved to Story 6.2b, split decided at 6.2's plan (Rule 5 tier-2, unattended veto U-137)]
- Epic 5 retro R4 and R12: `docs/content-guide.md` says how a new season gets its first `playthrough.json` (make it the active season, by reload or profile, then run the content gate), and that the first matching scene of a kind wins, so a gated scene listed after its kind's catch-all never occurs (retro; routed by Epic 6 retro review 2026-12-10)

### Story 6.2b: Rush Week meets its timing targets

As the owner,
I want Rush Week's busiest day measured and brought inside AD-17's targets on the drafted week, with the pool rule stated honestly,
So that a judge's clicks and advances are quick on the demo and no content value is set only to size a pool.
[AMENDED 2026-12-11: split from Story 6.2 at its plan (Rule 5 tier-2, unattended veto U-137); every bullet below moved unchanged.]

**Acceptance Criteria:**

**Given** Story 6.2's drafted Rush Week on a fresh stack
**When** the content gate plays it
**Then** it passes on the measures below, each measured first, with AD-17's numbers unchanged
- DW-85: the content gate's play-through of Rush Week shows every choice `applied` within the 0.5 s target on its busiest day, or the `OcuRush Scene` pool is sized so it does (ledger; re-owned from 2.7 2026-12-05: the fixture has one scene a day)
- U-50 (Planner, 2026-12-06): why a choice keeps its `OcuRush Choice` job about 5.5 s is measured (waiting or work); if it is waiting, it is shortened, since a wider pool only hides it (DW-85) [AMENDED 2026-12-11, 6.2b spec gate, lead ruling, veto: measured here (the holds are waiting); the "shortened" half needs the AD-1 (f)/AD-2/AD-3 change (V1) and moved to Story 8.2, conditional on the owner's approval of V1; AMENDED 2026-12-11, owner U-138: V1 not approved for the release, the "shortened" half dropped from Story 8.2 and recorded as post-contest backlog DW-211]
- U-50 (Planner, 2026-12-06): the choice path is warmed at `ActivateSeason` and at new game, so a game's first click (the one a judge makes on the demo) meets the 0.5 s target; the content gate keeps sampling the first click
- DW-204: AD-15 sizes the `OcuRush Scene` and `OcuRush Choice` pools from one day (2 x `maxScenesPerDay`) while about five days of choices are in flight; 6.1 set Rush Week's `maxScenesPerDay` to 6 only to get 12 jobs. Settle it with DW-85 and U-50 (why a choice holds its job 5-10 s); any AD-15 amendment goes to the Planner as a veto item with the measured numbers (ledger; routed by harvest 2026-12-11)
- U-136 (owner decision, 2026-12-11): DW-204 is resolved in this story: an AD-15 pool-sizing amendment goes to the Planner as a veto item with measured numbers, and Rush Week's `maxScenesPerDay` returns to 3 (a reason to keep 6 is written into the AD and goes to the Planner too); until then a one-line note at the cap setting says it sizes the AD-15 pools until DW-204 lands, so no reader takes it for game design [AMENDED 2026-12-11, 6.2b spec gate: without V1 the measured reason to keep 6 (6 jobs failed the gate at 1.286 s) is this story's AD-15 proposal]
- DW-205: the one Rush Week gate run that read clickToApplied 2.316 s with no job queue is investigated (a probe on every gate run); on a hosted run it is a defect, never rerun to green (owner decision U-136; ledger; routed by harvest 2026-12-11)
- [AMENDED 2026-12-11: DW-124, DW-209 and Epic 5 retro R1 moved unchanged to Story 6.2c at this story's plan (split, decide)]

### Story 6.2c: The advance and the reset meet their timing targets

As the owner,
I want Rush Week's advance and reset measured and brought inside AD-17's targets,
So that a judge's day advances and new games are quick on the demo.
[AMENDED 2026-12-11: split from Story 6.2b at its plan (Rule 5 tier-2, unattended ruling, decide); every bullet below moved unchanged.]

**Acceptance Criteria:**

**Given** Rush Week on a fresh stack
**When** the content gate plays it, and a live three-kind day is played on a 2-CPU stack
**Then** each measure below is met, each measured first, with AD-17's numbers unchanged
- DW-124 (Planner, 2026-12-06): the advance meets the 2 s target on Rush Week's busiest day, measured first; if the product's 1 s issue-analysis poll prevents it, the fix (for example how the day's issues are analyzed or queued) is measured and brought to the Planner as a veto item before AD-15 or the queuing changes; the 2 s target stays
- DW-209: an image build's install failed once in its warm-up game (scene `OCR-1-D1-expiry-1` not raised within 10 s, `StepWarm`); 1 of 2 builds, cause unknown; same issue-raise path as DW-124 — measured and explained, or fixed (ledger; routed by cr 2026-12-11)
- Epic 5 retro R1 (AD-17 as amended, U-121): the play-through's reset timing leaves out the reset's wait for the product's analyses to settle, as AD-17 says, and a test pins it (retro; routed by Epic 6 retro review 2026-12-10)
- DW-205: a Rush Week click over the 1 s limit whose time is in the `Turn.State` read that shows it applied (6.2b's code review: 1.193 s, read 1.14 s in `Advance.Settle`, `Board.Close`, `State.Read`; the first, 2.316 s, unprobed) is explained with the probe and fixed, or attributed with numbers; it stays open until then, and on a hosted run it is a defect, never rerun to green (owner decision U-138 (3); ledger; routed by lead at 6.2b's adjudication 2026-12-11)

### Story 6.3: Epic 6 burn-down

As the project,
I want Epic 6's open ledger entries closed before the epic merges,
So that no known timing spike or flake rides into the next epic.

**Acceptance Criteria:**

**Given** the Epic 6 burn-down gate's charter (ledger entries owned by `burndown`, one with two occurrences)
**When** the story closes
**Then** each entry below is fixed with a test that pins it, or closed with evidence, at its ledger adjudication
- DW-215: a play-through reset reached 2.523 s, past its 2 s limit, when the product's minute task started beside it: `OcuRush.Product.Cubes.SynchProductCubes` reads the minute task's unfinished sync row as a lost lock and `RetryOnLock` waits 2 s (reproduced in 6.2c's review: 5.679 s whole, `settle` 3.095 s, remainder 2.49 s). Stop the cube sync treating another process's unfinished sync as a lost lock, measured with the minute task started inside a reset before and after; no pause, wait, pool or limit changes (ledger; chartered by burndown 2026-12-11)
- DW-205: a Rush Week click read 2.316 s (6.1) and 1.193 s (6.2b); 6.2c's review measured the same 2 s retry in the board's cube sync when the minute task starts beside a click (2.069 s). The DW-215 fix is measured on the click path with the click probe; on a hosted run a click over 1 s stays a defect, never rerun to green (owner decision U-138 (3); ledger; chartered by burndown 2026-12-11)
- DW-221: flake: `Advance.TestRerunningPhaseTwoChangesNothing` reads the single issue after a fixed `Hang 2`, and the product answers 500 while the issue's analysis runs (platform facts), so a cold fresh stack went red once; make the test wait for the analysis to finish (or read status through the list) instead of a fixed pause (ledger; chartered by burndown 2026-12-11)
- DW-199: `PlayThrough.DayFault`'s good-lot fault (DW-128) is pinned only by the passing Rush Week report and the pure `GoodLotFault`; pin the fault through `DayFault` (ledger; chartered by burndown 2026-12-11)
- DW-200: `Installer.ReloadHeld`'s `dayZero` comparison has no test (deleting the conjunct leaves every test green); pin it with a reload of a season whose `dayZero` alone changed (ledger; chartered by burndown 2026-12-11)
**And** the product targets (advance 2 s, click 0.5 s, reset 1 s) and limits (4 s, 1 s, 2 s) are unchanged

## Epic 7: The dashboard and "What is real here"

A judge opens the IRIS BI warehouse dashboard on a local install and sees the game's figures; every scene shows where its figures came from. Governing decisions: AD-8, AD-13, AD-14.

### Story 7.1: The warehouse dashboard (task 4)

As Sam,
I want the state of the warehouse on one screen,
So that I see on Monday morning what the week holds.

**Acceptance Criteria:**

**Given** the installer with IRIS BI enabled for `/csp/sc`
**When** it runs
**Then** an IRIS BI dashboard over the product's cubes and ours shows at least: % of inventory expiring within 21 days of the game date, late sales orders, revenue by product, supplier on-time, the current humidity and its issue, and the season score
**And** in the `local` profile only, the viewer account `ocurushviewer` exists with read-only access to the dashboard and its cubes and nothing else; its fixed password is in the README; the install's closing lines name the account and point to the README; the `demo` and `test` profiles create no viewer

**Given** a finished season (the link is on the result screen) [AMENDED 2026-12-13, Epic 7 retro S4: the link and the stock cube follow spec 7.1 decisions D4 and D5; the figures compared are unchanged]
**When** the result screen's dashboard link is opened on a local install
**Then** the dashboard shows the same score and supplier on-time figures as the game's board (test)

- DW-190: `Scene.TestAStaleOrResettingRequestWritesNothing` reports each extra scene-process log row's code and source when it fails, so its next red names the extra request; a red with that output is fixed in this story (ledger; second red in 6.3's QA, routed by lead at 6.3's adjudication 2026-12-12)

### Story 7.2: The "What is real here" panel

As a judge,
I want every scene to show the product's issue, the KPI that raised it and where each figure came from,
So that I can see the product is not a prop.

**Acceptance Criteria:**

**Given** a scene's `real` block
**When** the player opens the panel
**Then** it shows the issue uid and status, the raising KPI with its value and thresholds, every figure with its source, the day's raise calls and the scene's own calls (method, path, milliseconds), the weather mode and fetch time for humidity, and the game rules used, labeled as game rules
**And** a value the product computes from the real clock carries "computed by the product as of <real date>"
**And** the panel works by keyboard and in reduced motion (Playwright test)
- DW-156: the panel counts a later effect's product reads on the day they run (they are logged with the original scene's eventUid today, so dayCalls miss them) (ledger; Epic 3 retro R10, routed by x0 2026-12-07)
- U-139 (2) (owner decision, 2026-12-12): the panel, or else the README's known-limits section (Story 8.3), says plainly that a busy day takes a second or two longer because the product starts one issue analysis per second; plain words, no blame
- DW-230: a new game or a seat handover that starts while the product still confirms earlier choices succeeds: the reset waits for or retries the scene processes it clears, within AD-17's reset limit where it can, and never leaves the game on "The last reset did not finish" for that cause (ledger; 7.1 QA, routed by qa 2026-12-12)

## Epic 8: Ship it: IPM, the single-seat demo, the README

OcuRush installs through IPM, the demo profile runs unattended, and the README gets a judge from clone to playing in five minutes. Governing decisions: AD-12, AD-13, AD-15, AD-18. Milestone: Wednesday, December 16.

### Story 8.1: The IPM package

As a judge who uses IPM,
I want to install OcuRush with one IPM command,
So that I can add it to my own instance.

**Acceptance Criteria:**

**Given** `module.xml` at the repository root (IPM 0.10.11, namespace `SC`)
**When** the README's IPM command runs on a fresh throwaway stack with IPM installed
**Then** it calls the same `OcuRush.Install.Installer.Run` outside IPM's install transaction, the cube classes in `BI/Late/` are compiled by the installer, and the game plays (health check and the fixture's play-through)
**And** running the command twice leaves the instance unchanged
- DW-45: the installer checks it runs in namespace SC, stops when UnknownUser holds %All, reads the web port instead of a fixed 52773, and reports OcuRush classes no longer under src/ (ledger; routed by x0 2026-12-03)
- DW-115: the IPM package and the demo install leave out `OcuRush.Test` and the test probe web application (whose echo route returns the caller's credentials), and a check fails if either gets back in (ledger; routed by Story 3.0's re-review 2026-12-05; Planner condition 2026-12-05)
- DW-231: an IPM install on an instance whose web port may be reachable from the network does not create `ocurushviewer` with the password the README publishes: no viewer there, or a password of its own (ledger; 7.1 review, routed by cr 2026-12-12)
- DW-224: a phase-2 miss on the season's last day no longer fails the install's warm-up: the play-through accepts the `season-over` refusal of the re-advance once the scene has left `raising` (test: a last-day miss), and `StepWarm` prints the re-advance count on its `Warm:` line (owner decision U-140; ledger; Epic 6 retro F1, F2)
- DW-237: a fresh install failed once because its warm-up game missed one scene's issue for 10 s (the same message as DW-209, after its re-advance); 8.1 handles it together with DW-224 (ledger; routed by lead 2026-12-12)
- DW-243: `Viewer.ViewerState` reports a failed read, and the checks that an install carries no viewer assert that the read succeeded (ledger; routed by x0 2026-12-13)

### Story 8.2: The demo profile runs unattended

As the owner,
I want the demo to run through the voting week with nobody watching,
So that judges always find a working game.

**Acceptance Criteria:**

**Given** the `demo` profile
**When** the instance or the production restarts
**Then** the engine resets the world and clears the seat and queue
**And** live weather that fails falls back to the recorded sample; the engine log keeps the configured days and journals are purged after one day; `GET /ocurush/api/health` reports the version, weather mode and seat status

**Given** a demo compose override (ports and restart policy only) and a sample proxy configuration that serves TLS and forwards only `/ocurush`
**When** the demo-profile suite runs on a throwaway stack
**Then** restart, fallback, seat and health behave as above, and `/csp/sc` and the portal are not reachable through the proxy configuration
**And** the amd64 check is run at the first demo deployment, no later than December 15 (an action item for the planner if the deployment is theirs)
- DW-46: leave src/OcuRush/Test out of the local and demo images, and check PROFILE against local, demo and test in the Dockerfile before iris session (ledger; routed by x0 2026-12-03)
- DW-40: no image holding `ocurushsvc`'s password goes to a demo host or the InterSystems platform; the demo image gets the service password at container start (or otherwise never carries it), and `EnsureServiceUser` keeps the user and its credential from ending with different passwords (owner decision U-11, 2026-12-04; ledger)
- DW-106: reset pages or filters the product's issue list, and the product's issue count on a long-running instance is measured (ledger; Epic 2 retro R9)
- The engine log's kept-days purge is a release gate (owner condition U-41 (c)): it lands before the demo server's 24-hour unattended run
- The engine log's cap is never silent (owner condition U-46 (1)): `GET /ocurush/api/health` and the demo's outside check report when the log is full (the `log-full` marker of Story 3.0c), so dropped entries never go unnoticed
- The engine log's purge removes the oldest rows first and clears the `log-full` marker, with tests (owner condition U-46 (2)); Story 3.0c counts the cap by id span, so a purge from the middle would overstate the row count
- DW-127 (Planner, 2026-12-06): the public lots/next read's call-log rows are capped in the app (oldest first or a log-full marker, as U-46 rules for the engine log), and the demo proxy rate-limits the route per client address; tests show a flood cannot grow the call log past the cap or slow the seated player's turn (DW-127)
- DW-157: a forecast fetch that is claimed but never finishes expires or is visible, so unattended live play does not fall back to recorded weather quietly (ledger; Epic 3 retro R11, routed by x0 2026-12-07)
- DW-166: `/ocurush` is served with a `default-src 'self'` Content-Security-Policy (with `img-src 'self' data:` or a same-origin icon for the favicon) and a test shows the page still plays; mandatory before the public demo, not optional (owner condition U-83) (ledger; routed by merge_gate-equivalent owner answer 2026-12-09)
- DW-180 (owner decision U-107): while someone is waiting, a seat whose holder has made no game action (`POST /game`, `POST /day/advance`, `POST /scenes/<sceneId>/choice` or a reset; `GET /state`, the heartbeat and other polls do not count — they keep the seat alive as AD-10 activity but do not reset this idle clock) for 5 minutes shows a visible notice and passes to the next in queue 60 seconds later unless the holder acts; no limit while nobody waits; an active player is never cut off; the notice words are ruled in this story; AD-10 carries the same rule [AMENDED 2026-12-09: U-113] (ledger; owner decision 2026-12-09)
- The teaser (Contest Planner, 2026-12-12; veto U-143): if the demo profile serves a landing or queue page, that page may link the teaser (https://www.youtube.com/watch?v=Ejkxns9Mv6c) with the same provenance line; a link only, never autoplay with sound, never on the seated player's clock
- [AMENDED 2026-12-13: DW-206, DW-212, DW-213, DW-222, DW-225, DW-227, DW-228, DW-173 and Epic 4 retro item 38 moved unchanged to Story 8.2b before this story's plan (split, unattended veto)]

### Story 8.2b: The demo's timings are measured and its gates hold

As the owner,
I want the install, click and advance timings measured where the demo runs, the content gate and smokes made to fail when they should, and the page's motion and public-demo edges hardened,
So that what the demo promises is measured, not assumed, before judges arrive.
[AMENDED 2026-12-13: split from Story 8.2 before its plan (Rule 5 tier-2, unattended veto); every bullet below moved unchanged.] [AMENDED 2026-12-13: split again after its plan (unattended veto U-159): DW-173 and epic-4-retro-item-38 moved unchanged to Story 8.2c, planned after Story 8.3.]

**Acceptance Criteria:**

**Given** Story 8.2's demo profile on a fresh stack, the hosted amd64 runner, and the demo host once it is deployed
**When** the gates and smokes run
**Then** each measure below is taken first and written down, with AD-17's numbers unchanged
- DW-206: the amd64 install step (205 s on run 48725567649 against AD-17's 180 s; 5 of the last 12 runs over) is measured before the demo profile ships, then fixed or given a budget from the measured data with its basis written down, and brought to the Planner; a bare limit raise is not a fix (owner decision U-136; ledger; routed by harvest 2026-12-11)
- DW-212: on the hosted amd64 runner Rush Week's clicks miss the 0.5 s target (0.677 s on run 48829607263; the probe spreads it over every step); measured on the demo host before the demo profile ships, with the result written down; the 1 s gate stays (owner decision U-138 (4); ledger; routed by lead at 6.2b's CI 2026-12-11)
- DW-213: a live-weather day that raises all three problems advanced in 4.118 s on the hosted amd64 runner, past the 4 s limit; its advance is measured on the demo host against the 4 s limit before the demo profile ships, with the result written down (ledger; routed by lead at 6.2c's spec gate 2026-12-11, veto U-139)
- DW-222: a Rush Week gate run's first advance took 6.013 s on a fresh 2-CPU local stack (game 1, day 1; `call` 3.896 s, `queue` 1.938 s) and did not recur in 9 later runs; a second occurrence, or any on the hosted runner or the demo host, is investigated with the advance probe and that advance's engine log rows before the demo profile ships (U-138 (3); ledger; routed by lead at 6.3's adjudication 2026-12-12)
- DW-225: `ci/content-gate.sh` refuses a report with a later effect applied in no game (the check `ci/gate.sh content` makes, with one `content-gate.test.sh` case) and gives up the seat on EXIT, INT and TERM (U-140; ledger; Epic 6 retro F3, F11)
- DW-227: one smoke plays the season the default `local` install ships (`OCR_STACK_PROFILE=local`) (U-140; ledger; Epic 6 retro F7)
- DW-228: a stack test runs the product's real cube sync tasks and asserts every event row each call wrote has a finish time, pinning `Cubes.CheckEventRows`' premise (U-140; ledger; Epic 6 retro F8)
- DW-252: `Test.Advance.TestAnAdvanceRaisesTheDaysIssue`'s count of analysis starts failed once in a full unit run (3 reruns passed); count what the assertion means (distinct uids) or show why a repost happened (ledger; routed by lead at 8.2's smoke 2026-12-13)

### Story 8.3: The README

As a judge,
I want a README that gets me from clone to playing in five minutes,
So that I can judge the entry, not its setup.

**Acceptance Criteria:**

**Given** `README.md`
**When** it is read
**Then** it opens with a TL;DR (the same text as the Open Exchange listing), then the one-command install, platform requirements (Docker with the `docker compose` plugin, disk and memory, arm64 or amd64) with any `sudo` step marked, the task-2 `curl` line with `asOf`, how to open the dashboard with the viewer account, "What is real here", what the season adds to the supplied data, and the bonus table
**And** every claim matches the code, the text follows the public-text rules, and `ASSETS.md` is complete

**Given** the clean-clone install test
**When** it runs
**Then** it runs the README's commands verbatim and passes
- The README meets the contest's published bonus criteria (owner decision U-24): after the Docker launch commands it walks the judge through trying a warehouse task; it explains how a reviewer verifies that the IPM install succeeded; it gives the online demo's URL and any demo credentials; if the community idea is claimed, it shows how the game helps Sam manage the warehouse; and it names the seeded season as the entry's own dataset. No README text claims the Business Intelligence Visualization bonus unless the owner's BI decision (inbox U-76) delivers something that qualifies.
- The bonus table follows the contest staff's posted template exactly (lead ruling, veto U-77, 2026-12-08): a three-column table `Bonus Title | Proof | Added` with all 12 rows in this order: Build Your Own Dataset; Business Intelligence Visualization; Embedded Python; Docker Container Usage; IPM Package Deployment; Online Demo; Implement an InterSystems Community Idea; Find a Bug in Supply Chain Orchestrator; Complete the Survey; First Article on Developer Community; Second Article on Developer Community; Video. Proof holds the links or evidence; Added holds a `+` for each claimed bonus; an unclaimed row stays with Proof and Added empty.
- U-51 (Planner, 2026-12-06): where the README or a tooltip explains a supplier's on-time score, it says the score is the product's on-time KPI value as the product rounds it
- DW-226: the content guide and `docs/season-dataset.md` say the one-problem-off rule holds in recorded weather only, give one unambiguous reload-then-play path, name the re-advance fault and the later-effect gate line, say a `dayZero`-only change takes the slow reload, and word check 10 as the per-day check it is (DW-207) (U-140; ledger; Epic 6 retro F5, F15, F18, F20)
- DW-242: the README's dashboard section tells the reader to come back to the game tab within the idle time, or the result screen keeps the seat while it is hidden; this story decides which (ledger; routed by x0 2026-12-13)
- DW-246: the README's IPM section says that a package install serves the game's pages and API without sign-in on the instance's own web port (AD-13), so a judge whose port faces the network knows it (ledger; routed by cr 2026-12-13)
- The teaser (Contest Planner, 2026-12-12; lead ruling, veto U-143): near the top, the README links the owner's published 30-second teaser, https://www.youtube.com/watch?v=Ejkxns9Mv6c, as "Teaser (30 s)", with its provenance line (": made by the author with Google Gemini (Veo), AI-generated."; see `docs/handoff/teaser-asset.md`); ASSETS.md lists it as the author's own asset with the same line. [AMENDED 2026-12-13 lead, owner answer U-156: reader-facing text says "the author", not "the owner"; the same words as the demo's queue view] A link only: no video file in the repository or the IPM package. It is not the contest video and is not claimed for the Video bonus; the README does not suggest Santa is in the game

### Story 8.2c: The page's motion and the public demo's edges are hardened

As the owner,
I want a visible control that pauses the page's motion and the public demo's remaining edges hardened,
So that the page meets WCAG 2.2.2 and the demo holds up when judges and visitors use it at once.
[AMENDED 2026-12-13: split from Story 8.2b after its plan (unattended veto U-159); both bullets below moved unchanged. Its plan starts from Part B of `spec-8-2b-the-demo-s-timings-are-measured-and-its-gates-hold.md`.]
[AMENDED 2026-12-14 lead: block moved from the Epic List to Epic 8's stories, after Story 8.3, where it belongs; no word changed.]

**Acceptance Criteria:**

**Given** Story 8.2's demo profile and Story 8.2b's gates
**When** the page plays and the public-demo edges are exercised
**Then** each item below holds, with AD-17's numbers unchanged
- DW-173: a visible control pauses the snow and the string-light twinkle (WCAG 2.2.2, level A); its words are ruled in this story (ledger; decided at the Epic 4 decision sheet 2026-12-09)
- epic-4-retro-item-38 (retro R5): public-demo hardening: a queued handover tries the turn lock with no wait; a queued tab seated while hidden gets a cue; per-address limits on `POST`/`DELETE /seat`; config values range-checked; no `data:` favicon; a second browser in the Playwright run (Epic 4 retro) [AMENDED 2026-12-14, Epic 8 retro R12: the second browser is the Contest Planner's one-time Firefox and Safari hand check at the first deployment, owner decision U-160; the Playwright run stays Chromium only.]
- DW-206: record in docs/handoff/platform-facts.md the demo host's `pull_seconds=` and `install_seconds=` from the Contest Planner's `ci/host-timings.sh` run and the next hosted amd64 install step (now timed after its own pull step), against AD-17's 180 s; a number past it goes to the Planner (U-136) (ledger; routed by adjudication 2026-12-13)
- DW-212: record the demo host's click maxima from the Planner's run against the 1 s gate (ledger; routed by adjudication 2026-12-13)
- DW-213: record the demo host's three-kind live advances from the Planner's run against the 4 s limit (ledger; routed by adjudication 2026-12-13)
- DW-222: read the Planner's run for an over-limit advance block; if one appears, investigate it with the printed probe and rows (ledger; routed by adjudication 2026-12-13)
- DW-258: Board.Close still reads a click over 1 s when a ledger-cube lock is held past about 0.9 s; read the Planner's host run for click maxima with DW-212, and if a click over 1 s puts its time in Board.Close, measure and fix it (ledger; routed by harvest 2026-12-14)
- DW-205: a Rush Week click read 2.59 s with 2.399 s in Board.Close in 8.2b's smoke, cause unknown (a retry pause or a wait on a product cube lock the minute task holds); first add the board sync's attempts and lost-lock rows to the click probe (DW-259, ledger-only), then read the Planner's host run (ledger; routed by code review 2026-12-14)

## Epic 9: Epic 8 deferred cleanup

The release work Epic 8's retrospective found, done and merged before the release. [AMENDED 2026-12-14, owner decision U-171 (relayed by the Contest Planner): Epic 9 holds Story 9.0 only and merges on its green hosted run; the second season moved to Epic 11, Story 11.1.]

### Story 9.0: Epic 8 Deferred Cleanup

As the owner,
I want the release work Epic 8's retrospective found done before the second season,
So that the release does not wait on the season.
[ADDED 2026-12-14, Epic 9 retro review; owner decisions U-169 and U-170 (relayed by the Contest Planner): R1, R3 and the README's package-install caveats are release work and go in Epic 9's X.0 pass ahead of any second-season story.]

**Acceptance Criteria:**

**Given** Epic 8's merged tree
**When** each item below lands
**Then** it holds with AD-17's numbers unchanged, both play-through reports regenerated if the engine hash changes, and the demo-profile suite, the content gates and the browser suite green
- DW-276: the proxy sample limits each address on the game's own API routes (`/ocurush/api/`), generous enough for a seated page's real poll intervals (measured from the page), and `ci/demo-test.sh` floods `GET /state` from one address and shows the limit while another address and a seated page keep playing (ledger; Epic 8 retro R1; owner decision U-169)
- DW-265: the README's package-install section says to install on a fresh instance of the contest image, that the install changes the instance (a service user, web apps without sign-in, production items, KPIs and cubes), that the kit load needs internet access, that it stops part way if the kit tables hold other rows, that there is no uninstall (remove the instance), and that running it again changes no setting and starts a new game; one dashboard sign-in wording shared with the installer's last line (ledger; routed by the Epic 8 decision sheet 2026-12-14, unattended ruling, veto U-170; Epic 8 retro R3, R11)
- DW-274: an out-of-range config value still falls back to its default, and the server logs one line naming the key, the value given and the default used (log only, no public text), so a deployment typo is visible; an engine change, so both play-through reports are regenerated ; and the ranges' lower bounds for `QueueIdle` and `SeatIdleWaiting` sit above the page's poll intervals (Epic 8 retro R7) (ledger; routed by burndown 2026-12-14, owner decision U-168; to 9.0 by owner decision U-169)
- DW-277: `ci/ipm-test.sh` and `ci/install-test.sh` read the test folder from `Installer.TESTONLY` instead of typing `Test` (ledger; Epic 8 retro R13)
- DW-278: a new game is timed over a full engine log whose rows are older than the kept days, against AD-17's reset limit, and the number is written down; no limit is raised (ledger; Epic 8 retro R4)

## Epic 10: External BI report (Superset)

[ADDED 2026-12-04, owner decision U-24: runs after Epic 8 and before Epic 9; release does not wait for it.]

[AMENDED 2026-12-08, owner decision U-76 (relayed by the Contest Planner; owner: "We would go with Tableau, but only do the BI work if we have time. I've got a busy week this week."): Epic 10 is a stretch re-scoped to Tableau (Tableau Desktop Free Edition on the owner's Mac, connected live by JDBC to a local SCO stack). It goes last, after every other epic and the README story, and starts only if the Contest Planner says there is margin then. No Superset work. The build supplies the SQL views, the workbook file and the README evidence; the Contest Planner arranges the Tableau steps; nothing in it needs the owner this week. No README bonus claim unless it ships. Its stories below are re-planned for Tableau when it starts; until then they are not dispatched.]

An external BI tool, Apache Superset, connected to the game's SC data, with an interactive report that helps Sam decide. Planning input: the Contest Planner's spike, `contest-50/research/superset-spike-2026-12-04.md` (outside this repository).

[ADDED 2026-12-09, owner decision U-102 (relayed by the Contest Planner; owner: "Go ahead with option 1 and make option 2 a stretch."): a second stretch item sits beside this epic, not scheduled and not a story yet: show each scene's or basket's real products on the page (a new `GET /state` field, an item badge beside the scene, and drawings for the products that would then appear). Like the BI work, it starts only on the Contest Planner's margin call after Epic 8.]

### Story 10.1: A Superset report that helps Sam decide

As a judge,
I want to open a prebuilt Superset dashboard over the game's SC data and use its filter to choose what Sam must act on,
So that I see an external BI tool helping Sam make a decision.

**Acceptance Criteria:**

**Given** the Docker install (and the online demo)
**When** it starts
**Then** Apache Superset 6.1 runs alongside IRIS, connected to the SC data through a read-only IRIS SQL user with `SELECT` on only the tables the report reads, and a fresh install opens with the dashboard imported (no manual setup)
**And** the dashboard has a native filter that lets Sam choose something and decide (for example a supplier, its late shipments, and whom to call), with "late" computed from the date fields the game's KPIs already use

**Given** the spike's measured fixes
**When** Superset is built
**Then** `sqlalchemy-iris` is pinned to `0.18.1`, the entry ships its own small IRIS engine spec (the community `superset-iris` package does not load on 6.1), `superset_config.py` maps `iris` to sqlglot's Teradata dialect, and no report query combines a grouped query with both `ORDER BY` and `LIMIT n` (IRIS fails it); a ranked chart is checked to sort before its row limit

**Given** reviewers
**When** they read the README
**Then** it gives Superset's URL and the demo login (a documented read-only role, never an admin secret), and the README's bonus table gains the external-BI row
**And** `SUPERSET_SECRET_KEY` is generated at install and never committed, and the demo host's memory headroom for Superset is checked

## Epic 11: A second season (if time allows)

A second, shorter season from the same generator. Governing decision: AD-4. [ADDED 2026-12-14, owner decision U-171 (relayed by the Contest Planner): moved unchanged from Epic 9 (Story 9.1). If time allows: done and green by December 19, otherwise it waits until after the contest; no partial season ships.]

### Story 11.0: Epic 9 Deferred Cleanup

As a player,
I want an action the game accepted to stay busy until the game really answers,
So that a refused read cannot let me press it twice.
[ADDED 2026-12-14, Epic 11 retro review; owner decision U-174 (relayed by the Contest Planner): Epic 9 retro F2 goes to the next epic's X.0, ahead of the season.]

**Acceptance Criteria:**

**Given** a seated page whose action (for example New game) the server has accepted
**When** the next `GET /state` read is refused (429 or any error)
**Then** the action's control stays busy, and it is released only on an `ok` or `nogame` read
**And** a `phases.spec.js` case shows it: an accepted action, then a 429 read, then the control is still busy; then a good read releases it
- DW-286: Epic 9 retro F2: a refused read re-enables an accepted action (ledger; epic-9-retro item 79; owner decision U-174)

### Story 11.1: A second season

As a returning player,
I want the loader and the dashboard to hold the rules a second season relies on,
So that a new season that can play live cannot stop on a damp day, and the dashboard counts good stock the way the game does.
[AMENDED 2026-12-15, Epic 11 lead ruling (Rule 5 tier-2 split into siblings planned next in this epic, within the policy's split_children; unattended decide): Story 11.1 is split four ways. 11.1 keeps its key and takes the engine-side checks (DW-267, DW-244); 11.1b takes DW-271; 11.1c takes the season and this story's original acceptance criteria word for word; 11.1d takes DW-187. No acceptance criterion is dropped. Planned in spec-11-1-a-second-season.md, Design Notes D1.]

**Acceptance Criteria:**

**Given** a designed week (a season with a slip range) that has a damp-air rule
**When** the loader checks it
**Then** every day has a humidity scene with only day conditions, or the loader reports the first uncovered day with its file and path, and `docs/content-guide.md` says so
**And** the dashboard's expiring figure reads the good-stock rule from `Lots`, a test ties its title to `Lots.MINDAYS`, and both seasons' play-through reports are regenerated and pass
- DW-244: the dashboard's expiring figure and its title read the good-stock rule from `Lots` (the window and `MINDAYS`), or a test ties the dashboard to `Lots.Good` (ledger; routed by x0 2026-12-13)
- DW-267: in live weather any day can be damp, but the loader checks the humidity kind only on days with a humidity scene, so a season whose humidity scenes skip a day stops a live advance on a damp day; add a loader check (or a guide rule) that a season that can play live has a day-only humidity scene on every day (Rush Week is safe) (ledger; routed by code review 2026-12-14)

### Story 11.1b: The advance's call on a slower CPU

As a player on the online demo,
I want the advance's own work to take as little time as it can on a slow CPU,
So that a day is ready close to its target on the demo host.
[ADDED 2026-12-15, split from Story 11.1 (lead ruling; see 11.1's note).]

**Acceptance Criteria:**

**Given** a throwaway stack capped with `OCR_STACK_CPUS` and Rush Week in recorded weather
**When** the advance's call is measured
**Then** `docs/handoff/platform-facts.md` records where the call's time goes, OcuRush's own steps against the product's calls, and anything not measured is labelled (inference)
**And** a cut under `src/OcuRush`, if any, regenerates every season's report, which passes; with no measurable share nothing under `src/OcuRush` changes and the measurement is the deliverable
- DW-271: on a slower CPU the advance's call grows 1.3-3x while the product's queue stays about 2 s; measure where the call's time goes on a CPU-capped stack (`docker --cpus`) and cut OcuRush's own share if it is measurable, with no limit, pool, poll or queue changed (ledger; routed by burndown 2026-12-14)

### Story 11.1c: A second season

As a returning player,
I want a second season with a different week's trouble,
So that I can play again and see other choices hold up.
[ADDED 2026-12-15, split from Story 11.1 (lead ruling; see 11.1's note): this story carries Story 11.1's original acceptance criteria word for word.]

**Acceptance Criteria:**

**Given** a second season folder with its own design and scenes
**When** `ActivateSeason` or `ReloadSeason` selects it
**Then** the generator builds its dataset from the same kit with day 0 equal to the supplied data, and the season plays start to finish with a passing, committed play-through report
**And** the installer's profile or the README names how to choose it
- The season has fewer than five game days and its day 0 is the kit's snapshot (AD-4); its id and code prefix collide with no existing season or kit uid prefix; its trouble differs from Rush Week's; its text is original plain US English, names no real company or person, and holds no ASCII digit outside `"literal": true` fields
- It is a designed week with a slip range and passes Story 11.1's live-weather check; a content test pins it
- The default install season, the demo profile and the online demo stay on `rush-week`; weather is recorded National Weather Service samples only, each new one in `ASSETS.md`; new art, if any, is original and in `ASSETS.md`
- Its play-through meets AD-17's gate unchanged, done and green by December 19, 2026; no partial season ships

### Story 11.1d: The season writer's guide

As a season writer,
I want the content guide to tell me everything the loader, the generator and the gate expect,
So that I can write a season without reading the code.
[ADDED 2026-12-15, split from Story 11.1 (lead ruling; see 11.1's note).]

**Acceptance Criteria:**

**Given** the guide after Story 11.1c
**When** a season writer reads it
**Then** every statement it adds is true of the code, and `tests/ci/content-guide.test.sh` checks the new statements against the code
**And** it says that a season with no slip range is exempt from the three-kind rule, and that a three-scene day waits 2 s or more in the product's queue
- DW-187: `docs/content-guide.md` gives a season writer what R1's sections leave out: each slot's meaning, an example `season.json` with its JSON types, the weather sample's format, which scene an event becomes and what fails a play-through, how to start the gate's stack, and the reload paths in full; every claim true of the code (ledger; routed by Epic 5 decision sheet 2026-12-10, unattended ruling, veto)
