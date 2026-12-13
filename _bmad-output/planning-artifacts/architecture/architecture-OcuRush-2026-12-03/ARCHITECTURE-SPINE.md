---
name: 'OcuRush'
type: architecture-spine
purpose: build-substrate
altitude: feature
paradigm: 'ports and adapters around a data-driven content interpreter'
scope: 'The whole OcuRush entry: install, day engine on Supply Chain Orchestrator, season generator, content schema and tooling, the themed page, the dashboard, the IPM package and the single-seat online demo'
status: final
created: '2026-12-03'
updated: 2026-12-12
binds: [handoff-s2-owner, handoff-s3-tasks, handoff-s4-split, handoff-s5-q1-q7, handoff-s6-look, handoff-s7-build-order, handoff-s10-public-text]
sources:
  - docs/handoff/ocurush-bmad-handoff.md
  - docs/handoff/contest-facts.md
  - docs/handoff/platform-facts.md
  - docs/handoff/spike-findings.md
  - _bmad/custom/unattended.yaml
companions: []
---

# Architecture Spine: OcuRush

## Design Paradigm

**Ports and adapters around a data-driven content interpreter.** The engine owns the game's rules and knows the product only through one gateway. A season (its generator design, scenes, choices, effects, text and game rules) is data that the engine interprets; content never contains code. The page is a pure renderer of server state.

| Layer | Package / folder | Holds |
| --- | --- | --- |
| Content | `OcuRush.Content.*`, `content/` | Schema classes, the loader and its checks, the vocabularies, the art id list; the season folders |
| Season | `OcuRush.Season.*` | The seeded generator: kit CSVs plus a loaded season design in, the season dataset in the kit's CSV format out |
| Engine | `OcuRush.Engine.*` | Clock, day step, detectors, scene selection, composer, effect verbs, score, seat, reset, play-through, config, log |
| Store | `OcuRush.Store.*` | The engine's own persistent state: game, day, scene, decision, issue cache, call log |
| Product gateway | `OcuRush.Product.*` | Every call into Supply Chain Orchestrator (AD-1) |
| Production | `OcuRush.Production.*` | Hosts in the product's production: `OcuRush Entry` (service, the only way in from outside the production), `OcuRush Scene` (analysis process), `OcuRush Workflow` (workflow operation), `OcuRush Choice` (operation that completes the workflow), `OcuRush Weather` (service) |
| Api | `OcuRush.Api.*` | The page's REST dispatch and the public next-expiring-lot route (task 2) |
| BI | `OcuRush.BI.*` | Our cubes over custom objects, the IRIS BI dashboard (task 4) |
| Install | `OcuRush.Install.*` | The one installer, its profiles, the kit manifest |
| Page | `web/` | Static HTML, CSS, JavaScript modules, theme tokens, art |
| Tooling | `ci/`, `tests/`, `.github/workflows/` | Throwaway stacks, gate scripts, play-through runner, contract and browser tests, the one CI workflow |

```mermaid
flowchart LR
  Page[web/ page] -->|HTTP JSON| Api
  Api --> Engine
  Engine -->|OcuRush Entry only| Production
  Production --> Engine
  Engine --> Content
  Engine --> Season
  Season --> Content
  Engine --> Store
  Product -->|call log only| Store
  Engine --> Product[Product gateway]
  Production --> Product
  BI --> Product
  BI -->|reads only| Engine
  BI -->|reads only| Season
  BI -->|reads only| Store
  Install -.->|may call every layer| Engine
  Product -->|documented REST, listed in-process calls| SCO[(Supply Chain Orchestrator, namespace SC)]
```

Arrows are the only allowed dependencies. The gateway's arrow to Store is for writing `OcuRush.Store.CallLog` only [AMENDED 2026-12-03, Story 1.3, U-3 kept by the owner]. BI reads Engine, Season and Store so that the dashboard shows the game's own rules and day instead of a second copy of them; it writes nothing, and none of them depends on BI [AMENDED 2026-12-12, Story 7.1, unattended ruling]. Install may call every layer. Content depends on nothing of ours. Nothing depends on Api or Page. Nothing depends on Install except to read its data lists, which run no install step and call no product: `OcuRush.Install.ListData` (as a superclass), `KpiDefinitions` (`List`, `ForKind`, `Require`), `CustomObjects.List`, `ProductionItems` (`List`, `SCENEITEM`), `KitManifest.Get` and `Kit.Tables`; a unit test fails on any other use outside Install and the tests [AMENDED 2026-12-07, Story 4.0, unattended ruling: retro A2].

## Invariants & Rules

### AD-1: One product gateway, documented REST first

- **Binds:** every layer that touches the product; handoff question 1
- **Prevents:** product calls scattered across classes, in-process calls where a documented call exists, and the in-process KPI call's stray terminal output landing in replies
- **Rule:** Only `OcuRush.Product.*` calls the product, `Ens*` or `Security.*`. This binds OcuRush's ObjectScript classes, tests included; a `ci/` script may read product tables read-only to print diagnostics from a throwaway or CI stack, never the demo host, and a check shows it prints no secret (owner condition, U-36). Product operations (custom objects, KPI definitions, raising KPI issues, starting an analysis, reading issues, reading KPI values, completing a workflow) go through the documented REST API (`/api/SC/...`) over loopback HTTP inside the container, as the service user of AD-13. The only in-process exceptions, each one gateway method whose doc comment names its letter: (a) on-demand cube synchronization and analysis-status stamping (`SC.Core.Tasks.SynchCube`, `SynchIssueCube`, `AnalyzeAllNewIssues`, `CheckIssueAnalysisStatus`), which have no REST call; (b) writing analysis content inside the scene process, which the product allows only there; (c) the dataset load (`SC.Core.Util.DataLoader`), since the Workbench route drops columns; (d) building our own cubes; (e) the day's world writes and the reset's restore of the columns the reset registry lists: SQL on the documented `SC_Data` tables, one typed method per write that declares its table and columns [AMENDED 2026-12-07, Story 3.5, unattended ruling: the reset's restore added]; (f) `SC.Core.Util.IssueUtil.WorkflowActionStatus`, the documented workflow pattern, called by the scene process and by the advance's repair of an earlier `actionError` (AD-3); (g) reset's deletion of the game's issues, analyses, options and workflow tasks (SQL) and of waiting scene processes (`Ens` APIs); (h) production configuration at install (`Ens.Config.*`, `Ens.Director`); (i) security setup at install (`Security.*` in `%SYS`) and the service user's interoperability credential (`Ens.Config.Credentials`), stored at install and read by the gateway to sign in (AD-13's credential condition applies). (j) raising KPI issues in-process through `SC.Core.Util.KpiIssueUtil.updateIssuesForKpi`, in one gateway method, used only if the documented `kpiissues` call is measured unable to raise the issues (for example for a KPI over a custom-object cube) and the cause cannot be fixed within REST, such as by a role for the service user; `OcuRushPlayer` gains no new access for it [AMENDED 2026-12-03, owner decision U-12]. Letters (h) and (i) also cover gateway methods whose only use is to set up or check a test, called only from `OcuRush.Test.*` classes; each such method names its letter as any other, and the letter test checks that no non-test class calls it. Tests get no package exemption: a test class that needs the product, `Ens*` or `Security.*` calls a lettered gateway method. [AMENDED 2026-12-03, Story 1.3, owner decision U-2 and U-7: letter (i) widened to the credential read; test-support methods under (h) and (i)] A unit test lists the gateway methods that call `SC.*`, `Ens*` or `Security.*` in-process and fails on any without a letter; another checks every (e) declaration against the reset registry (AD-5).

### AD-2: Every scene is a product issue, raised by a product KPI

- **Binds:** Engine (detectors, day step), Production; handoff sections 1 and 3
- **Prevents:** a game that shows its own events while the product is a prop
- **Rule:** An event exists only as a record the product can see: a `RushEvent` row (late supplier, expiring stock) or the day's `HumidityReading` rows (humidity). An issue-raising KPI per event kind raises the issue; the engine never creates an issue. The closed list of event kinds is `supplier`, `expiry`, `humidity`, one per contest problem; a new kind is an engine story. An advance has two phases. Phase 1, under the engine lock and in one transaction: the world writes, the event rows, the day's `Store.Scene` rows (AD-16), day status `raising`; commit. Phase 2, after the commit and outside the lock: cube sync, raise, analyze, through the gateway; day status `open`. Phase 2 is idempotent; the next mutating call reruns it while the day is still `raising`. The scene process (`OcuRush Scene`) looks its scene up by the issue's record uid, writes it into the issue's analysis and options, and waits on a task to `OcuRush Workflow`; it never chooses content and never takes the engine lock except to apply effects. After the decision it never opens the issue object before calling `WorkflowActionStatus`.

### AD-3: A choice is accepted at once and confirmed behind it

- **Binds:** Api, Engine, Production, Page; handoff question 2
- **Prevents:** a five-second wait on every click, double decisions, a confirmation nobody observes, and a page stuck reading an issue the product holds
- **Rule:** `POST /ocurush/api/scenes/<sceneId>/choice` checks the seat (AD-10) and the option, records a `Decision`, sends a request through `OcuRush Entry` to `OcuRush Choice`, and answers `202`. The same option posted again answers `202` with the existing decision; a different option answers `409`. A `Decision` has two status fields. `status` (the game's): `pending` → `applied`, or `pending` → `failed`; only the scene process sets `applied` (after the engine has applied the effects) or `failed`; a decision still `pending` 15 s after the click becomes `failed` and the page offers to choose again. `productStatus` (the product's): `awaiting` → `confirmed`, or `awaiting` → `actionError` → `repaired`; only `OcuRush Choice` and the engine's repair step set it. After `completeissueworkflow` returns, `OcuRush Choice` reads the issue through the gateway every 0.5 s until it is `closed` (`confirmed`) or in `workflow action error` (`actionError`), for at most 20 s, and records a timeout as `actionError`. No other code reads that issue from the product until `productStatus` is final; meanwhile reads use the issue cache. The one exception is the scene process's own list lookup of its issue when `OcuRush Choice` has the product analyze it again for a re-choice: a list read, which never waits on the product. The next advance needs every live scene of the day `applied`; before phase 1 it repairs every `actionError` of earlier days (re-report the action status from another job) and never waits on `awaiting`. The repair reads the issue first, which is allowed because `actionError` is final; an issue already `closed` is only marked `repaired`; each decision gets at most two repair attempts, each failed one written to the engine log as `repair-error`, after which it stays `actionError` (U-46). The page shows `productStatus` as a quiet indicator.

### AD-4: A season is content; its world is generated; the number of days is content

- **Binds:** Content, Season, Engine, Install; handoff question 3, build items 6 and 9
- **Prevents:** season facts, day counts, dates or thresholds hard-coded in classes; a season whose data cannot be reproduced; two readers of a season's design
- **Rule:** A season is a folder of content (AD-6): `season.json` holds the days (date, label), the generator's design (seed; the designed shortages, late trucks, lots crossing the 21-day line, the recorded weather sample per day) and the game rules (fees, rates, score constants, `maxScenesPerDay`, and every threshold a KPI uses, such as the humidity peak); `scenes/` holds the scenes. The number of days is the length of the day list; no class holds a day count, a date or a season fact, so cutting a day is a content edit. `rush-week` is five game days, Monday, December 14 to Friday, December 18, 2026 [ADOPTED: owner]. Day 0 is the starting state: Friday, December 11, 2026 (the kit's snapshot), no scenes, the opening screen; the first advance plays day 1. "A clean day 1" (owner) means a game at day 0 that has not advanced. The world data comes only from `OcuRush.Season.Generator` (Embedded Python, standard library only), which takes the design as JSON from the loader's accepted copy (never from a file) and the kit's CSV files, and writes a complete dataset with the kit's file names and headers that the product's loader loads unchanged. **Day 0 equals the supplied data** [ADOPTED: planner]: the generator keeps every kit row as it stands on the snapshot date and designs only what lies after it (what arrives, slips, is ordered or is forecast during the week; the weather). At day 0 every figure the four tasks report equals what the supplied data gives (122,783 units in 120 lots; 8 expired lots with 5,091 units; 54 lots with 64,569 units, 52.6%, expiring within 21 days; each supplier's on-time share; the next-expiring lot per item). A designed change that moves a snapshot-date figure is a listed exception in the season's design and in the README. A test compares the day-0 task figures, read through the product, with reference figures computed independently from the kit's files. The dataset is an extension of the supplied one and is the entry's own dataset; the README says in plain words what the season adds. The generator reads no clock and no unseeded randomness; the same kit commit, design and seed give byte-identical files (tested), and a changed design field changes them (tested). Generated ids carry the season's code as a prefix (`RW-` for `rush-week`). The generated files are written only inside the container and never committed. `OcuRush.Install.Installer.ActivateSeason(id)` is the one way to make a season active: load and check its content, generate, load the dataset with the product's loader and check counts, create or update the KPI definitions from its rules, sync cubes, snapshot (AD-5). Two seasons ship: `fixture-3day` (the test fixture) and `rush-week`.

### AD-5: Replay by run-scoped ids and a real reset

- **Binds:** Engine (reset, new game, day step, seat), Production, Product gateway; handoff question 4
- **Prevents:** the product's one-issue-per-KPI-and-record rule silently suppressing an event in a later game, late asynchronous work writing into the next game, and anything of one player leaking into the next
- **Rule:** The run number is `^OcuRush.Run`, outside `OcuRush.Store.*` and the snapshot; every new game increments it, and nothing else changes it, except the installer's warm-up game (AD-15), which is not a player's game: the installer sets the run number back to its value before the warm-up, so the first player's game after an install is the run the install's new game started [AMENDED 2026-12-07, Story 3.5, unattended ruling: owner condition U-70]. Every row the game inserts has a `uid` starting `OCR-<run>-` (`OCR-<run>-D<day>-<kind>-<seq>` for events and readings). Every asynchronous unit of work carries its run: scene process contexts, requests to `OcuRush Choice` and `OcuRush Weather`, effect applications, call-log entries. Under the engine lock, work whose run is not the current run is refused, logged and changes nothing. The reset target is the active season's starting snapshot, taken by `ActivateSeason`. `OcuRush.Engine.ResetRegistry` lists every table the engine inserts into or changes, with its columns. Reset: (1) marks the game `resetting` (mutating calls answer `409 reset-in-progress`); (2) purges the queues of `OcuRush Choice`, `OcuRush Scene` and `OcuRush Weather` and aborts waiting scene processes; (3) deletes the game's issues, analyses, options and workflow tasks and every `OCR-` row in the registry's tables, restores the registry's columns from the snapshot, and clears the store, ledger and score; (4) syncs every cube the game, the board or the dashboard reads. New game = reset, run + 1, day 0. Nothing is kept across games: no leaderboard, no history. The starting fingerprint is row counts and unit and dollar totals per registry table, the task-1 KPI value per supplier, the ledger cube's fact count, and zero issues, analyses, tasks, waiting processes and ledger rows. Tests: a full game with data-changing choices then a new game returns the fingerprint exactly; two games in a row raise the same issues; a reset 100 ms after a choice, checked 15 s later, returns the fingerprint.

### AD-6: One content schema, one loader, closed vocabularies

- **Binds:** Content, Season, Engine, content sessions; handoff section 4
- **Prevents:** content that breaks the engine, two readers of content files, and content that smuggles behavior or figures
- **Rule:** The schema is the `OcuRush.Content.*` classes; every one of them extends `%JSON.Adaptor` and keeps its default of refusing unknown fields. `OcuRush.Content.Loader` is the only code that reads content files; everything else uses its accepted copy. It walks the files itself so that it collects every error with its file and JSON path (the adaptor stops at the first error and gives no path). It checks at least: ids unique; references resolve; each scene has two or three options; every event kind, trigger condition, effect verb, text slot and art id is in its closed vocabulary; no day can produce more than `maxScenesPerDay` scenes; narrative text holds no ASCII digit (numbers, dates and counts come from slots, AD-8) unless the field is marked `"literal": true`, which the play-through report lists. The vocabularies are engine-owned (`OcuRush.Content.Vocabulary`); art ids are listed in `content/art-ids.json`. Each effect verb is one class `OcuRush.Engine.Effect.<Verb>`, and a unit test fails if the vocabulary and the classes differ. A new verb, slot, condition or event kind is an engine story, never a content change. `OcuRush.Install.Installer.ReloadSeason(id)` (wrapped by `ci/content-reload.sh <container> <id>`) reloads a changed season into a running instance without a reinstall: loader, then `ActivateSeason` if the design changed, then reset, then the play-through.

### AD-7: The play-through is the content gate

- **Binds:** Engine, Tooling, content sessions; handoff section 4
- **Prevents:** a content change that has never been played reaching the repository
- **Rule:** `OcuRush.Engine.PlayThrough` refuses unless the season it plays is the active season and its dataset matches the snapshot. It plays through the real product pipeline at machine speed, in recorded weather mode, choosing paths so that every scene that can occur and every option of it is taken at least once (reachability uses the same trigger evaluation as the day step, AD-16). It reports unreachable scenes, unfilled slots, effect errors, scenes that never reached `workflow`, decisions that never reached `applied`, literal text fields, the timings of AD-17, and a reset that misses the fingerprint. It writes `content/<season>/playthrough.json` with the season folder's SHA-256 (the report excluded), the SHA-256 of the content files outside the folder that the season is played with (`content/art-ids.json` and each weather sample its design names, hashed the same way) in `inputsHash`, the SHA-256 of the engine's source (`src/OcuRush` without its `Test` folder, hashed the same way) in `engineHash`, and the result; that file is committed with the content. `ci/gate.sh` fails, naming the season, if a season's current hash, its inputs' hash or the source's hash differs from its committed passing report [AMENDED 2026-12-07, Story 4.0, unattended ruling: DW-161] [AMENDED 2026-12-10, Story 5.2b, unattended ruling: DW-188].

### AD-8: "What is real here" comes only from the gateway

- **Binds:** Engine (composer), Api, Page; handoff question 7
- **Prevents:** text that claims figures the product never computed, and an honesty view that drifts from what the game shows
- **Rule:** Every figure in a scene fills a slot, and every slot resolves through the gateway to a value with its source (KPI name, table and record, or documented REST path). The gateway logs every call with run, day and, when known, the event uid. The scene view carries a `real` block: the issue (uid, status, raising KPI), the KPI value and thresholds, every figure with its source, the day's raise calls and the scene's own calls (method, path, milliseconds), the weather mode and fetch time for humidity, and the game rules used (from content, labeled as game rules). A value the product computes from the real clock is shown with "computed by the product as of <real date>" (AD-19). The page shows the block as it is and never computes or rewords a figure.

### AD-9: The page is a renderer of server state, on a written contract

- **Binds:** Page, Api
- **Prevents:** game rules in JavaScript, two sources of truth for the day, and a page and an Api built weeks apart on different shapes
- **Rule:** The page calls only `/ocurush/api` and holds no game rule. Routes: `POST /seat` (join, returns token and position), `DELETE /seat` (give up), `GET /state`, `POST /game` (new game), `POST /day/advance`, `POST /scenes/<sceneId>/choice`, `GET /lots/next/<itemId>` (public, not seat-gated), `GET /health`. The seat token travels in the `X-OcuRush-Seat` header; the page keeps it in `sessionStorage`. `GET /state` returns `{seat, game: {season, day, date, phase}, scenes: [{id, kind, art, mood, text, options, decision: {status, productStatus, outcome}, real}], board, result}` with phases `queue`, `dayStart`, `scenes`, `outcome`, `seasonEnd`, `resetting`. `docs/api.md` defines the routes and shape for people; `tests/contract/state-shape.json` defines the required keys and enum values for machines; a contract test checks live replies on a throwaway stack against it, and the page's fixtures must satisfy it. Adding a key is allowed; renaming or removing one changes the Api, the page and the shape file in one story. After a choice the page polls until `status` is `applied`, then shows the outcome.

### AD-10: One seat, a short queue, a reset between players

- **Binds:** Api, Engine, Page, online demo; handoff question 5
- **Prevents:** two visitors moving one world, a player seeing another player's game, a demo stuck on an abandoned game, and queued visitors eating the license
- **Rule:** One instance runs one game for one player [ADOPTED: owner: single seat, no multiplayer]. A visitor joins with `POST /seat`; the server keeps the lease and a first-in, first-out queue, capped by config (default 20; past it `503` with a plain message). Mutating calls without the seat's token answer `423` with the queue position. Activity is a request to `POST /seat`, `DELETE /seat`, `GET /state`, `POST /game`, `POST /day/advance` or `POST /scenes/<sceneId>/choice` that carries the token, also when it is refused or answered busy; `GET /lots/next/<itemId>`, `GET /health` and a choice refused `400 bad-request` before the seat is checked are not activity [AMENDED 2026-12-09: owner, U-113]; while its tab is visible the page sends a light heartbeat (at most every 30 s), so reading a scene counts as activity; a hidden tab sends nothing. The seat ends when its player gives it up, finishes and leaves, or is idle past the timeout: 3 minutes without activity while someone is waiting in the queue, otherwise a longer cap of 30 minutes (both config values) [ADOPTED: planner]; a place in the queue ends after 2 minutes (120 s, a config value) without activity, or when its visitor leaves with `DELETE /seat` [AMENDED 2026-12-09: owner, U-113]; while someone is waiting, a seat whose holder makes no game action (`POST /game`, `POST /day/advance`, `POST /scenes/<sceneId>/choice` or a reset; `GET /state`, the heartbeat and other polls do not count, though they keep the seat as activity) for 5 minutes is shown a notice and passes to the queue head 60 s later unless the holder acts; no such limit applies while nobody waits [AMENDED 2026-12-09: owner, U-107/U-113; lands with Story 8.2, DW-180]; the engine then resets the world (AD-5) before admitting the next player, so every player starts from a clean day 1 [ADOPTED: owner]. A local install does the same on "New game". Only the seated player reads the game's state; others see the queue. `/ocurush/api` uses no CSP session; queued visitors poll at most every 5 s, the seated page at most every 250 ms. Tests: a game with data-changing choices, then a seat handover, returns the starting fingerprint; 10 simulated visitors keep license use at or below 4 units.

### AD-11: Theme through tokens; art through a catalog

- **Binds:** Page, Content (art ids); handoff section 6, owner_fixed
- **Prevents:** palette and type scattered through the page, art with no text equivalent or no license record, and a style change that touches every file
- **Rule:** `web/theme/tokens.css` (CSS custom properties) is the only place for colors, type, spacing and motion durations; components use tokens only. The art direction lands as `docs/art-direction.md` plus that file. Type uses system font stacks; no font file ships unless the owner rules on its license. Illustrations are original SVG drawn in code, one module per art id, registered in `web/art/catalog.json` with alt text, source and license; a test checks that the catalog lists exactly the ids in `content/art-ids.json`. A scene whose art is not drawn yet shows its alt text in a framed placeholder, and the game stays fully playable as text. All motion goes through one module that honors `prefers-reduced-motion`. Every asset not written in this repository is listed in `ASSETS.md` with its source and license. Recorded National Weather Service forecast samples may be committed as US government public-domain data, each listed with its source, fetch time and that status; this ruling adds no license for anything else [ADOPTED: owner]. Nothing is taken from an existing game: no character, art, music, level, name or look [owner].

### AD-12: Tests and installs run on throwaway stacks; one CI workflow proves amd64

- **Binds:** Tooling, every story's verification; handoff question 6, Rule 21
- **Prevents:** gates passing on state left on a dev slot, tests damaging the slot, and an install that only works on arm64 macOS
- **Rule:** The gating suites run on throwaway compose projects named `ocr-<story-key>-<purpose>`, ports bound to 127.0.0.1, at most two at once, started and removed by committed `ci/` scripts (removed on failure too): the clean-clone install test (the README's commands, verbatim), the unit classes (`OcuRush.Test.*`), the content gate (AD-7), the contract test and the browser tests (`tests/e2e`, Playwright). `ci/gate.sh` runs them all and is the local gate for stories and merges. One GitHub Actions workflow on `ubuntu-24.04` (amd64) runs the README's one-command install from a clean clone, then the scripted play-through; it triggers only on pushes to `ci-check/**` and `main`, with `permissions: contents: read` and no secrets; it proves amd64 Linux and does not gate stories. It runs on the repository's included Actions minutes only, never paid minutes [ADOPTED: owner]; its first run comes right after the install epic, and if getting it green takes more than 10 runs the planner is asked. The slot is for loading, compiling and trying; one unit class may run there while iterating, never as gate evidence. The content-session instance belongs to the planner; no build stage touches it.

### AD-13: Security posture

- **Binds:** Install, Api, Product gateway, online demo
- **Prevents:** an unauthenticated web application with `%All`, secrets in files or output, and changes to shipped accounts
- **Rule:** `/ocurush` (static page) and `/ocurush/api` are unauthenticated and run with one application role, `OcuRushPlayer`, holding only the resources the engine needs; never `%All`. The gateway's loopback calls sign in as `ocurushsvc`, created by the installer with a random password, no forced password change and only the product API roles it needs; the password is stored as an interoperability credential and never printed, logged or written to a file; a test shows it appears in no file, log, trace, global or REST reply, that the elevated access is gone after the one read, and that a player request without the privileged routine cannot read the credential (owner conditions, U-8, U-9). `OcuRushPlayer` never holds `%Ens_Credentials` or any other credential-store access. If the gateway must read the credential while serving a player request, it gains that access for that one read only (a privileged routine application with `$SYSTEM.Security.AddRoles`, or a production business operation using its Credentials setting); the build measures which works, and if neither does, it returns to the owner before widening `OcuRushPlayer` [AMENDED 2026-12-03, Story 1.3, owner decision U-2]. In the `local` profile only, the installer creates one viewer account, `ocurushviewer`, with read-only access to the dashboard and its cubes and nothing else; its password is a fixed value written in the README (not a secret: the account is read-only and reachable only on 127.0.0.1), and the install's closing lines name the account and point to the README. The `demo` and `test` profiles create no viewer, and neither does an install through the IPM package, whatever its profile, because a judge's own instance may serve its web port beyond 127.0.0.1 [AMENDED 2026-12-13, Story 8.1, unattended ruling: DW-231]. `docker-compose.yml` binds the instance's ports to 127.0.0.1 by default, since the game's routes are unauthenticated [ADOPTED: planner]. The installer changes no shipped account; whether the unauthenticated application works on a fresh image without changing one is checked on a throwaway stack in the install epic, and if it does not, the owner decides. The online demo exposes only `/ocurush`: no login, no portal page, no `/csp/sc`; its configuration keeps room for an allow-listed, read-only dashboard path on its proxy, off by default [ADOPTED: planner; owner may reverse].

### AD-14: The four contest tasks are product features the game uses

- **Binds:** Engine, Production, Api, BI; handoff section 3
- **Prevents:** a task built beside the game instead of inside it, and two writers of the weather readings
- **Rule:** Task 1: a Business KPI for on-time delivery by supplier over the product's supply shipment cube, created through the KPI API; supplier scenes quote it and the day step uses it to decide which trucks slip. Task 2: `GET /ocurush/api/lots/next/<itemId>` (query `asOf`, default the current game date or day 0's date; `minDays`, default 21), backed by one engine function that packing and the expiry scenes also use; the README's `curl` line passes `asOf`. Task 3: `OcuRush Weather` has no polling. In live mode it fetches the National Weather Service hourly forecast with Embedded Python (generic application `User-Agent`, coordinates rounded to 4 places, a hard 3 s bound) in the background when a season is activated, at a new game and at most once per game day, never on the advance's path, and keeps the series; in recorded mode it uses the day's recorded sample. The day step calls it through the production once per advance with run, day and mode, before phase 1 and outside the world lock, and it writes that day's `HumidityReading` rows (run uids, game date, real fetch time and source) from the kept series, or from the day's recorded sample when no kept series covers the day, before phase 2 (Story 3.3c, U-54); the KPI raises the issue at the season's threshold. The installer checks that the warehouse's coordinates resolve at the forecast service and otherwise sets recorded mode. Task 4: an IRIS BI dashboard over the product's cubes and ours, installed on every instance and opened from the game; on a local install the judge signs in as the viewer account (AD-13). It shows at least % of inventory expiring within 21 days of the game date, late sales orders, revenue by product, supplier on-time, the current humidity and its issue, and the season score. The page's end-of-day board and season result read the same KPIs through the gateway, so the demo shows the task without exposing IRIS BI; a test checks that board and dashboard give the same score.

### AD-15: One installer

- **Binds:** Install, Docker, IPM, Tooling; handoff section 3, build item 1
- **Prevents:** install paths that drift, a judge's install that differs from what the tests ran, a cube compile before its custom object exists, and a half-rolled-back IPM install
- **Rule:** `OcuRush.Install.Installer.Run(root, profile)` is idempotent; `root` is the folder holding `content/` and `web/`, stored in config, and no class builds a path any other way. Steps, in order: service user and roles; enable IRIS BI for `/csp/sc`; fetch the kit's 17 files at commit `90f15b90705043aab2cd79092db925acc3604a62`, checked against a committed SHA-256 manifest; fix the BOM file; load the kit with the product's loader and check row counts (the contest's requirement); custom objects; load and compile the cube classes over them (kept in `src/OcuRush/BI/Late/`, outside the package's normal compile); production items and settings; web applications; the dashboard; `ActivateSeason` for the profile's season (AD-4); a warm-up game: one game of the active season played through the engine in recorded weather mode, then a new game at the starting fingerprint, so a fresh container's first game runs on compiled statements [AMENDED 2026-12-07, Story 3.5, unattended ruling]; reset to day 0. Production items (`OcuRush Entry`, `OcuRush Scene` and `OcuRush Choice` with pool `2 × maxScenesPerDay`, at least 3 (a choice holds its `OcuRush Scene` job 5 to 10 s and its `OcuRush Choice` job about 5.5 s, and both holds are waiting, not work: the product's completion waits about 5.0 s before it answers, and the scene process's action-status report waits for that answer; a machine plays a day in about 2 s, so the choices of several days are in flight together and a five-day season at machine pace needs 12 jobs per item, measured in Story 6.2b: with 6 jobs a Rush Week gate run failed with a click of 1.286 s, and with 12 at most 6 scene jobs and 8 choice jobs were busy at once; U-50, U-136, U-138). Rush Week's `maxScenesPerDay` is 6 for that reason alone: it is set for pool size and changes nothing a player sees, because no day raises more than three scenes, one per kind [AMENDED 2026-12-11, Story 6.2b, owner-directed U-138]; `OcuRush Workflow` with its role; `OcuRush Weather`) are added through the `Ens.Config` API, never by editing the product's production class; the `Queue Issue Analysis` poll interval is set to 1 s the same way; an install test restarts the production and checks that every item and the poll interval remain. Docker setup, IPM and the test stacks call this one entry point; shell scripts only start containers and call it. The IPM path runs it outside IPM's install transaction, and the clean-clone test runs the README's exact IPM command. The kit's CSV files and the generated dataset are never committed (`.gitignore` excludes `*.csv` outside test fixtures).

### AD-16: A day's scenes

- **Binds:** Engine (day step, detectors, play-through), Content (scene triggers), Production
- **Prevents:** two places choosing which scene an event becomes, an undefined `sceneId`, and a day blocked forever by an issue the product never raised
- **Rule:** Detectors propose the day's events; the day step chooses each event's scene by the scenes' `on` trigger (one event kind plus conditions from the closed condition vocabulary), taking the first match in the season's declared order, and writes a `Store.Scene` row with `sceneId` = the event's uid, the content scene id and the run. At most `maxScenesPerDay` events a day; like events are grouped into one with a payload list. An event with no matching scene is a loader error where it can be found statically, and a play-through error otherwise. A scene whose issue has not reached `workflow` 10 s after phase 2 is marked `failed` with a plain message and does not block the day. The day gate counts the day's scenes that are not `failed`. One engine method evaluates triggers for both the day step and the play-through.

### AD-17: Timing targets [ADOPTED: planner]

- **Binds:** Engine, Production, Install, the play-through report
- **Prevents:** a later story quietly bringing back the product's 30-to-60-second day or a five-second click
- **Rule:** On a warm instance: advance to every scene ready at most 2 s; click to outcome shown at most 0.5 s; reset at most 1 s; `ActivateSeason` at most 30 s; clean install to playable at most 3 minutes after the image is pulled. The play-through report records each; the gate fails past twice the target. A timing test asserts that on the busiest fixture day every scene is ready within the advance limit (4 s, twice the 2 s target) and each decision is `applied` within the click limit (1 s, twice the 0.5 s target) of its click, and records the measured seconds against NFR1's targets [AMENDED 2026-12-09: owner, U-113]. A reset also waits at most 3 s (`OcuRush.Engine.Reset` ANALYSISWAIT) for the product's queued or running issue analyses to settle. That wait is not counted against the reset target, and a wait that runs out is written to the engine log [AMENDED 2026-12-10: owner, U-121].

### AD-18: The demo runs the release unattended

- **Binds:** Install, Engine, Api, online demo; handoff section 8
- **Prevents:** a demo that needs a person during voting, after the code freeze
- **Rule:** The installer's profile, `local`, `demo` or `test`, sets `OcuRush.Engine.Config` (weather mode, seat timeout, queue cap, dashboard link); nothing else differs between them. The demo host runs the release's `docker-compose.yml` with an override that changes only ports and the restart policy, behind a proxy that serves TLS and forwards only `/ocurush`. On instance or production start the engine resets the world and clears the seat and queue; a game does not survive a restart. `OcuRush.Engine.Log` keeps a configured number of days, and the demo profile purges journals after one day. `GET /ocurush/api/health` answers `200` with the version, weather mode and seat status. Every behavior here is in the frozen code and tested on a throwaway stack with the `demo` profile. The amd64 check runs at the first demo deployment, no later than December 15.

### AD-19: One clock; the engine is deterministic

- **Binds:** Engine, Season, Api, BI, tests
- **Prevents:** stories each picking their own "today" while judges play after December 21, and nondeterminism that breaks the play-through and the reset test
- **Rule:** `OcuRush.Engine.Clock.Today()` (the current game date) is the only "today" in business logic. No OcuRush class reads `$Horolog`, `$ZTimeStamp`, `NOW()`, `GETDATE()` or Python `datetime.now()` except for provenance times, call timings and the seat timeout; a unit test searches `src/OcuRush` for them. Every KPI, cube filter, detector and query we define takes the game date or filters on dates the engine stamps. Given the same season, seed and choices, the engine produces the same days; any variation draws from a generator seeded with the season seed and day. All gating tests run weather in recorded mode.

```mermaid
sequenceDiagram
  participant P as Page
  participant A as Api
  participant E as Engine
  participant G as Product gateway
  participant S as SCO (KPIs, issues, workflow)
  participant SP as OcuRush Scene
  participant C as OcuRush Choice
  P->>A: POST /day/advance
  A->>E: phase 1 (lock, one transaction): world writes, events, Store.Scene rows
  E->>G: phase 2: sync cubes, raise KPI issues, analyze
  G->>S: documented REST + listed calls
  S->>SP: analysis request
  SP->>S: scene into analysis and options; task to OcuRush Workflow
  P->>A: GET /state (scenes ready)
  P->>A: POST /scenes/id/choice
  A->>E: Decision pending (run-stamped)
  E->>C: via OcuRush Entry
  C->>S: completeissueworkflow (5 s)
  S->>SP: resume (ms)
  SP->>E: apply effects (run checked): status applied
  P->>A: GET /state (outcome)
  C->>G: read issue until closed: productStatus confirmed
```

## Consistency Conventions

| Concern | Convention |
| --- | --- |
| Class names | `OcuRush.<Layer>.<Name>`, PascalCase, no `_`; files at `src/OcuRush/<Layer>/<Name>.cls`. Nothing of ours in `SC.*` or any `%` package |
| Custom objects | Created through the data model API at install; names final: `RushEvent`, `RushLedger`, `HumidityReading` (the product names their classes `SC.Data.<Name>`). `RushEvent` carries a `payload` JSON string, so later fields need no new object. Shapes (Story 1.6, unattended ruling U-10): every object has the product's `uid` (at most 50, AD-5 format) and required `run` Integer, `day` Integer, `gameDate` Date; every other attribute is optional (a required flag can never be relaxed); no Boolean or DateTime attributes (real times are String(20) ISO 8601 UTC with `Z`); `payload` is String(32000) JSON object text. `RushEvent`: `kind` String(16) required (`supplier`, `expiry`), `payload`. `RushLedger`, one row per ledger line: `sceneId` String(50), `optionId` String(64), `verb` String(32), `account` String(32), `amount` Numeric (signed dollars, 2 decimals), `units` Integer (signed), `payload`. `HumidityReading`, one row per run and game day (the product raises one issue per record, so the day's reading is one row; its uid `OCR-<run>-D<day>-humidity-1` is the event uid and sceneId): `peakHumidity` Integer (percent), `peakAt`, `fetchedAt` String(20), `mode` String(16) (`live`, `recorded`), `source` String(128), `payload` (hourly series, coordinates, fallback reason); written whether or not the day is wet. Attributes may be added later (the product keeps rows) but never changed or removed; the installer's rerun adds a newly listed attribute |
| Production items, KPIs, cubes | Item names start `OcuRush ` (AD-15's list); KPI and cube names start `OcuRush` |
| Ids | Game rows: AD-5. Generated dataset rows: the season prefix (AD-4). Content ids: lowercase kebab-case, unique in a season. `sceneId` = the event's uid |
| Dates | Game dates ISO `YYYY-MM-DD`; real times ISO 8601 UTC with `Z`; business dates written into product rows are game dates (AD-19) |
| Money and units | JSON numbers; dollars to two decimals, units as integers; formatting is the page's job |
| API JSON | camelCase keys; errors `{"error":{"code":"<kebab-code>","message":"<plain words>"}}` with a matching HTTP status |
| Engine state | `OcuRush.Store.*`; globals only under `^OcuRush.*` (the run number, snapshot, caches, config, locks, the active season) |
| Season load and kit check | Measured (Story 2.2): the product's loader only inserts — a row whose `uid` is already in its table is rejected and left as it is (about 30 ms per rejected row) — so `ActivateSeason` loads only the dataset's generated rows onto the installed kit, which gives the same tables as loading the full dataset into empty ones (AD-4 holds). The kit check counts kit rows only: a row whose `uid` starts `OCR-` (AD-5) or with the active season's prefix is not a kit row, so a repeat `Run` with a season or a game loaded still finds the kit loaded (AD-15 holds); the generator refuses a season prefix that a kit uid starts with (DW-7, DW-29) |
| World step | Measured and decided (Story 2.4b). The advance to game day *d* covers every calendar date after day *d−1*'s date (day 0's for *d* = 1) up to and including day *d*'s date. The first advance of `fixture-3day` (day 0 Friday 2026-12-11; days Monday 2026-12-14 to Wednesday 2026-12-16) and of `rush-week` covers Saturday, Sunday and Monday. In order: (0) slips: a shipment the season's design names in `lateTrucks`, still `Shipped` with no `updatedEta`, that would land on day *d* slips when its supplier's on-time share (the task-1 KPI's value, read in `Plan` before the world lock, only on a day a named truck is due) is under `rules.slip.threshold`; it is written `updatedEta` = day *d*'s date + `rules.slip.days` days at its ETA's time of day, through the (e) method `OcuRush.Product.World.SlipShipment`, and does not land that day; a truck slips at most once (DW-8; Story 3.1b, U-48); (1) arrivals: a supply shipment still `Shipped` lands on the first game day whose date is on or after the date of its `updatedEta` when it has one, else of its `estimatedTimeOfArrival` (one overdue at day 0 lands on day 1), and a day's landed lines of a part at a location become one `ProductInventory` lot `OCR-<run>-D<d>-lot-<n>` stored on the game date, expiring after the part's shelf life: the days from day 0 to the part's latest kit expiry; each landed shipment is written `Delivered` with `actualTimeOfArrival` = its ETA, or, for a truck overdue at day 0, the first covered date at the ETA's time of day, through the (e) method `OcuRush.Product.World.LandShipment`; the reset registry scopes the shipment table to the rows in transit at day 0, so no reset or fingerprint pages every shipment (DW-53; Story 3.1, U-47); (2) packing: a part's need is the sum, over the covered dates and the demand-plan rows active on them, of `DailyDemand` times the non-alternate BOM quantity, rounded half up once per game day over its covered dates, taken from good lots (`OcuRush.Engine.Lots.Good`: quantity above 0, expiry date after the game date + 21 days) earliest expiry first, then lowest uid, by lowering `quantity`; what good stock cannot cover is the day's shortfall, reported and not written; expired and short-dated lots are never packed, and expiry writes nothing; (3) orders: no sales order or sales shipment is written; the late sales orders at day 0 are the kit's (`Open` or `PartialShip`, requested to ship before day 0: 107); from day 1 an open or partly shipped order requested to ship on a date game day *d* covers (day 0's date counts for *d* = 1) is late when day *d* fell short of a part one of its baskets needs, and otherwise fulfilled. The step plans before the world lock: `OcuRush.Engine.World.Plan` reads the shipments still `Shipped` (the data API's `status` search, one page), the demand plan, the bill of materials and the stock through `Dataset.ListRecords`, and the task-1 KPI and the suppliers when a named late truck is due, and refuses to run while its process holds the lock. `Apply` runs under the lock, inside the caller's transaction. It refuses a plan of another run and writes through the four (e) methods of `OcuRush.Product.World`, each of which re-reads only the row it writes; a lot no longer holding its planned quantity fails the write and the step rolls back. The step writes only `SC_Data.ProductInventory` and the landed shipments' `status` and `actualTimeOfArrival` and the slipped shipments' `updatedEta` of `SC_Data.SupplyShipment`, and draws no random number. A choice's supplier effects write through `InsertLot`, `LandShipment` and `CancelShipment` (status `Canceled`); a canceled truck never lands (Story 3.1c, U-49) |
| Player-request privileges | (Story 2.4d, unattended ruling U-22; no AD text change.) The `/ocurush/api` application's one role stays `OcuRushPlayer` (`%DB_SC:R`, no credential access, no standing write access). The engine's writes for a player request are granted for that call only, through the privileged routine application `OcuRushEngine` (routine `OcuRush.Engine.Turn`), whose role holds `%DB_SC:RW` and a listed set of SQL privileges and no credential access; roles after the call equal roles before (the same pattern as the credential read, AD-13). A new game is AD-5's reset itself, so `POST /game` is served even while a reset is in progress; every other mutating call answers 409 `reset-in-progress` Story 2.5 adds to that role the resource `%Ens_Queues:W` and SQL `SELECT` on `Ens.BusinessProcess`, `EnsLib_Workflow.TaskResponse`, `EnsLib_Workflow.Worklist` and `Ens.MessageHeader` (reset's queue purge and counts; the analysis stamp) (U-23) Owner conditions (U-22): every player route has a real-HTTP test as the unprivileged web user; a request outside the allowlist is refused with no write; a test shows the role is dropped after the call; `OcuRushPlayer` is never widened to fix a later failure. Story 3.4 adds `INSERT` on `SC_Data.RushLedger` to `OcuRushEngine` (not `OcuRushPlayer`): a later effect's ledger lines are written in phase 1 (U-61) |
| Concurrency | One lock, `^OcuRush.Lock("world")`, 10 s timeout, around every world mutation (advance phase 1, applying effects, reset, new game, seat change). No holder of it waits on the production or on a REST call. Taken and released only through `OcuRush.Engine.WorldLock` (Story 2.4c) A second lock, `^OcuRush.Lock("turn")` through `OcuRush.Engine.TurnLock`, serializes the engine work of player requests (new game, advance) one at a time; it may be held across product REST calls, and is always taken before the world lock, never under it (Story 2.4d). `GET /lots/next/<itemId>` takes neither lock: it only reads, so a public read never waits for or holds up the player's turn (Story 3.2, U-52). A third lock, `^OcuRush.Lock("forecast")`, taken with no wait by `OcuRush Weather` around a background forecast fetch only, lets one fetch run at a time; a request that finds it held is sent again later, so a reading never waits on a fetch (Story 3.3c, U-57) |
| Output | No engine, gateway or Api code writes to the current device; logging goes to `OcuRush.Engine.Log` |
| Config | `OcuRush.Engine.Config`, set by the installer's profile (AD-18) |
| Content files | JSON under `content/<season-id>/` (`season.json`, `scenes/<scene-id>.json`, `playthrough.json`); `content/art-ids.json`; recorded weather samples under `content/weather/`. `season.json` lists the scene order; a scene's trigger is `on: {kind, when}`; slots are `{camelCase}`; `"literal": true` on an object exempts its text from the digit rule (Story 2.1) The shipped season's text is original, plain US English, and names no real company or person (owner condition, U-16). An effect with `after` (game days, 1 to 7) and `overnight` (its slotted line) is a later effect: stored when the choice is carried out and applied in the due day's phase 1 (Story 3.4, U-61). `rules.score` holds the score rule's constant `start`; the score is `start` plus the sum of every ledger line's amount, read through the KPI `OcuRushLedger` (Story 3.4b, U-62) |
| Product defects | Guard percentage KPIs against a zero denominator; never search the data API with ISO date-times or text date ranges; never list a custom-object KPI through the listings call; take an issue's close time from our ledger; read Boolean attributes through one gateway helper; insert into `SC_Data` without `recordCreatedTime` and `lastUpdatedTime` and check `SQLCODE` after every statement; retry a cube build that fails on its lock; the product's rebuild-all task reports success when a cube's build lost its lock, so check each cube's latest build row Measured (Story 2.4): an issue-raising KPI over one of our cubes needs the service user to hold SQL `SELECT` on that cube's listing table (without it, `kpiissues` answers 500 `<INVALID OREF>`); deleting an issue over REST leaves its analyses behind (measured) and, by inference, their options `SC_Data` Date columns take the logical (internal) date in SQL (ISO text fails validation, SQLCODE -104); `runissueanalysis` without a process answers 400 (Story 2.4c) Measured (Story 2.5): an analysis run by a custom process stays `running custom bp` until `CheckIssueAnalysisStatus` runs; that task, run without SQL `SELECT` on `Ens.MessageHeader`, marks the analysis `failed` and still returns OK; a workflow role with no users logs `ErrNoUsersFound` and still makes the task As the service user, `GET /api/SC/scdata/v1/issues/<uid>` answers 500 while the issue's custom analysis runs (Story 2.5). Every issue-raising KPI's description is 128 characters or fewer: a longer one is accepted, but `kpiissues` then raises no issue and reports no error (`newIssue:0`; `SC.Data.Issue.description` MAXLEN 128; tracker issue 15). A SAM transformation rule that returns an error is logged as completed and its option evaluated on the unchanged snapshot (tracker issue 16; the game uses no transformation rule) Measured (Story 2.6): `completeissueworkflow` completes the workflow task within milliseconds but answers only after 5.0 s, the issue then reading `workflow action triggered`; during those 5 s a single-issue read and a reset's deletion of its analysis wait, the issue list does not; a second completion of the same issue answers 400 "not in workflow status" (one sent during the first waits for it); `WorkflowActionStatus` called before the completion returns blocks until it does, and on an issue in `workflow action error` it blocks 25 s and fails Measured (Story 2.6b): a reset's deletion of a scene process waits while the process is still in `OnResponse`, then finds the row gone (`ERROR #5810`), so a process that disappeared during the wait counts as cleared; IRIS SQL reads see uncommitted rows, so a transaction's last write (the decision `applied`) is the one readers rely on Measured (Story 2.6c): after `completeissueworkflow` returns, a reported issue reads `closed` 0.15-0.45 s later (once 5.1 s); `WorkflowActionStatus` on a `closed` issue blocks 25 s and fails; `runissueanalysis` on an issue whose workflow task was completed answers `201` and runs the analysis process again with a new task, which needs the status stamp to reach `workflow`; `PATCH issues/<uid>` `{status: closed}` closes an issue in `workflow action error` and leaves its analysis Measured (Story 2.6d): production jobs run as `_Ensemble` with `%All`; on an issue whose workflow task was completed, `runissueanalysis` answers `201` in 5 ms and, with the status stamp every 0.1 s, the issue is at `workflow` 0.23 s later; a completion with the new letter then carries the choice out 0.30 s after the first `400` Measured (Story 2.7): when an event row is deleted while the event cube still counts it, the product's KPI issue raise (the minute task's `UpdateKPIIssue`, or `kpiissues`) closes that row's issue (`noLongerValid`) and raises a new open issue with no `impactedObjectId`; reset therefore also deletes an issue with no impacted object raised by one of OcuRush's own KPIs, never any other (not filed; reported to the Planner) A KPI condition using `%NOT` answers 500 (measured, Story 3.1). For a supply shipment still in transit the cube's arrival categories are computed from the real clock, so the task-1 KPI counts delivered shipments only (AD-19; Story 3.1). Measured (Story 3.3b plan): a KPI condition over 512 characters is refused at the definition; a member range (`&[a]:&[b]`) is accepted as a condition but its raise fails and raises nothing, so a threshold is written as a member set; members a set names that the cube does not hold are ignored; several `kpiConditions` on one KPI are ANDed. The KPI values call ignores a dimension filter in its query (`?day=2`): read by expanding one dimension (measured, Story 3.4b plan). Each documented REST call signs in with HTTP Basic and IRIS hashes the password (PBKDF2-SHA512, 10,000 iterations, about 3 ms of one core) on every call; a user with a lower work factor (1,024) is refused over REST (measured, Story 3.5 plan). |
| Public text | US English, plain words; the owner is "the owner" (they/them), no employer named; no other entry or entrant named; reference source cited by class and method, never pasted; no file describes how a shipped account can be taken over; text claims only what the product does |
| README | TL;DR first (the same text as the Open Exchange listing); the one-command install; platform requirements (Docker with the `docker compose` plugin, disk and memory for a 6.5 GB image and about 2.3 GB in use, arm64 or amd64) with any `sudo` step marked; the task-2 `curl` line; how to open the dashboard; "What is real here"; the bonus table. The clean-clone test runs its commands verbatim |
| External requests | Only the kit fetch at install and the weather fetch; the `User-Agent` names only the application |
| No AI | No AI model or AI service anywhere in the product [owner] |

## Stack

| Name | Version |
| --- | --- |
| Supply Chain Orchestrator Community Edition image | `supplychainorchestrator-community:2026.1-1.7.3` |
| InterSystems IRIS (ObjectScript) | 2026.1 Build 234U |
| Embedded Python | 3.12 (on the image), standard library only |
| Page | HTML, CSS, JavaScript ES2022 modules; no framework, no build step |
| Playwright (`@playwright/test`, test only) | 1.65.2, pinned exactly (Apache-2.0) |
| Node.js (test only) | 26 LTS |
| IPM (package format; not on the image) | 0.10.11; the package installs into namespace `SC`, while IPM itself loads only in `%SYS` and is mapped to every namespace (`zpm "enable -map -globally"`) on this image [AMENDED 2026-12-13, Story 8.1 plan, measured M1] |
| Contest kit | commit `90f15b90705043aab2cd79092db925acc3604a62` |
| Weather source | National Weather Service API, `api.weather.gov` hourly forecast (no key; `User-Agent` required) |
| Docker Compose | the `docker compose` plugin, v2 or later (v5.8.1 current) |
| CI runner | GitHub Actions `ubuntu-24.04` |
| `actions/checkout` (CI only) | v7.0.1, pinned to commit 3d3c42e5aac5ba805825da76410c181273ba90b1 (MIT) |

## Structural Seed

```text
OcuRush/
  src/OcuRush/
    Content/      # schema classes, Loader, Vocabulary
    Season/       # Generator (Embedded Python), Active (the active season's record and accepted copy)
    Engine/       # Clock, Day, Detectors, Triggers, Composer, EffectVerb, Effect/<Verb>, Score, Seat, Reset, ResetRegistry, PlayThrough, Config, Log
    Store/        # Game, Day, Scene, Decision, IssueCache, CallLog
    Product/      # Gateway (REST client, call log, credential read) and the concern classes that extend it: Dataset, Cubes, DataModel, Production, Security, ServiceUser
    Production/   # EntryService, SceneProcess, ChoiceOperation, WeatherService
    Api/          # Game (the page's REST), Lots (task 2)
    BI/           # dashboard; Late/ holds the cubes over custom objects, compiled by the installer
    Install/      # Installer, profiles, kit manifest
    Test/         # %UnitTest classes
  content/
    art-ids.json
    fixture-3day/ # season.json, scenes/, playthrough.json
    rush-week/    # the five-day season written with the owner
    weather/      # recorded samples (wet, dry)
  web/
    index.html
    js/           # state client, screens, motion
    theme/tokens.css
    art/          # catalog.json, one SVG module per art id
  ci/             # stack.sh, gate.sh, content-gate.sh, content-reload.sh, install-test.sh
  tests/contract/ # state-shape.json
  tests/e2e/      # Playwright
  .github/workflows/  # the one amd64 install-and-play workflow
  docs/api.md, docs/art-direction.md
  docker-compose.yml, module.xml, README.md, ASSETS.md
```

```mermaid
flowchart TB
  subgraph Host[Judge's machine, CI runner or demo server]
    subgraph C[One container: the contest image]
      WEB[/ocurush page and /ocurush/api/]
      SC[(Namespace SC: product, OcuRush classes, production)]
      BIW[/csp/sc IRIS BI dashboard, local installs/]
    end
    PX[Demo only: TLS proxy forwarding /ocurush]
  end
  NWS[api.weather.gov] -->|hourly forecast| SC
  KIT[Kit on GitHub at the pinned commit] -->|install only| SC
  Browser --> PX --> WEB
  Browser --> BIW
```

## Capability → Architecture Map

| Capability / Area | Lives in | Governed by |
| --- | --- | --- |
| Install with one command, kit fetched and checked, reset to day 0 (build item 1) | Install, `ci/`, `docker-compose.yml`, CI workflow | AD-15, AD-12, AD-13 |
| Day engine: advance, events, choice written back (item 2) | Engine, Store, Product, Production | AD-1, AD-2, AD-3, AD-5, AD-16, AD-19 |
| The three event kinds on their tasks (item 3) | Engine detectors, Production weather, Api lots | AD-2, AD-14 |
| Page with theme (item 4) | `web/` | AD-9, AD-11, AD-3 |
| Content schema, loader, play-through (item 5) | Content, Engine PlayThrough, `ci/content-gate.sh` | AD-6, AD-7, AD-16 |
| The season: generator for the five-day dataset, then its content (item 6) | Season, `content/rush-week/` | AD-4, AD-6, AD-7 |
| Dashboard, "what is real here" (item 7) | BI, Engine composer, page panel | AD-14, AD-8 |
| README, IPM, single-seat online demo (item 8) | `README.md`, `module.xml`, demo profile | AD-15, AD-10, AD-13, AD-18 |
| A second season (item 9) | Another season folder | AD-4 |

## Open Questions

- **Unauthenticated `/ocurush` on a fresh image without changing a shipped account (AD-13) (resolved):** answered by Story 1.4, 2026-12-03. Measured on a throwaway stack of a fresh build, and read again by the install test from the host on the real applications: unauthenticated applications (`AutheEnabled` 64, `MatchRoles` exactly `:OcuRushPlayer`, no resource) answer `200` with no credentials, run as `UnknownUser` with the application role, and a `%CSP.REST` dispatch class with `UseSession = 0` sends no cookie. `UnknownUser` stays `Enabled` 1, `ChangePassword` 0 and no roles; no shipped account is created, changed or signed in as. The application role needs `%DB_SC:R`: with no resource the routes answered `403`. The owner has nothing to decide; AD-13's Rule text is unchanged.

## Deferred

- **The one-command form (resolved):** the installer runs at image build, started by plain `docker compose`. Story 1.2 adds a `Dockerfile` and a `build:` section to `docker-compose.yml`; one `RUN` step starts the instance, calls `Installer.Run(root, profile)` through `iris session IRIS -U SC` and stops the instance. The judge's one command, from a clean clone, is `docker compose up -d --build --wait`. `root` is the fixed in-image folder `/opt/ocurush/`; the profile is the compose build argument `PROFILE`, set from the environment variable `OCURUSH_PROFILE` (default `local`), so the demo host sets `OCURUSH_PROFILE=demo` in its environment or git-ignored `.env` and its override file still changes only ports and the restart policy (AD-18). A first-start form (`iris-main --after`) was rejected because it would rerun the kit fetch on every container restart; a wrapper-only form fails AD-18. Bound by AD-15, AD-13, AD-17, AD-18. Resolved by Story 1.1, 2026-12-03, on these measurements of a throwaway stack of the image (arm64, 2026-12-03):
  - The databases live in the container's writable layer (`/usr/irissys/mgr/sc/data/`); they survive `docker compose restart` and are gone after `down` then `up`.
  - `ISC_DATA_DIRECTORY` on a named volume works only at a path the image owns and starts in 7 s; it is not wanted, since a game does not survive a restart (AD-18).
  - `iris session IRIS -U SC` runs as `irisowner` with `%All` and no password, in a running container and in a `docker build` `RUN` step after `iris start`, so the installer needs no shipped account's password and changes none (AD-13); the unauthenticated `/ocurush` was answered by Story 1.4 (see Open Questions).
  - A cold `up` to healthy takes 6 s with the image pulled.
  - Story 1.2 settled the contract: the pinned base image is the `FROM` line of the `Dockerfile`, and the compose service has no `image:` key (Compose would tag the built image with the upstream pin). The one `RUN` step compiles only `OcuRush.Install.Installer` and calls `Run`; `Run`'s first act is to load and compile every class under `root/src/OcuRush/` except `BI/Late/` and the installer class itself, which is the one definition of the package's normal compile (the IPM path in item 8 calls the same `Run`). The step fails the build, with the installer's plain message, when `Run` returns an error. The `ci/` scripts and the build bound are described in the story 1.2 spec.
- **How persistent the `Ens.Config` changes are across a production restart (resolved):** answered by Story 1.4, 2026-12-03. Items and settings saved through `Ens.Config.Production` and `Ens.Config.Item` (`%Save`, then `Ens.Director.UpdateProduction` when the production runs) survive `StopProduction` and `StartProduction` and a container restart; the product's production class is not edited. A compile of that class reloads its configuration from the class (`Ens.Projection.Production.OnCreateProjection`) and drops them, as measured on a throwaway stack in Story 1.4's review; the installer never compiles it, and a second `Run` puts them back. AD-15's restart test is `OcuRush.Test.Production` (it restarts the production through the gateway and checks every listed item, the 1 s `Queue Issue Analysis` interval and the workflow role).
- **The season's scenes:** season design with the owner; bound by AD-4. Which kit rows the generator keeps is resolved by AD-4 [ADOPTED: planner]: every kit row as it stands on the snapshot date; the spike's 'about 120 lots' are the kit's own 120 lots, kept as they are (DW-12, Story 2.2).
- **A second season:** build item 9; another season folder through the same generator.
- **An allow-listed, read-only dashboard path on the demo's proxy:** decided when the contest's bonus definitions are published; AD-13 keeps it off.
- **Starting values for game rules:** the spike's final report used a 95% humidity peak and a $100,000 contingency budget; the season's content sets them (AD-4).
- **Audio:** none in the first cut.
