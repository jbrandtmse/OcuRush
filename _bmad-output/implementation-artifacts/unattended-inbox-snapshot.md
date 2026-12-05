# Unattended inbox -- run 20261203T0847Z-1-9

Answer an item with `bash _bmad/scripts/unattended-inbox.sh <this directory> answer U-<n> "<answer>" --by owner`, or run `/epic-cycle --review`. This file is generated: a hand edit is saved aside and never applied.

## Veto window

### U-8 | veto | Story 1.3 | 2026-12-03T16:34:12Z
question: Credential read under the player role (AD-13, owner condition U-2): a privileged routine application OcuRushCredentialRead lists only the gateway's routine and adds a role OcuRushCredentialRead holding only credential-store read (expected %Ens_Credentials:R, measured in implement) for the one read; OcuRushPlayer stays unchanged. A test-only web app /ocurush-test-probe exists on throwaway stacks only.
options: keep | reverse (a production business operation using its Credentials setting instead, after Epic 2's hosts exist)
recommendation: keep: it is option 1 of the owner's condition, the narrowest grant, and measured before it ships
blocks: nothing yet; removing it changes the gateway's ServiceCredential method and one installer step
answer: (none yet -- answer with the script or --review)

### U-9 | veto | Story 1.3 | 2026-12-03T16:40:42Z
question: Measured in implement: credential passwords live in the scsecondary database, so the one-read elevation role OcuRushCredentialRead must hold %DB_SCSECONDARY:R (read on the database holding every interoperability credential password), not %Ens_Credentials:R. It is held only inside the gateway's privileged routine for that one read (New $ROLES); OcuRushPlayer gains nothing. Supersedes the 'expected %Ens_Credentials:R' in U-8.
options: keep | reverse (mechanism B: a production business operation with a Credentials setting, once Epic 2's hosts exist; or keep the password out of the credential store)
recommendation: keep: it is your U-2 option 1 as written, the narrowest resource that works (measured: %Ens_Credentials:R alone returns an empty password)
blocks: nothing yet; reversing changes the role step and ServiceCredential
answer: (none yet -- answer with the script or --review)

### U-10 | veto | Story 1.6 | 2026-12-03T19:03:22Z
question: Record shapes of the create-only custom objects (DW-4, DW-5): every object has uid plus required run, day, gameDate; all else optional; no Boolean/DateTime (ISO strings ending Z); payload String(32000) JSON. RushEvent: kind, payload. RushLedger: sceneId, optionId, verb, account, amount, units, payload. HumidityReading: ONE row per run and game day (peakHumidity, peakAt, fetchedAt, mode, source, hourly series in payload), because the product raises one issue per record. A rerun adds newly listed attributes (the product allows add, never change or remove). AD-2/AD-14 'rows' wording left as is.
options: keep | reverse (B: hourly HumidityReading rows with a peak flag; C: payload-only objects; or name other attributes) — must be decided before the first install that creates them ships
recommendation: keep: smallest shape that gives the KPIs, board and dashboard fields to filter and sum, and one humidity issue per day as story 3.3 expects
blocks: Reversal is cheap only until an image with these objects is installed anywhere (objects cannot be deleted); after that, only additions
answer: (none yet -- answer with the script or --review)

### U-13 | veto | Epic 2 | 2026-12-03T20:53:06Z
question: Readiness re-check at Epic 2's start: CONCERNS. (1) Story 2.4 relies on the documented kpiissues call, which 1.6 measured answering 500 over a custom-object cube (DW-41); an in-process raise needs an AD-1 letter (your question in U-12). (2) DW-29 routed to Story 2.2: a loaded season will make the installer's kit check read 'partial' and stop repeat installs. (3) OcuRush.Product.Gateway is 1,359 lines; the retro proposes splitting it before 2.4 (Story 2.0 will plan it). Continuing.
options: keep (continue Epic 2) | reverse (hold Epic 2 until you decide U-12)
recommendation: keep: 2.0 to 2.3 do not depend on the kpiissues call
blocks: Story 2.4 if U-12 stays unanswered
answer: (none yet -- answer with the script or --review)

### U-14 | veto | Stories 8.1, 8.2 | 2026-12-03T20:53:51Z
question: From Epic 1's retrospective, two acceptance bullets added to Epic 8's not-yet-planned stories: 8.1 (DW-45: installer checks namespace SC, stops if UnknownUser holds %All, reads the web port, reports OcuRush classes no longer under src/) and 8.2 (DW-46: leave src/OcuRush/Test out of the local and demo images; check PROFILE in the Dockerfile).
options: keep | reverse (drop either bullet; the ledger entry becomes wontfix-accepted)
recommendation: keep: both harden the shipped images and install, inside the release
blocks: nothing now
answer: (none yet -- answer with the script or --review)

### U-15 | veto | Story 2.0 | 2026-12-03T21:07:18Z
question: Gateway split: six concern classes under OcuRush.Product extend Gateway and so inherit its private ServiceCredential (more classes can reach the one credential read). The grant is unchanged: OcuRushCredentialRead lists only Gateway's routine, role and New $ROLES as before. Implement must measure that a REST call through a subclass under the player probe still elevates and drops the role.
options: keep | reverse (a base class without the credential read for Dataset, Cubes, Production, Security; ServiceUser by multiple inheritance)
recommendation: keep: same package, same grant, one measured check added
blocks: nothing now
answer: (none yet -- answer with the script or --review)

### U-16 | veto | Story 2.1 | 2026-12-03T22:33:27Z
question: Content format and fixture text: (1) the content file shapes (season.json, scenes/*.json, art-ids.json) and the first closed vocabulary (kinds, moods, conditions, slots, verbs, parameter types), written into the spine's Content files row; (2) the three-day fixture's player-facing text (season title, day labels, two expiry scenes' situation, stakes, recommendation, labels, outcomes), original, minimal, US English.
options: keep | reverse (name the shape or wording to change)
recommendation: keep: every later story builds on the format; the fixture is test content, not the shipped season
blocks: a format change later is an engine story plus fixture edits
answer: (none yet -- answer with the script or --review)

### U-17 | veto | Story 2.2 | 2026-12-04T00:25:54Z
question: Season activation plan: (1) stored formats: design.forecasts schema (one fixture forecast, PROD001 week of 2027-02-01), the ^OcuRush.Season global for the active season, the generated dataset's folder layout; (2) AC moves inside the release: 2.2's KPI-definition step to 2.4 (expiry) and 3.1 (task 1), its starting snapshot to 2.3, its day-0 on-time-share check to 3.1 (DW-2); (3) a bullet on 6.1: local and demo profiles switch to rush-week there, fixture-3day until then; (4) two new 'Season:' install output lines. AD-4/AD-15 are not amended: the measured loader and kit-check facts went into a spine Conventions row.
options: keep | reverse (name the move, format or line to undo)
recommendation: keep: each moved part lands with what it needs (registry in 2.3, KPIs in 2.4/3.1); the formats are the smallest that work
blocks: small: epics bullets and a format field
answer: (none yet -- answer with the script or --review)

### U-18 | veto | Story 2.3 | 2026-12-04T02:09:45Z
question: New game and reset plan: (1) stored formats: ^OcuRush.Run, the ^OcuRush.Snapshot layout, the one-row OcuRush.Store.Game, the reset registry's XData shape and the AD-1 (e) declaration grammar; (2) AC moves inside Epic 2: reset's deletion of issues/analyses/options and the POST /ocurush/api/game route with 409 reset-in-progress go to 2.4, the queue purge, scene-process abort and workflow-task deletion to 2.5 (each where its artifact first exists); the task-1 KPI in the reset fingerprint to 3.1; (3) three install lines ('Snapshot: taken ...', 'Snapshot: ... already taken', 'Game: new game, run <n>, day 0 (<date>) in <s> s'). Reset uses documented REST (no new AD-1 letter); a 1 s timing risk is ledgered to 2.7 (DW-52).
options: keep | reverse (name the move or format to undo)
recommendation: keep: nothing in 2.3 creates issues, tasks or queued messages, so those parts cannot be tested before 2.4/2.5
blocks: epics bullets
answer: (none yet -- answer with the script or --review)

### U-20 | veto | Story 2.4b | 2026-12-04T06:45:56Z
question: World step and calendar rules (DW-1, DW-9), chosen from the kit data: day d covers every date after day d-1 up to d (the first advance covers Sat-Mon, Dec 12-14); a Shipped truck lands on the first game day on or after its ETA (overdue at day 0 lands day 1); each day's arrivals of a part become one new OCR- stock lot; shelf life copied from the part's latest-expiring kit lot; packing need = daily demand x BOM quantity over the covered dates, taken from good lots (stock, expiry > date + 21 days) earliest expiry first; shortfall reported, not stored; late sales orders recorded as a rule only (kit count 107 at day 0); only the stock table is written. Also ruled: the step's product reads go through the documented REST API before the world lock, not in-process (AD-1 complied with, not extended).
options: keep | reverse (name the rule to change)
recommendation: keep: the simplest rules the kit supports, no invented numbers
blocks: re-plan of 2.4b's rules
answer: (none yet -- answer with the script or --review)

### U-21 | veto | Story 2.4c | 2026-12-04T09:08:32Z
question: The advance: (1) stored formats: a new OcuRush.Store.Scene class, Store.Game.Status gaining raising and open, the expiry RushEvent payload shape; (2) public text: the failed-scene message and five refusal messages; (3) AD-19 reading, no amendment: the 10 s scene-failure timeout is measured on the elapsed-time counter as call timing.
options: keep | reverse (name the format, message or reading to change)
recommendation: keep: smallest formats the two-phase advance needs; messages plain
blocks: small
answer: (none yet -- answer with the script or --review)

### U-22 | veto | Story 2.4d | 2026-12-04T11:38:11Z
question: Player routes (DW-39): a new role and privileged routine application OcuRushEngine grant a player request, for that one call only, %DB_SC:RW plus a listed set of SQL privileges (cube event log, class dictionary, the OcuRush_Store schema, IssueAnalysis and Issue reads, insert/column update on ProductInventory, insert on RushEvent), no credential access; OcuRushPlayer stays %DB_SC:R with no standing write access. Also: a second lock ^OcuRush.Lock(turn) serializing player requests (taken before the world lock, may be held across REST); POST /game served even while a reset is stuck (AD-5: new game is the reset); new public texts (busy, being reset, allowlist refusal) and docs/api.md. Recorded as a spine Conventions row, not an AD text change.
options: keep | reverse (P2 widen OcuRushPlayer, or P3 a production host)
recommendation: keep: per-call grant, the same pattern you approved for the credential read; measured end to end
blocks: role and application step, Turn wrapper
answer: (none yet -- answer with the script or --review)

### U-23 | veto | Story 2.5 | 2026-12-04T13:59:09Z
question: The scene process: (1) privileges: the per-call OcuRushEngine role gains the resource %Ens_Queues:W and SQL SELECT on Ens.BusinessProcess, EnsLib_Workflow.TaskResponse, EnsLib_Workflow.Worklist and Ens.MessageHeader (reset's queue purge and counts, and the product's analysis stamp, which silently marks an analysis failed without the MessageHeader grant); OcuRushPlayer unchanged; (2) stored data: Store.Scene gains View (the composed scene) and a ready status; (3) public figure formats: 1,804, $7,667.24, January 3, 2027. Also ruled: Story 2.5 split into 2.5 (scene process, reset cleanup, DW-44, DW-73) and 2.5b (GET /state and its contract).
options: keep | reverse (name the grant, format or text)
recommendation: keep: each grant measured as needed; per-call only
blocks: role grant list, a property
answer: (none yet -- answer with the script or --review)

### U-25 | veto | Story 2.5b | 2026-12-04T16:36:14Z
question: GET /ocurush/api/state: (1) public text in docs/api.md incl. a new '409 no-game' message 'There is no game yet.'; (2) the published state keys beyond AD-9's list: status, message, the parts of text, real.kpi, real.calls, real.dayCalls (once published, keys can be added but not renamed or removed). The route settles scenes through Turn with no new grant.
options: keep | reverse (name the key or text)
recommendation: keep: keys carry what AD-8's real block promises
blocks: contract file and docs
answer: (none yet -- answer with the script or --review)

### U-26 | veto | Story 2.6 | 2026-12-04T18:50:18Z
question: Choices: (1) stored data: Store.Decision (with a Sent flag), Store.IssueCache, the message class Production.ChoiceRequest; (2) two production items: OcuRush Entry with a polling inbound adapter over unsent decisions, and OcuRush Choice (pool at least 3), plus the changed Production: install line; (3) public API in docs/api.md: POST /ocurush/api/scenes/<sceneId>/choice with its JSON body, a 202 reply, errors 400 bad-request, 400 no-such-option, 404 not-found, 409 not-ready, 409 choice-made, decision.option, the issue-cache sentence, and a note that a new game waits after a choice. Also ruled: Story 2.6 split into 2.6/2.6b/2.6c; AD-1 not extended with a letter (k) for Ens.Director.CreateBusinessService — the polling adapter complies instead (costs up to one poll interval of confirmation latency and an always-polling job).
options: keep | reverse (an AD-1 letter (k) amendment instead of the polling adapter — your call, it is a re-architecture the run cannot make; or name a format/text)
recommendation: keep: complies with AD-1 as written; the 202 stays immediate
blocks: Entry host adapter, a flag, docs
answer: (none yet -- answer with the script or --review)

### U-27 | veto | Story 2.6 | 2026-12-04T19:06:24Z
question: Public text after the re-plan: the choice route's description in docs/api.md reads 'The choice is recorded at once and sent to the product within a fraction of a second; the answer does not wait for the product.' (the poll sends 0.1 to 97 ms after the answer, measured).
options: keep | reverse (give the wording)
recommendation: keep: it says what the route now does
blocks: one sentence
answer: (none yet -- answer with the script or --review)

### U-30 | veto | Story 2.6b | 2026-12-04T22:32:57Z
question: Carrying out a choice: (1) ledger rows: every effect verb writes a stock line (units -n, amount -cost) and sell-lot also a sales line (+revenue); uid <sceneId>-L<n>; payload lot, item, share, price; (2) a new scene status 'applied'; (3) docs/api.md wording for applied, the outcome, the phases, day-in-play and the choice route. Measured: click to applied in 67-161 ms warm (0.5 s target met).
options: keep | reverse (one ledger line per effect, or name the wording)
recommendation: keep: two lines let the board show stock and sales apart
blocks: ledger writer and docs
answer: (none yet -- answer with the script or --review)

### U-31 | veto | Story 2.6b | 2026-12-05T00:11:52Z
question: docs/api.md public text beyond U-30: the not-ready row now says 'the scene is neither ready nor applied' (an applied scene answers 202 for the same option or 409 choice-made); kept two measured-true sentences reworded in review: POST /game may wait 'sometimes 10' s after a keep choice (6 of 6 answered 200, one after 10.28 s), and a repeated choice answers the decision 'as it then stands'.
options: keep | reverse (name the wording)
recommendation: keep: each sentence matches measured behavior
blocks: docs/api.md lines 10, 12, 40
answer: (none yet -- answer with the script or --review)

### U-32 | veto | Story 2.6c | 2026-12-05T00:46:08Z
question: (1) Split: DW-10 (15 s pending->failed, choosing again) moves to new sibling Story 2.6d (2.6 becomes 4 stories, limit 6). (2) docs/api.md: four passages for 2.6c (advance repairs earlier actionError choices; productStatus awaiting/confirmed/actionError/repaired; cached issue while awaiting/actionError). (3) 'workflow action error' left unrepaired (DW-88): a re-report there blocks 25 s and fails; closing it needs a new analysis or a PATCH, which AD-3's repair wording does not cover. (4) 2.6d semantics: a pending decision reads failed after 15 s; any option then answers 202 and replaces it.
options: keep | reverse (no split / name the wording / repair by PATCH)
recommendation: keep: smaller stories; texts measured; no AD amendment
blocks: epics.md, docs/api.md, 2.6c/2.6d specs
answer: (none yet -- answer with the script or --review)

### U-33 | veto | Story 2.6c | 2026-12-05T01:53:07Z
question: docs/api.md productStatus: U-32's ruled sentence said actionError follows only a 20 s wait; the code also sets it at once when the product marks the workflow action an error. Reworded to: 'actionError when the product marks the issue's workflow action as an error, or still has not closed it 20 seconds after it completed the choice's workflow'.
options: keep | reverse (name the wording)
recommendation: keep: text claims only what the product does
blocks: docs/api.md productStatus
answer: (none yet -- answer with the script or --review)

### U-34 | veto | Story 2.6c | 2026-12-05T02:45:03Z
question: (1) docs/api.md: the advance's repair (l.11) now says what the code does: a choice whose issue the product has closed since reads repaired; one still waiting for its workflow action is reported again; an issue in workflow action error is left as it is. 'repaired' (l.82) also covers 'found the issue closed'. (2) AD-1 (f) wording names both callers of WorkflowActionStatus: the scene process and the advance's repair that AD-3 requires (same method, no new letter, no new grant).
options: keep | reverse (name the wording / remove the repair's re-report)
recommendation: keep: text matches the code; AD-3's repair needs the call
blocks: docs/api.md l.11, l.82; spine AD-1 (f)
answer: (none yet -- answer with the script or --review)

### U-35 | veto | Story 2.6d | 2026-12-05T05:08:51Z
question: AD-3 says no other code reads an unconfirmed issue from the product. On a re-choice, the new analysis re-runs the scene process, whose own lookup lists the issue. Ruled by-design with an AD-3 clause naming that one exception (a list read never waits on the product); changing the lookup would race the advance's MarkOpen.
options: keep | reverse (forbid the read and redesign the re-run)
recommendation: keep: the read cannot block; the alternative adds a race
blocks: spine AD-3; SceneProcess.OnRequest
answer: (none yet -- answer with the script or --review)

### U-36 | veto | Epic 2 decision sheet: DW-99 | 2026-12-05T08:23:50Z
question: AD-1 scope: ci/content-gate.sh prints the production event log (SQL on Ens_Util.Log) when the first game or advance fails, outside OcuRush.Product.*. Ruled: AD-1 binds OcuRush's ObjectScript classes, tests included; a ci/ script may read product tables read-only to print diagnostics from a throwaway or CI stack (AD-1 clause added). Measured: the capture prints no secret.
options: keep | reverse (drop the event-log capture)
recommendation: keep: the capture is what diagnoses DW-97 if it recurs
blocks: spine AD-1; ci/content-gate.sh
answer: (none yet -- answer with the script or --review)

### U-37 | veto | Epic 2 decision sheet: DW-68 | 2026-12-05T08:23:50Z
question: AD-5 says a stale or refused request is 'refused, logged', but OcuRush.Engine.Log (Conventions Output, AD-18) is built by no story before 8.2, so six refusal paths are silent and an intermittent advance 500 (DW-97) could not be diagnosed. Ruled: build OcuRush.Engine.Log in Epic 3's Story 3.0 and route every AD-5 refusal and any unexpected route error through it; its stored format is planned there (a veto item at that plan).
options: keep | reverse (wait for 8.2)
recommendation: keep: five occurrences in Epic 2; diagnosis needs it now
blocks: Story 3.0 scope; Engine.Log
answer: (none yet -- answer with the script or --review)

## Held merges

### U-39 | held-merge | Epic 2 | 2026-12-05T08:39:31Z
question: Epic 2 is ready to merge into feature/OCR_OcuRush_Build (15 stories done, burn-down and decision sheet recorded, retro accepted-with-open-items, amd64 proof green at 719214b), but 24 veto items are open and the policy holds merges at veto_open_max=20 until the owner reviews them (--review, or answers relayed by the Contest Planner).
options: merge now (review the open veto items: keep or reverse each) | hold
recommendation: merge now: every open veto is a measured, reversible ruling; most are wording and test-shape calls
blocks: Epic 3 start
answer: (none yet -- answer with the script or --review)

## Retrospectives to review

### U-38 | retro | Epic 2 | 2026-12-05T08:39:31Z
question: Retrospective: accepted-with-open-items; 30 findings; 10 new action items (Story 3.0: Engine.Log per U-37, DW-96, every scene reaches a final state (R1, R3), the re-choice race; QA runs Test.Boundary and Test.Clock before hand-off; platform facts out of the spine; R4->5.1, R5->4.2, R9->8.2, R10->3.4). Doc: _bmad-output/implementation-artifacts/epic-2-retro-2026-12-05.md
options: keep | drop items (name them)
recommendation: keep
blocks: Epic 3 start (3.0)
answer: (none yet -- answer with the script or --review)

## Run reports

### U-29 | report | Run 20261203T0847Z-1-9 | 2026-12-04T20:22:30Z
question: Held 2026-12-04: Epic 1 merged (Dec 3). Epic 2 on OCR-epic2: 10 stories done and pushed since this session's resume (2.0-2.5b; 2.4 and 2.5 split, 2.6 split into 2.6/2.6b/2.6c); 2.6 implemented, at QA. Owner answers applied: U-2, U-7, U-11, U-12, U-19, U-24 (Epic 10 Superset). Product defects found and filed by the owner: tracker issues 12, 13, 14; spine records 15, 16. Open vetoes U-8..U-10, U-13..U-18, U-20..U-23, U-25..U-27. Remaining before the Dec 8 milestone: 2.6 QA/review, 2.6b, 2.6c, 2.7, Epic 2 close and merge. Pace this session: about 1.2 h per story. AD-1 kept unamended twice (2.4b reads, 2.6 Entry) by complying.
options: resume after the account swap
recommendation: read
blocks: nothing
answer: (none yet -- answer with the script or --review)

### U-40 | report | Run | 2026-12-05T08:39:53Z
question: Run 20261203T0847Z-1-9 ended at the Epic 2 merge gate (held: 24 open veto items, limit 20). Epic 1 merged 2026-12-03 (feature 2a891ba). Epic 2: all 15 stories done and pushed on OCR-epic2 (head da25048): 2.0-2.7 incl. splits 2.4b-d, 2.5b, 2.6b-d; unit gate 373/373, shell 201, content gate (scripted play-through) passes; amd64 proof green at 719214b (run 47498968939, incl. the new play-through step). Ledger: 103 entries, 91 terminal, 12 routed to Epic 3+ stories, none escalated or pending; Epic 2 drain 1.02. Decision sheet: U-36 (AD-1 scope for ci/ diagnostics), U-37 (Engine.Log in Story 3.0). Retro accepted-with-open-items (U-38): 30 findings, 10 action items, the main ones for Story 3.0 (Engine.Log, every scene reaches a final state, the re-choice race). Product defects measured and recorded in the spine (DW-81 reported to the Planner, not filed). Open veto items U-8..U-10, U-13..U-18, U-20..U-23, U-25..U-27, U-30..U-37 are each a measured, reversible ruling. Milestone 2026-12-08 (Epics 1-2): met in code; the merge waits only on the veto review. Pace: Epic 2 took about 39 h wall time for 15 stories, including a 1.5 h quota hold. Next on release (U-39 'merge now'): merge Epic 2, then Epic 3 starts with Story 3.0.
options: review the open veto items, then answer U-39
recommendation: merge now
blocks: run resume
answer: (none yet -- answer with the script or --review)

## Resolved
- U-1 | veto | DW-27: README port override for sudo users: adopt 'sudo OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait' (sudo drops a variable set before it), fixed in Story 1.5? -> keep (by owner via Contest Planner, 2026-12-03T16:20:23Z#12; quoting the owner: "U-2 (a) with the condition; keep on U-1, U-3, U-4, U-44"); resolved by lead, 2026-12-03T16:23:45Z -- veto kept; 69391df
- U-2 | stopped | Story 1.3: AD-1 has no lettered exception for the gateway reading ocurushsvc's password from its interoperability credential (Ens.Config.Credentials) at runtime, which AD-13 requires; an AD-1 amendment is a re-architecture under the doctrine (AD-1 is cited by done stories 1.1 and 1.2), so the run cannot make it. Amend AD-1? -> (a): widen letter (i) to "security setup at install (Security.* in %SYS) and the service user's interoperability credential (Ens.Config.Credentials), stored at install and read by the gateway to sign in". Condition: the unauthenticated role OcuRushPlayer never holds %Ens_Credentials (or any credential-store access). If the gateway must read the credential while serving a player request, it gains that access for that one read only (a privileged routine application with $SYSTEM.Security.AddRoles, or the call goes through a production business operation using its Credentials setting); the build measures which works and returns to the Contest Planner before widening OcuRushPlayer if neither does. (by owner via Contest Planner, 2026-12-03T16:20:23Z#11; quoting the owner: "U-2 (a) with the condition; keep on U-1, U-3, U-4, U-44"); resolved by lead, 2026-12-03T16:23:51Z -- AD-1 (i) widened, AD-13 condition, spine 69391df; 1.3 re-planning
- U-3 | veto | Story 1.3: Design Paradigm: add the arrow Product -->|call log only| Store, so the gateway can record each call in OcuRush.Store.CallLog as Story 1.3's AC requires (Store already holds the call log; no arrow allowed it) -> keep (by owner via Contest Planner, 2026-12-03T16:20:23Z#13; quoting the owner: "U-2 (a) with the condition; keep on U-1, U-3, U-4, U-44"); resolved by lead, 2026-12-03T16:23:45Z -- veto kept; arrow in spine 69391df
- U-4 | veto | Story 1.4: Privileges: the unauthenticated /ocurush and /ocurush/api applications run with one role, OcuRushPlayer, holding exactly %DB_SC:R (the measured minimum: 403 without it, 200 with it) -> keep (by owner via Contest Planner, 2026-12-03T16:20:23Z#14; quoting the owner: "U-2 (a) with the condition; keep on U-1, U-3, U-4, U-44"); resolved by lead, 2026-12-03T16:23:45Z -- veto kept
- U-5 | veto | Story 1.5: New third-party dependency in the CI workflow: actions/checkout pinned to commit 3d3c42e5aac5ba805825da76410c181273ba90b1 (v7.0.1, MIT), persist-credentials false; the only credential is GitHub's automatic read-only job token (permissions: contents: read), no stored secret -> keep (by owner via Contest Planner, 2026-12-03T16:21:03Z#15; quoting the owner: "keep on U-5 and U-6, and yes to the test-method wording"); resolved by lead, 2026-12-03T16:23:45Z -- veto kept
- U-6 | veto | Story 2.7: Add an acceptance bullet to Story 2.7 (another epic, not yet planned): the amd64 workflow runs the scripted play-through after its health check, as AD-12 and Story 1.5's AC expect (DW-33) -> keep (by owner via Contest Planner, 2026-12-03T16:21:03Z#16; quoting the owner: "keep on U-5 and U-6, and yes to the test-method wording"); resolved by lead, 2026-12-03T16:23:45Z -- veto kept
- U-7 | report | Run 20261203T0847Z-1-9: Run stopped 2026-12-03 16:12Z: remaining work blocked. Epic 1: done 1.1 (fea210f), 1.2 (a98fd3b), 1.4 (50a5b6d), 1.5 (f3a3121; amd64 green, run 47125637520 on ci-check/epic1-amd64), 1.7 gap-fill (1123eca); STOPPED 1.3 at plan (U-2); 1.6 (custom objects + cubes, split from 1.4) waits on 1.3. Nothing merged; OCR-epic1 pushed at the report commit. Rulings: 5 veto open (U-1, U-3..U-6), decide rulings in cycle-log-epic-1.md. Ledger 38 entries: 23 terminal, 15 routed to planned stories, 0 open. CI: amd64 workflow green on first run; OCR-epic1 has no push trigger (local_green). Pace: 5 stories in 7.4 h (about 1.5 h each). Risk: milestone Dec 8 (Epics 1-2 playable end to end) needs U-2 answered soon; about 10 Epic 1-2 stories remain at this pace (about 15 h). Note for U-2: AD-1 letters (h) and (i) say 'at install', yet 1.4 and 1.7 added lettered test-support gateway methods (Drift*, HostJobs) that tests call at test time; an answer that also says whether test-support use is covered settles DW-26 too. Lead error: a scripted bullet insert duplicated Epic 1 in epics.md (a98fd3b), fixed in 96fbb46. -> Ruling on the note about test-support gateway methods (also settles DW-26): letters (h) and (i) also cover gateway methods whose only use is to set up or check a test, called only from OcuRush.Test.* classes. Each such method names its letter as today; the letter test checks that no non-test class calls it. Tests still get no package exemption (the lead's Story 1.3 ruling stands). Write this into AD-1 with the U-2 amendment when 1.3 re-plans. (by owner via Contest Planner, 2026-12-03T16:21:03Z#17; quoting the owner: "keep on U-5 and U-6, and yes to the test-method wording"); resolved by lead, 2026-12-03T16:23:36Z -- AD-1 test-support wording written; 69391df
- U-11 | veto | DW-40: The built image holds ocurushsvc's password: the install runs during docker build, so the credential database (scsecondary) is in the image layer. Ruled: accept for now. The image is built on the player's own machine by the one-command form and never pushed to a registry; the password is random per build; the account holds only the three product API roles; ports bind to 127.0.0.1. Reopen if any image is pushed to a registry or copied off the machine that built it (for example the online demo host). -> Keep the ruling for images built on a player's own machine. Its reopen condition now applies: the owner approved OcuRush's release plan (contest-50/ocurush-planning/release-plan-2026-12-04.md), whose gate 4 is that no image holding ocurushsvc's password goes to a demo host or the InterSystems platform. Fix DW-40 in Epic 8's demo-image story, before any image leaves the machine that built it. (by owner via Contest Planner, 2026-12-04T09:04:42Z#41; quoting the owner: "Okay that sounds like the plan."); resolved by lead, 2026-12-04T11:09:28Z -- DW-40 routed to 8.2 with AC bullet; 6dcac64
- U-12 | retro | Epic 1: Headless retrospective: verdict accepted-with-open-items (declared criteria); 25 findings (3 fix-now, 10 defer, 10 accept, 2 open); 11 new action items in sprint-status (epic-1-retro-item-*). Two need YOU before Story 2.4/2.2: (1) item 3 — if DW-41's diagnosis shows the documented kpiissues call cannot raise issues over a custom-object cube, may AD-1 gain a letter for raising KPI issues in-process (SC.Core.Util.KpiIssueUtil.updateIssuesForKpi)? An AD-1 amendment is a re-architecture the run cannot make alone, so without an answer Story 2.4 will stop there as 1.3 did. (2) item 4 — DW-40, ruled provisionally as veto U-11. Doc: _bmad-output/implementation-artifacts/epic-1-retro-2026-12-03.md -> Item 3: option (a). Story 2.4 first diagnoses why POST /api/SC/scbi/v1/kpiissues answers 500 over a custom-object cube (DW-41). If the cause is fixable within REST (for example a missing role for ocurushsvc), fix it and stay on REST; the new letter is then not used. Only if the documented call cannot raise these issues, AD-1 gains letter (j): raising KPI issues in-process through SC.Core.Util.KpiIssueUtil.updateIssuesForKpi, in one gateway method that names its letter and is covered by the letter test. Condition: OcuRushPlayer gains no new access (same condition as U-2). If the diagnosis shows a product defect, record a minimal reproduction for the Contest Planner (possible bug report; the owner files). Item 4 (DW-40): provisional ruling U-11 stands. (by owner via Contest Planner, 2026-12-03T22:47:58Z#35; quoting the owner: "Okay ahead with a as you recommend."); resolved by lead, 2026-12-03T23:59:49Z -- AD-1 letter (j) conditional, spine dec75ac; DW-41 note for 2.4
- U-19 | veto | Story 2.4: DW-41 diagnosed (your U-12): the kpiissues 500 is the service user lacking SQL SELECT on the event cube's listing table, so it is fixed within REST and AD-1 letter (j) stays unused. Ruled: a new role OcuRushKpiRead for ocurushsvc holding only that SELECT (and the same for each later issue-raising cube's listing); OcuRushPlayer unchanged. Also: the KPI definition's label and description (visible in the product UI), and one test ('a reset after a scene leaves none of its options') moved to 2.5. Two possible product defects get minimal reproductions in docs/handoff/platform-facts.md for you to file or not: kpiissues answers 500 <INVALID OREF> instead of a privilege error; deleting an issue over REST leaves orphan analyses and options. -> keep (by owner via Contest Planner, 2026-12-04T09:06:47Z#42; quoting the owner: "I agree with U-19."); resolved by lead, 2026-12-04T11:09:28Z -- veto kept
- U-24 | parked | Superset story (tail of plan): Add a story at the tail of OcuRush's plan for the external BI tool bonus: Apache Superset 6.1 in the Docker install and on the demo, with a prebuilt dashboard over the game's SC data and a native filter that lets Sam pick something (for example a supplier and its late shipments) and decide. It is not a release gate. The Planner's spike (research/superset-spike-2026-12-04.md) found four fixes: pin sqlalchemy-iris==0.18.1; ship a small IRIS engine spec (the community superset-iris package does not load on 6.1); map iris to sqlglot's Teradata dialect in superset_config.py; IRIS fails a grouped query with both ORDER BY and LIMIT n. Adding a story and choosing its epic changes the plan's epic boundaries, which is yours: confirm here (the Planner relayed your words; the run needs them recorded in the inbox). -> (b), placed: a new Epic 10 'External BI report (Superset)', run right after Epic 8 and before Epic 9. Not in Epic 8: release gate 1 is 'Epics 1 to 8 merged', and the owner said not to hold up release. Not after Epic 9: Epic 9 is 'if time allows', and this is a committed 3-point bonus. Release does not wait for Epic 10. The README bonus-table row for BI is added by Epic 10's story, not by Epic 8's README story, so Epic 8 does not depend on it. The other README criteria from the bonus post (Docker warehouse task, IPM verification, demo credentials, idea tie-in) do go on Epic 8's README story. (by owner via Contest Planner, 2026-12-04T14:34:36Z#49; quoting the owner: "Superset, both entries.  Don't wait for release before doing it for OcuRush, just add it to the tail of what we are doing.  (Also don't hold up release)"); resolved by lead, 2026-12-04T16:18:38Z -- Epic 10 and Story 10.1 in epics.md; Epic 8.3 README criteria; run order 1-8, 10, 9; ba8cd0e
- U-28 | hold | Run 20261203T0847Z-1-9: Held at the owner's request (usage at 98%) at a stage boundary: Story 2.6's implement stage is committed (b58752b) and pushed with its bookkeeping (OCR-epic2 at 7448c46); nothing uncommitted, no stacks running. Resume point: Story 2.6's QA stage. -> Resume: the account switch is done. Lift the hold and continue from Story 2.6 QA. (by owner via Contest Planner, 2026-12-04T21:16:33Z#58; quoting the owner: "Account switch completed.  Quota ran out before OcuDocket was finished so it needs to recover."); resolved by lead, 2026-12-04T21:16:45Z -- hold cleared; resuming at Story 2.6 QA

<!-- journal: 72 lines -->
