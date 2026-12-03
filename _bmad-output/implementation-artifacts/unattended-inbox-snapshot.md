# Unattended inbox -- run 20261203T0847Z-1-9

Answer an item with `bash _bmad/scripts/unattended-inbox.sh <this directory> answer U-<n> "<answer>" --by owner`, or run `/epic-cycle --review`. This file is generated: a hand edit is saved aside and never applied.

## Stopped

### U-2 | stopped | Story 1.3 | 2026-12-03T11:44:27Z
question: AD-1 has no lettered exception for the gateway reading ocurushsvc's password from its interoperability credential (Ens.Config.Credentials) at runtime, which AD-13 requires; an AD-1 amendment is a re-architecture under the doctrine (AD-1 is cited by done stories 1.1 and 1.2), so the run cannot make it. Amend AD-1?
options: (a) widen letter (i) to: security setup at install (Security.* in %SYS) and the service user's interoperability credential (Ens.Config.Credentials), stored at install and read by the gateway to sign in | (b) add a new letter (j) for the credential read only | (c) other design (say which) | drop the story (scope removal)
recommendation: (a): it extends AD-1 to a case AD-13 already requires and changes no merged code; then 1.3 re-plans from its draft (the spec is otherwise complete)
blocks: Story 1.3, and through the gateway Stories 1.4 (custom objects) and 1.5 (health check)
answer: (none yet -- answer with the script or --review)

## Veto window

### U-1 | veto | DW-27 | 2026-12-03T11:27:40Z
question: README port override for sudo users: adopt 'sudo OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait' (sudo drops a variable set before it), fixed in Story 1.5?
options: keep (README uses the sudo-inside form) | reverse (other wording, give it)
recommendation: keep: it is a defect fix to text the README already has, no new claim
blocks: nothing; Story 1.5 applies it
answer: (none yet -- answer with the script or --review)

### U-3 | veto | Story 1.3 | 2026-12-03T11:44:28Z
question: Design Paradigm: add the arrow Product -->|call log only| Store, so the gateway can record each call in OcuRush.Store.CallLog as Story 1.3's AC requires (Store already holds the call log; no arrow allowed it)
options: keep | reverse (the caller writes the call log, or the table moves to OcuRush.Product)
recommendation: keep: the narrowest change that meets the AC; written into the spine when 1.3 resumes
blocks: nothing yet; applied when Story 1.3 resumes
answer: (none yet -- answer with the script or --review)

### U-4 | veto | Story 1.4 | 2026-12-03T11:55:20Z
question: Privileges: the unauthenticated /ocurush and /ocurush/api applications run with one role, OcuRushPlayer, holding exactly %DB_SC:R (the measured minimum: 403 without it, 200 with it)
options: keep | reverse (name the resource set)
recommendation: keep: the narrowest grant the routes need, within AD-13
blocks: remove or widen one resource in the installer's role step
answer: (none yet -- answer with the script or --review)

### U-5 | veto | Story 1.5 | 2026-12-03T13:29:53Z
question: New third-party dependency in the CI workflow: actions/checkout pinned to commit 3d3c42e5aac5ba805825da76410c181273ba90b1 (v7.0.1, MIT), persist-credentials false; the only credential is GitHub's automatic read-only job token (permissions: contents: read), no stored secret
options: keep | reverse (hand-written git clone with the job token, or another pin)
recommendation: keep: an allowed licence, pinned by full SHA; a hand-rolled clone would handle the token in the workflow text, which is less safe
blocks: edit one step of .github/workflows/amd64-install.yml
answer: (none yet -- answer with the script or --review)

### U-6 | veto | Story 2.7 | 2026-12-03T13:29:53Z
question: Add an acceptance bullet to Story 2.7 (another epic, not yet planned): the amd64 workflow runs the scripted play-through after its health check, as AD-12 and Story 1.5's AC expect (DW-33)
options: keep | reverse (drop the bullet; the workflow stays install + health only)
recommendation: keep: it is what AD-12 and Story 1.5 already say; 2.7 is where the play-through is born
blocks: remove one bullet from Story 2.7 in epics.md and close DW-33
answer: (none yet -- answer with the script or --review)

## Run reports

### U-7 | report | Run 20261203T0847Z-1-9 | 2026-12-03T16:11:20Z
question: Run stopped 2026-12-03 16:12Z: remaining work blocked. Epic 1: done 1.1 (fea210f), 1.2 (a98fd3b), 1.4 (50a5b6d), 1.5 (f3a3121; amd64 green, run 47125637520 on ci-check/epic1-amd64), 1.7 gap-fill (1123eca); STOPPED 1.3 at plan (U-2); 1.6 (custom objects + cubes, split from 1.4) waits on 1.3. Nothing merged; OCR-epic1 pushed at the report commit. Rulings: 5 veto open (U-1, U-3..U-6), decide rulings in cycle-log-epic-1.md. Ledger 38 entries: 23 terminal, 15 routed to planned stories, 0 open. CI: amd64 workflow green on first run; OCR-epic1 has no push trigger (local_green). Pace: 5 stories in 7.4 h (about 1.5 h each). Risk: milestone Dec 8 (Epics 1-2 playable end to end) needs U-2 answered soon; about 10 Epic 1-2 stories remain at this pace (about 15 h). Note for U-2: AD-1 letters (h) and (i) say 'at install', yet 1.4 and 1.7 added lettered test-support gateway methods (Drift*, HostJobs) that tests call at test time; an answer that also says whether test-support use is covered settles DW-26 too. Lead error: a scripted bullet insert duplicated Epic 1 in epics.md (a98fd3b), fixed in 96fbb46.
options: resume after answering U-2: re-invoke /epic-cycle 1-9 --unattended
recommendation: answer U-2 (recommended (a)), then relaunch
blocks: Epic 1 close, Epics 2-9
answer: (none yet -- answer with the script or --review)

<!-- journal: 9 lines -->
