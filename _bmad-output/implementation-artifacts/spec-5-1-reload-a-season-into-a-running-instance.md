---
title: 'Story 5.1: Reload a season into a running instance'
type: 'feature'
created: '2026-12-09'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: ['multiple-goals', 'oversized']
owned_ledger: ['DW-54', 'DW-104', 'DW-120', 'DW-177', 'DW-178']
deferred:
  - summary: >-
      The product's data API answers at most 1000 rows a page, so ListRecords with a page size above 1000 returns a cut list and no error; OcuRush.Test.World asks for 2000 Delivered shipments (about 1,667 exist) three times.
    evidence: |-
      Measured on ocr-5-1-p1 (plan stage): ListRecords with pageSize 20000 returned exactly 1000 rows, status OK, for salesorders, salesorderlines, salesshipments, salesshipmentlines, purchaseorders, purchaseorderlines, supplyshipments and supplyshipmentlines. The guard in Product/Dataset.cls ListRecords only refuses a page that holds pageSize rows or more. Product callers all use 1000, so only the three test reads are affected.
    location: >-
      src/OcuRush/Product/Dataset.cls ListRecords; src/OcuRush/Test/World.cls:411,435,478
    severity: medium
---

<intent-contract>

## Intent

**Problem:** A content session has no way to put an edited season into a running instance. `ActivateSeason` refuses a changed design or another season while rows are loaded and names `ReloadSeason`, and `ReloadSeason` does not exist. Under it lie three faults on the same path. A dataset change over a played game ends in a refuse-refuse circle: Take refuses the game rows, and Reset refuses the other dataset (DW-54). The installer's new game and its registry-change reset run outside the turn lock (DW-104). And after an in-place upgrade that adds a registry table, `Reset(1)` skips that table, so the new snapshot keeps the trucks a game landed as `Delivered` (DW-120).

**Approach:** `ci/content-reload.sh <container> <seasonId>` stages the host's season in the container and runs `OcuRush.Install.Installer.ReloadSeason(id, stagedDir, .report)`. That method holds the turn and refuses while a player holds the seat. The loader checks the staged copy, and on faults the method prints each one with its file and JSON path and changes nothing. With the same season, design and a matching snapshot, it keeps the new copy, updates the KPIs and the pool sizes, and starts a new game. Otherwise it calls `ActivateSeason` in replace mode: reset to the old snapshot first, remove the old season's generated rows through the data API, load and snapshot the new dataset (at most 30 s), then start a new game. Then the play-through runs and the script prints its report. The content guide, DW-177 and DW-178 move to a sibling Story 5.1b (ruling R-b).

## Boundaries & Constraints

**Always:** Every refusal is decided before anything changes: content, seat, turn, kit state, the AD-4 refusals, the DW-120 guard. A refusal leaves the record, the copy, the rows, the snapshot, the run, the game row and the seat as they were. The only exception is the seat's own idle rule, which `Seat.Gate` applies as any request does. Replace mode removes only rows whose uid starts with the active season's prefix or the new one, never a kit row or a game row. The rows are deleted through the documented data API, children first (the manifest's load order reversed), in `Reset`'s worker pool. The turn is taken through `OcuRush.Engine.Turn` only, before the world lock, and `ReloadSeason` holds it from the seat check through the play-through's final new game. No world-lock holder calls the product. The script names its container explicitly and sends the session only fixed lines plus the season id that its pattern has accepted. It prints the installer's lines and the report, and never a credential. A reload over an instance with no season active, or with no OcuRush installed, refuses.

**Never:** Change AD-17's targets or limits, the 30 s activation bound, a seat rule number or `state-shape.json`. Edit `epics.md`, the spine or `docs/api.md`. Add a product config value or an AD-1 letter. Delete by SQL. Write the host's `content/<season>/playthrough.json` from the reload (the content gate does that). Change the installed `content/` folder of the instance. Touch the dev slot or any instance other than an `ocr-5-1-*` stack. Add a test seam to product code. Build the content guide, DW-177 or DW-178 here (Story 5.1b).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Scenes or rules changed | Same id, same design, snapshot matches; a scene text and `rules.humidity.threshold` edited; day 1 played | Prints `Reload: <id>: scenes and rules loaded; dataset <12 hex> unchanged`. The copy holds the edits, and the humidity KPI holds the new threshold. The dataset, rows and snapshot are unchanged. The game is at day 0, run + 1, with the starting fingerprint. No `Season:` line | none |
| Design changed (DW-54) | Same id, forecast quantity 60 to 61; day 1 played (game rows exist) | Reset to the old snapshot, the `FX-` row replaced, `Season: <id> active; loaded 1 generated row (SC_Data.DemandPlan 1) in n.n s; dataset <h>` with n at most 30, `Snapshot: taken ...`, then a new game. No `OCR-` row is left, and the fingerprint is the new starting one | none |
| Another season | id `other-season`, prefix `OT` | 0 `FX-` rows and 1 `OT-` row. The active id is `other-season`, and the snapshot matches. Reloading `fixture-3day` from the installed folder restores both counts | none |
| Snapshot stale (resume) | Same id and design, snapshot not `Matches` | Takes the design path. `ActivateSeason` loads nothing it already holds and takes the snapshot | none |
| Faulty content | A digit in `recommendation` of `expiry-whole-lot.json` | One `Reload: fault fixture-3day/scenes/expiry-whole-lot.json $.recommendation: ...` line per fault. Error status, refused report, script exits 1. The game stays at day 1 | nothing changed |
| Seat held (R-a) | A player is seated, inside the idle time | Error: the seat is held, give it up or wait for its idle time. The seat, its game and the queue are kept. Exit 1 | nothing changed |
| A place waits | Seat empty, one place queued | The reload runs. No admission happens during it, because the turn is held. The first gated request after it admits the place at day 0 of the new content | as today's handover |
| Turn busy | Another process holds the turn more than 5 s | Error with the busy words. Exit 1 | nothing changed |
| Old registry, played (DW-120) | The snapshot signature lacks a table or columns the registry now lists; game not at day 0 `ready` | `ActivateSeason` and the reload refuse, naming the table, and nothing changes: the landed trucks stay `Delivered` and the old signature stays | refused before the reset |
| Old registry, day 0 | As above, game at day 0 `ready` | Reset (old snapshot), then retaken: the signature is current and the snapshot holds the 110 shipments in transit | none |
| Play-through fails | Reload succeeded, a play fault | New content stays active, game at day 0. Report printed with its faults, script exits 1 | report names the faults |
| Script arguments | Missing, bad container name, season with no `season.json`, bad timeout | Exits 2 with a usage line, before any docker call | none |

</intent-contract>

## Code Map

- `src/OcuRush/Install/Installer.cls` -- `StepNewGame` 336-346 calls `Reset.NewGame` directly (DW-104). `ActivateSeason` 348-490: load 392-393, kit state 395-399, generate 403-408, decide 422-451 (the refusals at 441-442, 445-446 and 449-450 name `ReloadSeason`), load 452-456, `Keep` 457, counts 459, `EnsureKpis` 461, production items 463, cubes 465-468, `EnsureSnapshot` 469, `Weather.Ahead` 471-472, lines 473-485. `EnsureSnapshot` 538-564 does the registry-only `Reset(1)` at 549-552 (DW-104, DW-120). `FaultsStatus` 566-576. `StepError` 616.
- `src/OcuRush/Engine/Reset.cls` -- `Reset(oldRegistry)` 101-110. `Precondition` 145-161, where the old-registry branch 152-157 checks only the dataset (DW-120). `PatchBack` 288-308 is `Private`; the action `delete` is already in `RestoreRow` 314-324.
- `src/OcuRush/Engine/Snapshot.cls` -- `("signature")` is `ResetRegistry.Signature()`, the registry's tables as JSON text (`ResetRegistry.cls` 51-55), so it can be parsed to find what an old snapshot covered. `Take` 24-50 refuses `OCR-` rows. `Problem` 78-89, `Matches` 93.
- `src/OcuRush/Engine/ResetRegistry.cls:20-31` -- five tables; `SupplyShipment` is scoped to `{"status":"Shipped"}` with three columns.
- `src/OcuRush/Engine/Turn.cls` -- `NewGame` 49-54 (in-process, ungated, takes the turn in `Serve`). `Serve` 136-230 (busy at 153-155). `HandOver` 299-311 skips the handover when the turn stays busy for 5 s (`TurnLock.SECONDS`).
- `src/OcuRush/Engine/Seat.cls` -- `Gate("")` 102 drops expired places and applies the idle rule. `("seat")` storage is at 6-7, and no public "is the seat held" read exists. `Places` 262.
- `src/OcuRush/Engine/PlayThrough.cls` -- `Run(seasonId, .report, contentDir)` 77. It writes the report into `contentDir`, hashes that season folder and ends with a new game. `Refusal` 164 needs a matching snapshot. The refused report shape is `{season, result: "refused", faults}`. Measured on `ocr-5-1-p1`: a fixture run takes 43.4 s (3 games).
- `src/OcuRush/Product/Dataset.cls` -- `KitTableCounts` 41-77 (SQL counts under letter (c), with the `only` prefix). `ListRecords` 84-104: the data API caps a page at 1000 (see `deferred`), so it cannot list the generated uids of a big table. `DeleteRecord` 142-151. Measured: `DELETE demandplans/FX-DP-001` 0.02 s, then `LoadKit(<work>/season/fixture-3day/additions, ["LoadDemandPlan"])` 1.2 s, and `ActivateSeason` then reads `already loaded`.
- `src/OcuRush/Install/KitManifest.cls:16-38` -- 17 entries with `table` and `loader` but no data API name. Measured names: `locations, carriers, products, billofmaterials, customers, suppliers, inventorythresholds, productinventories, salesorders, salesorderlines, salesshipments, salesshipmentlines, purchaseorders, purchaseorderlines, supplyshipments, supplyshipmentlines, demandplans`.
- `src/OcuRush/Season/Active.cls` -- `Keep` 17, `Id`/`Prefix`/`Dataset` 63-80, `Copy` 82, `("generated", table)`; there is no reader for the generated counts yet.
- `ci/content-gate.sh` -- the session pattern 98, the `REPORT=` line 196-211 (the printing to share), `run_bounded`. `ci/bounded.sh`. `tests/ci/content-gate.test.sh` has the docker-shim pattern for a new shell test.
- `src/OcuRush/Test/GameCase.cls` -- the base for game tests (`OnBeforeOneTest` reset and clean check, `OnAfterOneTest` puts back `^OcuRush.Snapshot` and `^OcuRush.Season`). `ContentCopy` 246. `src/OcuRush/Test/SeasonActivation.cls:582` `WriteContent(dir, id, quantity, prefix)`, a scratch season from the accepted copy. `TestRefusalsChangeNothing` 615 must stay green. `Test/WorldLock.cls:30` `Hold(lockClass)` holds a lock in a job. `Test/Reset.cls:242` `TestAChangedRegistryRetakesAfterAReset` (signature `[]` at day 0, which must stay green). `Test/Reset.cls:425-466` is the lock scan, which counts 2 turn takers.
- `tests/contract/stack.js` -- `stackExec`, `clearSeat`, `runNumber`, `joinSeat`. The contract project has `timeout: 100000` (`tests/playwright.config.js:16`) and runs 1 worker.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Engine/Turn.cls` -- add `Hold() As %Status` (takes `TurnLock`, the usual 5 s wait; on timeout an error with `BUSYTEXT`) and `Free()`. Document them as the installer's way to hold the turn across a reload or a reset (AD-15). -- DW-104, keeping the rule that only Turn takes the turn.
- `src/OcuRush/Engine/Seat.cls` -- add `Held() As %Boolean`, 1 while `("seat")` holds a player. Document it. -- AD-10 check.
- `src/OcuRush/Engine/Reset.cls` -- in `Precondition(1)`, parse the snapshot's `("signature")`. When a current registry entry with columns is missing from it or differs from it, refuse, changing nothing, unless the game row is at day 0 and `ready`. The text names the table and says that a fresh instance is the way out. Make `PatchBack` public, and say in its doc that the installer's row removal uses it too. Update the class doc. -- DW-120, Rule 2.
- `src/OcuRush/Product/Dataset.cls` -- add `KitTableUids(table, prefix, Output uids As %DynamicArray)`: SQL `SELECT uid ... WHERE uid %STARTSWITH ?`, the same table-name guard as `KitTableCounts`, letter (c) named in its doc. -- the data API's page cap.
- `src/OcuRush/Install/KitManifest.cls` -- add `"api"` (the measured names) to each entry. Document the field.
- `src/OcuRush/Season/Active.cls` -- add `Generated(Output byTable)`, the reader of `("generated")`.
- `src/OcuRush/Install/Installer.cls` -- (1) `StepNewGame` calls `Turn.NewGame(.reply)`, with the same `Game:` line and the run from the reply. (2) `ActivateSeason(id, contentDir = "", replace As %Boolean = 0)`. Every refusal is decided first. Then, when the snapshot will be retaken (`'Matches(new dataset)`) and it is for the active dataset, `Turn.Hold` → `Reset.Reset(1)` → `Turn.Free` runs before anything changes. That moves `EnsureSnapshot`'s reset here, and `EnsureSnapshot` then only takes. With `replace` 1, the three AD-4 refusals become removal: unless the held rows are this dataset's, recorded and in line, delete every row of the active prefix and of the new prefix (`KitTableCounts` `only` → `KitTableUids` → `Reset.PatchBack` with `{api, table}` from the manifest, in reverse manifest order), then load as today. The `Season:` line's seconds still cover the whole activation. (3) `ReloadContent(id, contentDir = "") As %Status`, in this order: `Turn.Hold` (busy → refuse); refuse when no season is active (`Active.Id()` ""); load with `Content.Loader.Load`, and on faults write one `Reload: fault <file> <path>: <message>` line each and return `FaultsStatus`; `Seat.Gate("")` (the idle rule any request applies), then refuse if `Seat.Held()`. Scenes-and-rules path when id = active id, the design JSON equals the active copy's, and `Snapshot.Matches(active dataset)`: `Active.Keep(new, dataset, generated)`, `EnsureKpis`, `EnsureProductionItems(ProductionItems.List(rules.maxScenesPerDay))`, then the `Reload:` line. Otherwise `ActivateSeason(id, contentDir, 1)`. Then `StepNewGame`, then `Turn.Free`. (4) `ReloadSeason(id, contentDir = "", Output report) As %Status`: `Turn.Hold`, `ReloadContent`, `PlayThrough.Run(id, .report, contentDir)`, `Turn.Free`. Any refusal before the play gives `report = {season, result: "refused", faults: [<the status text>]}`. Update the class doc and `STEPS` doc. -- the AC, DW-54, DW-104, AD-6.
- `ci/playthrough-report.sh` (new, sourced) -- `print_report <session-output-file>` reads the last `REPORT=` line and prints the result, each fault (`<prefix>: fault: ...`) and the indented JSON, as `content-gate.sh` 196-211 does now, and returns the result. `ci/content-gate.sh` uses it with no change to its output. -- Rule 2.
- `ci/content-reload.sh` (new) -- `ci/content-reload.sh <container> <seasonId>`. The header states the contract. The container is a running container name or id (`^[A-Za-z0-9][A-Za-z0-9_.-]*$`). The season must match `^[a-z][a-z0-9-]*$` and have `$OCR_CONTENT_DIR/<season>/season.json` (default: the repository's `content/`). `OCR_CONTENT_RELOAD_TIMEOUT` defaults to 300. Bad arguments exit 2 with no docker call. Not running exits 1. Staging: `rm -rf /tmp/ocurush-reload && mkdir -p /tmp/ocurush-reload/content` in the container, then `COPYFILE_DISABLE=1 tar` of `art-ids.json`, `weather/` and `<season>/` piped to `docker exec -i <c> tar -x -C /tmp/ocurush-reload/content`, as the container's user, so that the instance can write the report there. One session in `SC` runs `ReloadSeason("<season>","/tmp/ocurush-reload/content/",.r)` and writes `REPORT=` and `STATUS=`. The script prints the session's `Reload:`, `Season:`, `Snapshot:` and `Game:` lines, then `print_report`. Exit 0 only for `STATUS=1` with result `pass`. No `REPORT=` line means exit 1, with a line saying that the instance gave no answer and that OcuRush may not be installed in namespace `SC`. Bounded by `run_bounded`.
- `tests/ci/content-reload.test.sh` (new) -- with a docker shim and a session shim and no container: the argument refusals exit 2 and never call docker; a stopped container exits 1; the tar and session lines carry the season and the staged folder; pass exits 0 with the report printed; a refused report exits 1 with each fault line; no `REPORT=` exits 1; the output holds no line the shim marks secret. -- Rule 3, shell tier.
- `tests/contract/stack.js` -- add `stackContainer()` (the iris container id of `OCR_E2E_PROJECT`) and `reloadScript(season, contentDir)`, which runs `bash ci/content-reload.sh` on the host with `OCR_CONTENT_DIR` and returns `{status, out}`.
- `tests/contract/reload.spec.js` (new) -- each test copies the repository's `content/` pieces into a temp folder, plays day 1 over HTTP and leaves the seat. (a) A digit in `recommendation`: exit 1, one fault line with the file and `$.recommendation`, and the run, game day, dataset and copy hash unchanged (`stackExec`). (b) A held seat: exit 1 with the seat words, and nothing changed. (c) Scenes and rules: exit 0, the `Reload:` line, no `Season:` line, report `pass`, the copy holds the edit, the dataset unchanged, game day 0. `afterEach`: `clearSeat`, then `ReloadContent("fixture-3day")` from the installed folder through `stackExec`. `test.setTimeout(140000)`. -- Rule 3, AC1, AC2, AC5.
- `tests/contract/reload-design.spec.js` (new) -- day 1 played, forecast quantity 61: exit 0, the `Season:` line's seconds at most 30 (recorded), `Snapshot: taken`, report `pass`, a new dataset, no `OCR-` row. Same restore. -- Rule 3, AC3, DW-54.
- `src/OcuRush/Test/SeasonReload.cls` (new, extends `GameCase`) -- the matrix rows scenes-and-rules, design (played), another season, faulty content (played), seat held, a place waits, turn busy (`Test.WorldLock.Hold("OcuRush.Engine.TurnLock")`) and stale snapshot, through `ReloadContent` and `CallText`. Write the scratch content with `SeasonActivation`'s `WriteContent`; move it to `ScratchCase` so that both classes call one copy. `OnAfterOneTest` reloads the installed `fixture-3day` when the active id, dataset or copy differs, then calls `##super`. Each test starts only when the fixture's rows are intact, as `SeasonActivation.Precondition` checks them.
- `src/OcuRush/Test/ReloadGuards.cls` (new, extends `GameCase`) -- DW-120 played: set the signature to the registry without its `SupplyShipment` entry, kill that table's snapshot rows, `Turn.Advance` day 1 (trucks land), then `ActivateSeason` and `ReloadContent` both refuse naming `SC_Data.SupplyShipment`; the Delivered trucks, the signature and day 1 are kept. DW-120 day 0: the same setup at day 0 retakes, with 110 shipments in transit in the snapshot and a current signature. DW-104: with the turn held in a job, `StepNewGame` and a registry-change `ActivateSeason` return the busy error, and the run and snapshot are unchanged. Also: each manifest `api` answers `GetRecord` for a uid that `KitTableUids` gives.
- `src/OcuRush/Test/Reset.cls` -- the lock scan expects 3 turn takers (`Serve`, `HandOver`, `Hold`) and states it in its doc (R-c).
- `content/fixture-3day/playthrough.json` -- regenerate it with `ci/content-gate.sh` on a fresh stack (the `engineHash`).

**Acceptance Criteria:**
- AC1: Given an instance with the fixture active and a played day, when `ci/content-reload.sh` runs a season with loader faults, then it exits 1, prints each fault with file and JSON path, and the record, copy, rows, snapshot, run and game day are unchanged (reload.spec (a), SeasonReload).
- AC2: Given only scenes or rules changed, when the script runs, then the new copy and KPI threshold are active, the dataset and snapshot are unchanged, the game is at day 0 with a new run, the play-through runs and the script prints its `pass` report and exits 0 (reload.spec (c), SeasonReload).
- AC3: Given a changed design over a played game, when the script runs, then the old snapshot's reset comes first, the season's rows are replaced, the `Season:` line reports at most 30 s, the new snapshot matches, no game row is left, and the report passes (reload-design.spec, SeasonReload).
- AC4: Given another season id, when `ReloadContent` runs, then the active season's rows are removed and the new season's loaded, and reloading the fixture restores them (SeasonReload).
- AC5 (AD-10, R-a): Given a seated player, when a reload runs, then it refuses and the seat and game are kept. Given a queued place, then the place survives and is admitted after the reload at day 0. Given a busy turn, then it refuses (reload.spec (b), SeasonReload).
- AC6 (DW-120): Given a snapshot whose registry lacked a table the registry now lists with columns, when an activation or reload runs after a played day, then it refuses and changes nothing; at day 0 it retakes and the new snapshot holds the 110 trucks in transit (ReloadGuards).
- AC7 (DW-104): Given the turn held elsewhere, when `StepNewGame` or a registry-change activation runs, then it returns the busy error and changes nothing; the lock scan finds exactly three turn takers, all in `Turn` (ReloadGuards, Reset).
- AC8: Given bad arguments, a stopped container, a refused report or no answer, when the script runs, then it exits 2, 1, 1 and 1 with the lines described, and a pass exits 0 (content-reload.test.sh). `content-gate.test.sh` stays green on the shared printer.
- AC9: Given the final tree, when the unit gate, the content gate and the shell suites run on fresh stacks, then all pass, `playthrough.json` carries the new `engineHash`, and AD-17's targets and limits are unchanged.

## Spec Change Log

- 2026-12-09 (lead, spec validation): R-a, R-c, R-d, R-e kept (vetoes U-114, U-116, U-117); R-b applied (Story 5.1b inserted, veto U-115); deferred row filed as DW-185. See `### Lead rulings`.

## Review Triage Log

## Design Notes

### Lead rulings (spec validation, 2026-12-09, unattended run; policy d15df50a7)
- **R-a refuse while seated, with the CLI words as written: kept** (veto U-114).
- **R-b split: applied by the lead.** `epics.md` now has Story 5.1b (the content guide AC, DW-177, DW-178, and DW-185 — the data API 1000-row page cap this plan found); the ledger entries are re-owned to it (veto U-115). Build no part of the content guide or the settle wait here.
- **R-c the Reset lock-scan test's three turn-takers, and R-e DW-120 resolved by refusing: kept** (veto U-116).
- **R-d replace mode deletes only season-prefixed generated product rows: kept** (veto U-117). A test must show kit and game rows untouched.
- **The `deferred:` row on the 1000-row page cap is filed as DW-185** (owner 5.1b); do not fix it here unless the reload's own reads hit it.


**Governing decisions:** AD-6 (`ReloadSeason`, the one loader), AD-4 (`ActivateSeason` is the one way to make a season active; prefixes), AD-7 (the play-through runs after a reload; it needs a matching snapshot), AD-5 (the reset target, the registry, `OCR-` rows), AD-10 (seat and queue over a reload), AD-12 (throwaway stacks; the content-session instance is never a build target), AD-15 (one installer), AD-17 (30 s activation; unchanged), AD-1 (REST deletes; the uid read under (c) as `KitTableCounts`), AD-19 (seconds are call timings). Conventions: Concurrency (turn before world), Output (installer lines only), Season load and kit check, Public text.

**Rulings for the lead (veto window, fully planned):**
- **R-a, AD-10 and CLI words:** a reload refuses while a player holds the seat. Nothing is cut off silently: the seat, its game and the queue are kept. Words: "The seat is held by a player, so the season <id> was not reloaded and nothing was changed. The player can give up the seat, or it ends after its idle time; then run the reload again." Queued places stay. No one is admitted during the reload, because the turn is held. The first gated request after it admits the head of the queue with a new game of the new content. Polls in between answer the queue view and wait up to 5 s for the turn. Alternative not built: an explicit `--end-seat` option.
- **R-b, split (an AC moved):** `docs/content-guide.md` (public text), DW-177 and DW-178 go to a sibling **Story 5.1b: The content guide and the reset's settle wait**, planned next, because the reload path alone fills one pass (Rule 5 tier-2). Proposed `epics.md` block under 5.1: "As the owner, I want a plain-words guide to the content files and the reload command, and a reset whose settle wait is logged when it runs out, So that I can write a season without reading code and a slow analysis is never hidden." AC: the content-guide Given/When/Then moved verbatim from 5.1, and the DW-177 and DW-178 bullets moved verbatim. The AD-17 settle-ceiling wording joins U-113 there.
- **R-c, a test-stated guarantee:** `Reset`'s lock scan changes from two turn takers to three (`Turn.Hold`). "Only `OcuRush.Engine.Turn` takes the turn" still holds.
- **R-d, stored data:** `ActivateSeason` in replace mode (called only by `ReloadContent`) deletes product rows: the generated rows of the active season and of the reloaded one, never kit or game rows, through the data API. Without `replace`, its refusals and their "needs ReloadSeason" words are as today.
- **R-e, DW-120 by refusal:** the epic allows "reset with the current registry, or refuse". A reset cannot put back a table that the old snapshot never kept, so the activation refuses after a played day, and proceeds at day 0 `ready`, where no game has changed the world since the last reset. Words: "The starting snapshot was taken for a reset registry that did not list <table> (<columns>), and a day has been played since the last reset, so that table cannot be put back. Nothing was changed. Install a fresh instance to activate the season."

**Decided in-stage:**
- The staged copy goes to `/tmp/ocurush-reload/content/` in the container and is written with `tar` as the container's user. Measured on `ocr-5-1-p1`: the files belong to `irisowner`. `docker cp` would write them as root, and the report then could not be written. The installed `content/` is left alone. The active season lives in `Season.Active`, and the reload's report stays next to the staged copy.
- `<container>` is any running container named or given by id. The script does not take a compose project name, because a content session's instance need not be a stack. `OCR_CONTENT_DIR` (default the repository's `content/`) lets the specs reload a changed copy. It is a tooling knob, not a product config value.
- The design path is chosen by the season id, the design JSON and the snapshot match, not by regenerating, so a scenes-only reload runs no generator. A dataset is deterministic for a design and the kit (AD-4).
- The unit classes call `ReloadContent`, without the play-through (43 s). The script and the two contract specs run `ReloadSeason` with it. That is a split by step, not a seam.
- The generated uids are read by SQL under (c), next to `KitTableCounts`, because the data API answers at most 1000 rows a page (measured; see `deferred`).
- The scratch output folders are `impl-5-1/`, `qa-5-1/` and `cr-5-1/`. The brief's `-5-0` names would mix this story's files with Story 5.0's.

**Ledger (Rule 17):** DW-54 → AC3 (the reset before the snapshot in `ActivateSeason`; the reload over a played game). DW-104 → AC7. DW-120 → AC6 (refusal, R-e). DW-177 and DW-178 → declined here and moved to Story 5.1b (R-b), with their scope as decided (U-109).

**Consumed-by (Rule 1/2):** `ReloadSeason` → `ci/content-reload.sh` (this story; the integration ACs are AC2 and AC3 on a real stack), Story 5.2 (coverage and the hard gate over the reload path), Epic 6 content sessions. **Consumes:** `Content.Loader`, `ActivateSeason`, `Reset`, `PlayThrough.Run`, `Seat`, `Turn`.

**Consumers of changed shared code (Rule 2):**
- `ActivateSeason`: `StepActivateSeason`, the tests `SeasonActivation`, `Reset`, `WarmUp` and `Installer`, and `ci/install-test.sh` (its `Season:` line is unchanged).
- `Reset.Precondition` and `PatchBack`: `RestoreTable` and every reset test.
- `StepNewGame`: `Run` and `install-test.sh`'s `Game:` line.
- `KitManifest`: `Kit.Verify`, `PrepareLoad`, `Loaders`, `ExpectedCounts` and the `Kit` tests.
- The report printer: `content-gate.sh`, `gate.sh content` and the amd64 workflow.
- `WriteContent`: `SeasonActivation`.

All of them run in Verification.

## Verification

Run from the repository root, the working directory the spawn prompt names. First check that `git rev-parse --show-toplevel` equals it.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`, and nothing that changes a remote or starts CI. Never read or write `_bmad-output/unattended`, never run `_bmad/scripts/unattended-inbox.sh`, and never read or grep `deferred-work.md`. Do not edit `epics.md` or the spine. Never `rm` a computed path (Rule 22). Read each document once (Rule 13).
- Every command runs in the foreground with `timeout: 600000`, one class, batch, spec or suite per call, and never two test-runner calls in one message. Each finishes in under 150 s. Never use `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once. Pass all of this, with the working directory, to every subagent.
- **Host guard:** before each `ci/stack.sh up`, time `docker ps`. If it takes more than 10 s, or an `up` times out, start nothing more and report it, with no retry. A `401` or "OAuth token revoked" from any call means stop and report.
- Anything that writes runs only on `ocr-5-1-*` stacks this run starts and removes, at most two at once, on 127.0.0.1. The dev slot `c50-rush-a` (`server` `ocurush-slot-a`, `namespace` `SC`) is read-only: never load, compile or run anything there. Compile checks go on an `ocr-5-1-*` stack. `ci/content-reload.sh` runs only against an `ocr-5-1-*` stack's container.
- 🔒 Never print a credential value, a seat token, an engine-log row's text, a capture's text, a failed assertion's text or a product error text. Print counts, booleans, codes and seconds only. When a test, gate, script or probe fails, send its output to a file under `/private/tmp/claude-501/s/052536197376/scratchpad/impl-5-1/` (QA: `qa-5-1/`, review: `cr-5-1/`), and print only names, line numbers and codes. The Playwright summary is `grep -E '^ +[0-9]+ (passed|failed|flaky|skipped)'`, and the failing titles are `grep -E '^ +[0-9]+\) '`. Pass this paragraph to any subagent.
- No test reaches `api.weather.gov`. Timing is asserted only against the gate's limits and the owner-fixed 30 s activation bound.

**Shared surfaces:** the stack's one seat and queue (every test takes and clears its own); the active season record, the `FX-` row, the snapshot and the run (every reload test restores the fixture from the installed folder, also when it fails); `/tmp/ocurush-reload/` in the container; the turn lock; `KitManifest`'s entries; the lock scan's taker count; `WriteContent`'s home; `content-gate.sh`'s output (`content-gate.test.sh`); the unit total (641 before; the new declared total is recorded); `playthrough.json`'s `engineHash`. Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (loop) `time docker ps`, then `bash ci/stack.sh up 5-1 e2e`. Rebuild it from the tree for class changes (`down`, then `up`).
- (loop) One spec per call: `OCR_E2E_STACK=ocr-5-1-e2e bash ci/e2e.sh <suite> <spec> > /private/tmp/claude-501/s/052536197376/scratchpad/impl-5-1/<name>.txt 2>&1; echo rc=$?`, with `contract contract/reload.spec.js`, `contract contract/reload-design.spec.js`, then the browser regression `e2e/frame.spec.js`, `e2e/motion.spec.js`, `e2e/phases.spec.js`, `e2e/seat.spec.js`, `e2e/season.spec.js`, `e2e/board-null.spec.js`, `e2e/tablet.spec.js`, `e2e/heartbeat.spec.js`. Expect all green. Record each reload's `Season:` seconds and play-through seconds.
- (once) Hermeticity: on a fresh `ocr-5-1-f2` built from the final tree, run `contract/reload.spec.js`, `contract/reload-design.spec.js` and `contract/contract.spec.js` in that order, then in reverse, one per call. All green. Remove `f2`.
- (once) Unit gate on a fresh `ocr-5-1-f1` (bring `e2e` down first if two stacks are up), one call per batch: `OCR_UNIT_STACK=ocr-5-1-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh > /private/tmp/claude-501/s/052536197376/scratchpad/impl-5-1/u-<n>.txt 2>&1; echo rc=$?`. Use exactly the batches, single classes and per-method runs of `spec-4-2-one-seat-a-queue-and-a-reset-between-players.md`'s `## Verification`, plus `SeasonReload` and `ReloadGuards` each alone. Expect the declared total (641 + this story's tests, recorded) to pass, with each class under 140 s. Then `bash ci/stack.sh down ocr-5-1-f1`.
- (once) Content gate on a fresh `ocr-5-1-cg` built from the final tree: `bash ci/content-gate.sh ocr-5-1-cg fixture-3day > /private/tmp/claude-501/s/052536197376/scratchpad/impl-5-1/content.txt 2>&1; echo rc=$?`, then `bash ci/gate.sh content` must give `PASS content`. Record the maxima against the targets (2 / 0.5 / 1 s) and the limits (4 / 1 / 2 s). Remove `cg`.
- (once, last, no `ocr-*` stack up) One call each: `bash tests/ci/content-reload.test.sh`, `bash tests/ci/content-gate.test.sh`, `bash tests/ci/web.test.sh`, `bash ci/gate.sh paths`, `bash ci/local-paths.sh`, then `bash ci/gate.sh shell`. Expect `rc=0` and `PASS`.
- Record one `mutation: <change> → <red test>` line per AC here. Examples:
  - With no reset before the take in `ActivateSeason`, AC3 goes red (`Take` refuses the game rows).
  - With no `Seat.Held` check, AC5 goes red.
  - With no signature check in `Precondition(1)`, AC6 goes red.
  - With `StepNewGame` calling `Reset.NewGame` again, AC7 goes red.
  - Leaving the faults unprinted turns AC1 red.
  - A design compare that always says "changed" turns AC2 red (`Season:` line present).
  - An exit 0 on a refused report turns AC8 red.

## Auto Run Result

Status: ready-for-dev
Blocking condition: none

Planned only (Halt after planning). Veto-window rulings R-a to R-e are marked under Design Notes for the lead. R-b splits the content guide, DW-177 and DW-178 into a sibling Story 5.1b, with proposed `epics.md` wording. The plan-stage probes ran on the throwaway `ocr-5-1-p1`, which was started and removed in this stage: data API names, the delete and reload of the `FX-` row, a 43.4 s play-through and tar staging as `irisowner`. No other instance was touched, and the dev slot was not used.
