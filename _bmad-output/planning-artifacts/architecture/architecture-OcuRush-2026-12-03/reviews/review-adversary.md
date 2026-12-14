# Adversarial review: ARCHITECTURE-SPINE.md (OcuRush, 2026-12-03)

Reviewer: independent adversary. Inputs: the spine, `docs/handoff/ocurush-bmad-handoff.md`, `docs/handoff/spike-findings.md`. No IRIS calls were made; platform behavior is taken from the spike's measurements.

## Verdict

The spine is strong on what the product must do and on the content/engine split, but it leaves the asynchronous decision path (the 5 s call, the 5 to 10 s status report, the close) and the run/day identity of in-flight work without one owner or one shape. Two builders who each obey every AD to the letter will produce a decision lifecycle in which `confirmed` is never set, a reset that is undone by a late scene process, and a second game that reuses the first game's uids. Those three would bite in the first engine epic. The rest are contract gaps (scene selection, state JSON, the weather writer, season.json readers) that cost a story of rework each.

Holes are ranked by how likely and how costly they are. Each one names the two units that clash, how both obey the spine, what goes wrong, and the proposed AD text.

---

## H1. Nobody can set `confirmed`, and `error` breaks "forward only" (AD-3, AD-9)

**Units:** Production `DecisionOperation` (epic: day engine) against Engine/Api state read (epic: day engine or page).

**How both obey the spine:**

- AD-3: "The issue's later close sets `confirmed`." It does not say who observes the close. The operation's `completeissueworkflow` returns at 5.0 s; the spike measured the close at 5.2 s and sometimes 10.1 s, so the close lands after the operation has already returned.
- AD-3 also says: "While a decision is `pending` or `applied`, reads of that issue come from the engine's issue cache, never from the product." The state builder obeys it, so it never reads the issue while the decision is `applied`, so it never sees the close, so the decision never leaves `applied`. The operation builder thinks the state read will notice the close. Result: `confirmed` is never set, and the "quiet indicator" of AD-9 never appears.
- "Workflow action error" (raised by the scene process's `WorkflowActionStatus` call, 5 to 10 s after the resume) arrives after `applied`. One builder maps it to Decision `error` (AD-3 allows `→ error`). The repair story then wants to move it to `confirmed`, which is backwards under "status moves only forward". A second builder keeps it `applied` and records the error elsewhere. Both are legal.
- AD-3: "An issue left in `workflow action error` is repaired ... before the next advance." The next advance is allowed once every scene is `applied`, which can be 0.2 s after the click, before the error can exist (5 to 10 s later). The check passes on a clean slate and the error surfaces in the middle of the next day.

**Proposed AD-3 replacement for the status sentences:**

> A `Decision` has two status fields. `status` (the game's): `pending` → `applied`, or → `failed` (the effects could not be applied); only the scene process sets `applied` or `failed`. `productStatus` (the product's): `awaiting` → `confirmed`, or `awaiting` → `actionError` → `repaired`; only `OcuRush.Production.DecisionOperation` and the engine's repair step set it. After `completeissueworkflow` returns, the operation reads the issue through the gateway every 0.5 s until it is `closed` (→ `confirmed`) or in `workflow action error` (→ `actionError`), for at most 20 s, and records a timeout as `actionError`. No other code reads that issue from the product until `productStatus` is final. The next advance requires every scene's `status` = `applied`; before it raises anything, the day step repairs every `actionError` of earlier days (→ `repaired`) and does not wait for `awaiting` ones. The page shows `productStatus` as the quiet indicator.

---

## H2. A late scene process or queued decision writes into the next game (AD-3, AD-5, AD-10)

**Units:** Engine `Reset` (epic: replay and seat) against Production `SceneProcess` / `DecisionOperation` (epic: day engine). Also the seat's idle expiry (AD-10) against a pending decision.

**How both obey the spine:** a player clicks a choice and leaves, or the seat expires 1 s after the click. The Api has queued a request to `OcuRush Decisions Out` (AD-3). The reset (AD-5) deletes issues, tasks and waiting scene processes, and clears the store, all under the engine lock. But:

- the Decisions Out message is already in the operation's queue (or mid-call for 5 s); the reset list in AD-5 does not mention the operation's queue;
- a scene process that already resumed is inside `WorkflowActionStatus` for 5 to 10 s, or is waiting for the engine lock to apply effects. When the reset releases the lock, it takes it and applies the old option's effects to the fresh world, writes a ledger row, and stores a Decision that the new game's state shows. The engine lock (Consistency Conventions) serializes the two but does not stop the second.

Reset takes 0.09 to 0.28 s; the in-flight work lives 5 to 10 s. This happens every time a seat expires or a player clicks "New game" right after a choice, which is the normal demo flow.

**Proposed new rule in AD-5 (and referenced from AD-3 and AD-10):**

> Every asynchronous unit of work carries the run number it was started for: the analysis context of a scene, every request to `OcuRush Decisions Out`, every effect application and every gateway call log entry. Under the engine lock, an effect application or status change whose run is not the current run is refused, logged and dropped, and changes nothing. Reset (1) sets the game to `resetting`, so the Api answers `409 reset-in-progress` to mutating calls; (2) purges the queues of `OcuRush Decisions Out` and `OcuRush Scene`; (3) aborts the waiting scene processes; (4) then deletes and restores as listed. A test makes a choice, resets within 100 ms, waits 15 s and checks the starting fingerprint.

---

## H3. The run number lives in the store that reset clears (AD-5)

**Units:** Engine `Reset` (clears "the engine's store, ledger and score") against Engine new game / uid builder (`OCR-<run>-...`).

**How both obey the spine:** the natural home for the run number is `OcuRush.Store.Game`. AD-5 says reset "clears the engine's store", and "New game = reset, then day 0". A builder who kills the `Store` extents also resets the run counter to 1, so every game is run 1, and every event uid is `OCR-1-D1-supplier-1` again. That is exactly the replay AD-5 exists to prevent: the spike says every run must give event records new ids because of the product's one-issue-per-KPI-and-record rule. The fingerprint test still passes, because the fingerprint does not include the run.

**Proposed addition to AD-5:**

> The run number is kept in `^OcuRush.Run`, outside `OcuRush.Store.*` and outside the snapshot; it only ever increases, and new game increments it before day 0. Reset never touches it. The replay test plays two games in a row and checks that the second game's first event raises its issue.

---

## H4. Pool sizes against scenes per day: Decisions Out is serial and 5 s per call (AD-2, AD-3, AD-15)

**Units:** Install (production settings: "scene process pool 3") against Season content (scenes per day) and Production `DecisionOperation`.

**How both obey the spine:**

- AD-15 sets only the scene process pool. A business operation's pool defaults to 1, so `OcuRush Decisions Out` runs one `completeissueworkflow` at a time, 5.0 s each.
- The season design in the spike calls for "two to four late trucks a day" plus an expiry lot each day plus humidity: 4 to 6 scenes in a day. Nothing in AD-4 or AD-6 caps scenes per day.
- A player who answers five scenes in 15 s gets the fifth `applied` 25 s after the click (the first four calls queue ahead). AD-3's whole point (no five-second wait) is lost, and the next day is blocked behind it.
- Each resumed scene process then blocks a job 5 to 10 s in `WorkflowActionStatus` (spike fact 2). With 4 to 6 resumes in quick succession, a pool of 3 delays the later resumes, and the next day's analyses compete for the same 3 jobs. The spike measured pool sizing with one scene per day.

**Proposed rule (AD-2 or AD-15):**

> The season's game rules include `maxScenesPerDay` (the loader refuses a season whose design can produce more on any day). The installer sets the pool of `OcuRush Decisions Out` and of `OcuRush Scene` to `maxScenesPerDay + 1` (at least 3) across all shipped seasons. A timing test on the throwaway stack answers every scene of the busiest day within 3 s and checks that every decision is `applied` within 2 s of its click.

---

## H5. Who decides which content scene an event becomes, and how many scenes a day has (AD-2, AD-4, AD-6, AD-7)

**Units:** Engine detectors / day step (writes `RushEvent` rows) against Engine composer in the scene process (picks content); and the PlayThrough's reachability report.

**How both obey the spine:** AD-2 says detectors produce event records and a KPI raises the issue; AD-6 says scenes are content files with ids. No AD says how a raised issue is matched to a content scene. Builder A has the detector pick the scene id and write it into `RushEvent.payload`; builder B has the composer pick a scene from event kind plus content conditions at compose time. The two schemas for `scenes/<id>.json` differ (B needs a trigger/condition block, A needs the design to name scenes per day), and the PlayThrough cannot compute "every scene that can occur" (AD-7) without knowing which one.

The same gap breaks the day gate: "The next day may start once every scene of the current day is `applied`." The set of scenes of a day is either the `RushEvent`/`HumidityReading` rows the engine wrote, or the issues the product actually raised. If a KPI threshold or the one-issue rule suppresses one issue, the first definition blocks the game forever; the second silently drops an event. `sceneId` in `POST /scenes/<sceneId>/choice` is likewise undefined (content id, issue uid, event uid or store row id); the same content scene can occur twice in one day.

**Proposed AD (new AD-16, "A day's scenes"):**

> The day step decides the day's scenes: for each event it writes, it chooses the content scene by the scene's `trigger` (event kind plus conditions over the event's payload, defined in the schema) and records a `OcuRush.Store.Scene` row with `sceneId` = the event's uid, the content scene id and the run. The scene process looks the scene up by the issue's record uid and never chooses content. A scene whose issue has not reached `workflow` within 10 s of the raise is marked `failed` with a plain message and does not block the day. The day gate counts the day's `Store.Scene` rows that are not `failed`. The PlayThrough's reachability uses the same `trigger` evaluation, called from one engine method.

---

## H6. Two writers of `HumidityReading`: the weather service on a clock, or the day step on advance (AD-2, AD-4, AD-5, AD-14)

**Units:** Production `WeatherService` (task 3) against Engine day step.

**How both obey the spine:** AD-14 says the business service "fetches ... stores `HumidityReading` rows ... and a KPI raises the issue". A business service normally runs on its adapter's call interval, in real time. AD-2 says the day step raises on demand and "never waits for the product's minute task"; AD-4 puts "the weather sample per day" in `season.json`; AD-5 says every row the game inserts has a uid `OCR-<run>-D<day>-humidity-<seq>`, and the Dates convention says business dates are game dates.

Builder A writes a timer-driven service: rows appear at real times between advances, raise issues mid-day (or after the player has advanced), carry no game day, and survive or miss the reset depending on whether the service read the run from the store. Builder B has the day step write readings itself and leaves the service as a fetcher, which contradicts "the service stores the rows". Both readings of the spine are defensible.

**Proposed addition to AD-14 (task 3):**

> `OcuRush Weather` has no polling: the day step calls it synchronously through the production (`Ens.Director.CreateBusinessService`) once per advance, passing run, game day and mode (`live` or the day's recorded sample from `season.json`). The service writes that day's `HumidityReading` rows with the run's uids and the game date, plus the real fetch time and source as provenance, before the day step raises. A failed live fetch falls back to the recorded sample and says so in the scene's `real` block.

---

## H7. The advance transaction contains REST calls run by another process (AD-1e, AD-2, Concurrency)

**Units:** Engine day step (world writes in one transaction with engine state, AD-1e) against Product gateway (raise and analyze over loopback REST, AD-1) and the scene process composer.

**How both obey the spine:** AD-1(e) wants the day's world writes to commit in one transaction with the engine's state; AD-2 wants the same advance to sync cubes, raise and analyze, which AD-1 sends over HTTP to another IRIS process. Builder A wraps the whole advance in `TSTART ... TCOMMIT` under the engine lock: the raise runs in another job against rows that are not committed, and a failure after the raise rolls back the rows while the product's issues stay. Builder B commits first and raises after, with no record that the raise is still owed, so a crash leaves a day with events and no issues. Separately, if the advance holds the engine lock until the scenes are composed (to return them in the `POST advance` reply) and the composer takes the same lock to write `Store.Scene`, the advance times out.

**Proposed rule (extend AD-2 and the Concurrency row):**

> An advance has two phases. Phase 1, under the engine lock and in one transaction: world writes, event rows, `Store.Scene` rows, day status `raising`. Phase 2, after the commit, outside the transaction: cube sync, raise, analyze; then day status `open`. Phase 2 is idempotent and the next mutating call reruns it if the day is still `raising`. `POST advance` answers `202` after phase 2; the page polls state until every scene is ready. The composer and the scene process never take the engine lock except to apply effects.

---

## H8. Two readers of `season.json`: the loader and the Python generator (AD-4, AD-6)

**Units:** Season `Generator` (Embedded Python, standard library) against Content `Loader`.

**How both obey the spine:** AD-6 says the loader is "the only code that reads content files"; AD-4 says the generator reads "the season's design" from `season.json` and runs in Python. The easy Python path is `json.load(open(".../season.json"))`, which skips the loader's unknown-field refusal and its checks; a content session then adds a design field the generator reads and the schema does not know, or the schema renames one and the generator silently uses its default. The output still reproduces byte for byte, so AD-4's test passes.

**Proposed addition to AD-4:**

> The generator takes the design as a JSON string produced by `OcuRush.Content.Loader` from the accepted season (its `design` object only) and never opens a content file. The design schema is part of `OcuRush.Content.*`. A test changes one design field through the loader and checks the generated files change.

Related: AD-7's play-through "plays a loaded season ... on the instance it is run against", but the world data belongs to the active season (AD-4). Playing `fixture-3day`'s scenes on `rush-week`'s dataset passes or fails for the wrong reasons. Add to AD-7: "The play-through refuses unless the season it plays is the active season and its dataset's fingerprint matches the snapshot; `ci/content-gate.sh <stack> <season>` first calls the installer's one `ActivateSeason(id)` step (regenerate, reload, snapshot)."

---

## H9. The state JSON has no written contract (AD-8, AD-9)

**Units:** Api `Game` (epic: day engine) against `web/` page (epic: page), built weeks apart by different agents.

**How both obey the spine:** AD-9 says `GET /ocurush/api/state` is "the whole truth for the current screen"; AD-8 lists what the `real` block holds; Consistency fixes camelCase and money as numbers. Nothing fixes the screen/phase names, the scene and option fields, the decision statuses, the queue view for a non-seated visitor, or the end-of-season result. The page builder will invent `phase: "scene"` while the Api returns `screen: "choose"`; the e2e tests then test whichever one the page agent wrote.

**Proposed Consistency row and AD-9 sentence:**

> The state reply is defined by one JSON Schema, `web/contract/state.schema.json`, written in the first Api story and changed only together with the Api and the page. It names the phases (`queue`, `dayStart`, `scenes`, `outcome`, `seasonEnd`, `resetting`), the scene view with its `real` block, and both decision status fields (H1). An Api unit test validates every reply against it, and the page's tests run against fixtures that validate against it.

---

## H10. Smaller gaps worth one line each

| # | Pair | Gap | Proposed fix |
| --- | --- | --- | --- |
| a | Source load (`LoadDir` with compile, Docker and IPM) against installer step "compile the cubes" | Cube classes over custom objects fail to compile before the objects exist (spike fact 6, `ERROR #5373`); any whole-tree compile hits it, not only IPM | AD-15: cube classes over custom objects live in `src/OcuRush/BI/Late/` (or are generated), are excluded from the source load, and are loaded and compiled only by the installer's cube step |
| b | Installer under Docker against installer under IPM | Where `content/` and `web/` are on disk differs; one builder hard-codes the repo mount path | AD-15: `Installer.Run(root)` takes the folder holding `content/` and `web/`, stores it in `OcuRush.Engine.Config`, and no class builds a path any other way |
| c | Gateway SQL world writes against `ResetRegistry` | A generic `ExecSQL` in the gateway lets an effect verb touch a table outside the registry and AD-5's "same story" rule is unenforceable | AD-1/AD-5: the gateway exposes one typed method per world write, each declaring its table and columns; a unit test checks every declaration is in the registry |
| d | Gateway call log against the `real` block (AD-8) | Cube sync and raise run once per day and per KPI in the Api job, not per scene in the scene process; "the documented calls the engine made for that scene" has no correlation key | AD-8: the gateway records every call with run, day and, when known, the event uid; the `real` block shows the day's raise calls plus the scene's own |
| e | Seat idle timeout (AD-10) against page polling (AD-9) | Builder A counts any token-bearing request as activity, so an open idle tab holds the seat forever; builder B counts only mutating calls, so a player reading a scene for 3 minutes loses the seat | AD-10: activity is any token-bearing request; the page sends none while hidden and stops polling once nothing is pending; the timeout runs from the last activity |
| f | Task 2 `asOf` default (AD-14) against the packing function | Without `asOf`, one builder uses the real date (judges in late December), another the current game date or the kit's day 0 | AD-14: default `asOf` is the current game date, or day 0's date when no game is running; the README's `curl` line passes `asOf` explicitly |
| g | `POST choice` retry against "a second answers `409`" | A page that retries after a network timeout shows an error for the choice the server already took | AD-3: the same option posted again with the same token answers `202` with the existing decision; only a different option answers `409` |

---

## What is solid

The gateway rule with its named exceptions (AD-1), the per-run uid plus registry reset (AD-5, once H3 is fixed), the closed vocabularies and one loader (AD-6), the throwaway-stack gate (AD-12) and the single installer order (AD-15) are clear enough that two builders would land on the same thing. The paradigm and dependency arrows are coherent.
