---
title: 'Story 8.3: The README'
type: 'feature'
created: '2026-12-14'
status: 'done'
baseline_revision: '4073a3efd8c96594c60b405c24f1cdef13deb357'
baseline_commit: '4073a3efd8c96594c60b405c24f1cdef13deb357'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-8-context.md'
  - '{project-root}/docs/api.md'
  - '{project-root}/docs/season-dataset.md'
warnings: [oversized, multiple-goals]
deferred:
  - summary: 'The class doc of OcuRush.Content.Loader (src/OcuRush/Content/Loader.cls:36-37) makes the same claim as the guide''s old check 10: that no event can match no scene. CheckDays checks a kind only on a day that has a scene of it.'
    evidence: 'Loader.cls:1203-1235 (CheckDays) and Advance.cls:207 (the runtime fault); AD-16'
    location: 'src/OcuRush/Content/Loader.cls:36-37'
    severity: low (a doc comment; fixing it changes the engine hash, so both play-through reports would be regenerated; a story that already changes src/OcuRush, such as 8.2c, can take it)
---

<intent-contract>

## Intent

**Problem:** The README is a 52-line install note. It has no TL;DR, no teaser link, no warehouse task to try, no "What is real here", no season-as-dataset section, no online demo and no bonus table. Its IPM command works only against a repository the judge registers by hand: the package is not in the registry until the owner's release day (U-152). It does not say that a package install serves the game without sign-in on the instance's web port (DW-246). It does not say that a hidden game tab loses the seat, and with it the season's result, while the judge looks at the dashboard (DW-242). The content guide and `docs/season-dataset.md` claim more than the code does in six places (DW-226).

**Approach:**
- Rewrite `README.md` in the order the epic gives, with every claim and number read from the code or a measurement on this branch.
- Pin the README to the code with tests:
  - the Docker, task-2 and IPM blocks run verbatim by the clean-clone tests;
  - the idle minutes and the queue size read from `OcuRush.Engine.Config`;
  - the bonus table's shape and the teaser's words.
- Keep the season's result on the game tab after the seat ends. This is a small page change with one test (U-150).
- Correct the two content documents and pin their new sentences to the code's own fault texts.

## Boundaries & Constraints

**Always:**
- The README's `##` sections, in this order:
  1. `## TL;DR`: R1, then the teaser line R2.
  2. `## Install`: the unchanged `install-commands` block, then the platform requirements with the `sudo` forms, then R3, the port override and the removal command.
  3. `## Try a warehouse task`: R4.
  4. `## The warehouse dashboard`: this exact heading.
  5. `## What is real here`: R6.
  6. `## Rush Week: the entry's own dataset`: R7.
  7. `## Install with IPM`: R8.
  8. `## The online demo`: R9.
  9. `## Bonuses`: R10.
- The epic's listed items keep their relative order. The IPM and demo sections come after the dataset section and before the bonus table (D4).
- These README texts stay byte for byte, because tests and the installer read them:
  - the `install-commands` block;
  - the line `sudo OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait`;
  - the line `docker compose down --rmi local`;
  - the heading `## The warehouse dashboard`;
  - in that section, the viewer's name, ``password `ocurush-dashboard` `` and the dashboard link. Neither the name nor the password appears in any other section.
- Every number in the README is read from the code or from a measurement on this branch (Design Notes, "Claims"). No README sentence states a demo-host timing or an install duration.
- Public text:
  - Plain US English and short sentences.
  - Reader-facing provenance says "the author".
  - No other entry, entrant or project is named.
  - No InterSystems reference source is pasted.
  - No text suggests Santa is in the game.
  - Nothing names where the build's leftover throwaway value sits, or how it could be read (U-157).
  - Text claims only what the product does.
- The bonus table has three columns, `Bonus Title | Proof | Added`, and all 12 rows in the staff template's order (U-77). A claimed row has proof and a `+`. An unclaimed row has both cells empty. Business Intelligence Visualization stays empty (U-76).
- Stacks are named `ocr-8-3-*`. At most two `ocr-*` projects exist at once, and each is removed by the agent that started it. The dev slot (`c50-rush-a`, MCP `ocurush-slot-a`, namespace `SC`) is not used.

**Never:**
- No file under `src/OcuRush` changes, so the engine hash and both play-through reports stay.
- No change to an idle time, the queue size, any config value or any AD-17 number.
- No change to installer output (`ClosingLines`, `PreflightWords`).
- Nothing is published or posted: no registry package, no Open Exchange edit, no video, no tag, no push.
- No request is sent to `demo.ocurush.com`.
- No video file goes into the repository.
- None of Story 8.2c's items: the pause button, the hidden-tab title, the `/seat` limits, the favicon or the config ranges.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|---|---|---|---|
| Docker block | `ci/install-test.sh` on a fresh clone copy | Runs `install-commands` verbatim and passes, as today | Fails naming the step |
| Task 2 | After that install, the `task-2-commands` line, with only `52773` replaced by the stack's port | 200, and a JSON body equal (`jq -S`) to the README's `task-2-answer` block | Fails, printing both bodies |
| IPM, load form | `ipm-commands` holds `zpm "load /home/irisowner/OcuRush"`. `ci/ipm-test.sh` copies the tracked files to `/home/irisowner/OcuRush` in the container | The block runs verbatim in four places, with each expected result: USER (the namespace refusal), SC with UnknownUser holding `%All` (that refusal), SC (success), then SC again (identical state). The play-throughs pass | Fails, as today, on any miss |
| IPM, release form | `ipm-commands` holds `zpm "install ocurush"` | `ci/ipm-test.sh` registers the copied files as a filesystem repository, as it does now, and the same checks run | |
| IPM, any other line | A third form, or a second line | `tests/ci/workflow.test.sh` fails | |
| Package dashboard (U-153) | After the package install, an administrator account of the instance: a `%All` user the test makes on its own stack, with a random password that is never printed | The dashboard link answers 200, titled "Dashboard Viewer". The test then signs out (one cookie jar) | Fails naming the code |
| Seat ends on the result (U-150) | A seated page at `seasonEnd`, whose next read answers seat `none` | The result stays shown, the seat line reads `R1.seatEnded`, Join shows, New game is hidden, and no further read is sent | A seat that ends in any other phase still empties the game area, as today |
| README numbers drift | A README minute figure or queue size that differs from `Config`'s `SEATIDLEALONE`, `SEATIDLEWAITING`, `SEATACTIONIDLE`, `SEATNOTICE` or `QUEUECAP` | `tests/ci/repo.test.sh` fails, naming the figure and the parameter | |
| Teaser | README and ASSETS.md | The README line equals `view.js` `TEASER.link` and `TEASER.note`, with `Config` `DEMOTEASER` as the URL. ASSETS.md has a teaser row with the same note. No video file is tracked. The word "Santa" is not in the README | `repo.test.sh` fails, naming the part |

</intent-contract>

## Code Map

- `README.md` -- the deliverable. Today it has `## Install` (:3-33, requirements :5, the block :9-13, the sudo line :26, removal :32), `## Install with IPM` (:35-44) and `## The warehouse dashboard` (:46-52).
- `ci/readme-block.sh` -- prints a marked block (`<!-- name -->`). It is used by `ci/install-test.sh:83`, `ci/ipm-test.sh:76`, `tests/ci/workflow.test.sh:85` and `.github/workflows/amd64-install.yml:39`. The new blocks `task-2-commands` and `task-2-answer` go through it. Only its header comment lists the block names.
- `ci/install-test.sh`:
  - copies the tracked files to a scratch folder (:101-103) and runs the block (`install_block` :110-117);
  - reads the port (:422-424) and runs the HTTP checks after it (:428-455);
  - reads the viewer's password from the README (:159-162) and checks the closing lines (:166-179);
  - runs the removal command (:590-595).
- `ci/ipm-test.sh`:
  - reads the block (:76), the password (:77) and the `LINK` (:79);
  - copies the files to `REPO_IN_CONTAINER=/home/irisowner/repo` (:42, :129-132) and runs `repo -fs` in USER and SC (:133-137);
  - `install()` runs the block verbatim (:140-142); the checks are steps 1 to 6 (:144-350); the health check is at :280.
- `tests/ci/workflow.test.sh:132` -- `readme_has_ipm_command` requires exactly `zpm "install ocurush"`. The named-block fixtures are at :112-131.
- `tests/ci/repo.test.sh`:
  - README checks: the sudo form (:172-182) and the dashboard section, password and link (:184-206). The new README checks go here.
  - It sources `tests/ci/lib.sh` (`check`, `finish`).
- `src/OcuRush/Engine/Config.cls` (read only):
  - `QUEUECAP` 20 (:24), `SEATIDLEWAITING` 180 (:27), `SEATIDLEALONE` 1800 (:30), `SEATACTIONIDLE` 300 (:36), `SEATNOTICE` 60 (:39);
  - `DEMOTEASER` (:51), `VERSION` "0.1.0" (:21);
  - every profile stores the same seat values (`StoreSeat` :126-138). Only `local` gets the dashboard link (:148-151).
- `src/OcuRush/Install/Installer.cls` (read only):
  - `ClosingLines` :79-89 names "The warehouse dashboard";
  - `PreflightWords` :126-139 holds the four refusals: namespace, transaction, UnknownUser `%All`, web server or port.
- `src/OcuRush/BI/Dashboard.cls:17` `LINK` and `src/OcuRush/Product/Viewer.cls` (`ocurushviewer`, `VIEWERPASSWORD`), read only.
- `web/js/view.js`:
  - `WORDS.seatEnded` (:46), `real` and `realAbout` (:51-52);
  - `TEASER` (:108);
  - the result section and its new-tab dashboard link (:343-351).
- `web/js/main.js`:
  - `takeSeat` (:61-73: seated to `none` becomes `seatEnded` and clears the timer);
  - `render` builds the game only when seated or unknown (:86);
  - `handle` replaces `reply` (:177); `reads()` (:51); `hiddenSeated` (:52); `visibilitychange` (:363-368); `pagehide` (:370-373).
- `tests/e2e/seat-fixtures.spec.js` -- the sibling test is ":239 a seat that ended shows its line and Join..." (`state-scenes` to `state-none`, game empty). The season-end tests are at :469-499. The fixtures `state-season-end.json` and `state-none.json` exist. `support.js` holds `R1`, `openClock` and `open`.
- `tests/ci/web.test.sh` -- the page's static rules (:3-29: no digits in `WORDS`, no `.style` writes, `fetch` only in api.js and so on). `art_is_listed` (:523-545) pins the "Art drawn in this repository" rows of ASSETS.md.
- `ASSETS.md` -- the art table (:9-15) and the weather table (:23-26). It has no teaser entry yet.
- `docs/content-guide.md` (DW-226):
  - :95, the one-problem-off rule;
  - :450, check 10;
  - :478-480, the reload paths;
  - :514-524, "Before you save", with the three-kind fault at :516 and the reload-then-play line at :518-519.
- `docs/season-dataset.md:62` -- the one-problem-off sentence. The facts the README cites are at :3-6, :17-35, :45-47 and the per-day table :54-60.
- `tests/ci/content-guide.test.sh`, `tests/ci/season-dataset.test.sh` -- pin these docs. They need, among others:
  - the headings `## Before you save` and `## Reloading a season`, and `## What Rush Week adds`;
  - the phrase `a day that raises all three fails the play-through`;
  - the line `raised a late truck, an expiring lot and damp air together; a designed week keeps one of the three away.`;
  - the exact line `6. Each scene has 2 or 3 options.`;
  - "slowest steps" said as "three";
  - `In all, 20 rows`.
- The code's fault texts that the documents quote:
  - `src/OcuRush/Engine/PlayThrough.cls`:
    - `ReraisedFaults` :637-645 (text at :642);
    - the re-advance error :617;
    - `ThreeKindFault` :736-746, which is skipped without a slip range (:738);
    - recorded weather is forced at :124.
  - `ci/content-gate.sh:250-255` -- line 4 for an unapplied later effect.
  - `ci/gate.sh:112-117` -- the content suite's later-effect line.
  - `src/OcuRush/Content/Loader.cls:1203-1235` -- `CheckDays`, fault text at :1233.
  - `src/OcuRush/Engine/Advance.cls:207` -- an event that matches no scene.
  - `src/OcuRush/Install/Installer.cls:896` -- the fast path of `ReloadHeld`: same id, same `design`, same `dayZero`, the snapshot matches, the cubes are built and the counts are OK.
  - `ci/content-reload.sh:14,89`.
- Embedded Python (the bonus row's proof), `[ Language = python ]`:
  - `OcuRush.Engine.Weather`: `Parse`, `Fetch`, `Resolve`;
  - `OcuRush.Season.Generator`: `Write`;
  - `OcuRush.Install.Kit`: `FileHash`, `Download`, `FixBOM`.

## Tasks & Acceptance

**Execution:**
1. `README.md` -- rewrite it in the section order of Boundaries, with the words R1 to R10 of Design Notes. Keep the existing install text: the requirements, the build paragraph, the port override and the removal command. Move the requirements paragraph after the block. Add the markers `<!-- task-2-commands -->` and `<!-- task-2-answer -->` around R4's two fenced blocks. The `ipm-commands` block holds `zpm "load /home/irisowner/OcuRush"`.
2. `ASSETS.md`:
   - Add a section `## The teaser video` with one row: the link https://www.youtube.com/watch?v=Ejkxns9Mv6c, "Teaser (30 s)", the source "made by the author with Google Gemini (Veo), AI-generated.", and the status "the author's own asset". Under it, the line "A link only: no video file is in this repository or in the IPM package."
   - Update the opening sentence so that it also covers the linked teaser.
   - Confirm that every `content/weather/*.json` has a row and that the art rows still pass `web.test.sh`.
3. `docs/content-guide.md` (DW-226) -- apply D1's sentences at :95, :450, :480 and :518-519, and add the two "Before you save" sentences (c) and (d). Keep every string the guide test pins.
4. `docs/season-dataset.md` (DW-226 (a)) -- replace :62 with D1 (a2).
5. `web/js/main.js` (DW-242, U-150) -- when a read moves the seat from `seated` to `none` while the kept `reply` is at phase `seasonEnd`, keep that `reply` and build the game from it while the status is `seatEnded`. There are no new words. Every other phase behaves as today.
6. `tests/e2e/seat-fixtures.spec.js` -- a new test beside the one at :239: `state-season-end`, then `state-none` after 30 s. The result section is still visible, the seat line is `R1.seatEnded`, the seat buttons are `[R1.join]`, New game is hidden, and after 120 s more no other read or join has been sent.
7. `ci/ipm-test.sh`:
   - With the load form (any block other than exactly `zpm "install ocurush"`), copy the tracked files to `/home/irisowner/OcuRush` (constant `CLONE_IN_CONTAINER`) and do not register a repository. With the release form, keep today's copy and `repo -fs`.
   - After the package checks, add a check: an administrator account of the instance opens the dashboard. The test creates a `%All` user in `%SYS` on its own stack, with a random password held in a variable and never printed. It reads the link with one cookie jar, expects 200 and `<title>Dashboard Viewer</title>`, then signs out with `&IRISLogout=end`. The model is `ci/install-test.sh:487-509`.
   - Update the header.
8. `ci/install-test.sh` -- right after the first install's HTTP checks (:428-455), while the game is still at day 0, read `task-2-commands` and `task-2-answer` through `ci/readme-block.sh`. Run the command with `127.0.0.1:52773` replaced by `127.0.0.1:$PORT`, which is the only change. Require 200 and a body equal (`jq -S`) to the answer block. Print one `task-2:` line. Update the header.
9. `tests/ci/workflow.test.sh` -- `readme_has_ipm_command` accepts exactly two blocks: `zpm "load /home/irisowner/OcuRush"`, or `zpm "install ocurush"` (the release-day form). Each is one line. Add two failing fixtures: another folder, and two lines.
10. `tests/ci/repo.test.sh` -- new README checks:
    - the `##` headings in Boundaries' order;
    - the bonus table: the header, then 12 rows in U-77's order, Added `+` or empty, Proof empty exactly when Added is empty, and the rows BI, Community Idea, Survey, First Article, Second Article and Video empty;
    - the teaser line and its ASSETS.md row, as in the matrix, with no tracked `*.mp4`, `*.mov` or `*.webm` file and no "Santa" in the README;
    - R5's and R9's minutes and queue size equal `Config`'s parameters;
    - R8's four sentences are present in `## Install with IPM`;
    - every `content/weather/*.json` is named in ASSETS.md.
    Each check gets one broken-copy variant, as `web.test.sh` does.
11. `tests/ci/content-guide.test.sh`, `tests/ci/season-dataset.test.sh` (DW-226):
    - The guide's (c) quote equals the text of `PlayThrough.cls:642`, read from the file.
    - (d) holds both lines as `ci/content-gate.sh` and `ci/gate.sh` print them.
    - Check 10 no longer says "so that no event can match no scene", and it quotes the fault of `Advance.cls:207`.
    - (a) and (e) hold their D1 phrases. `season-dataset.md` holds (a2).
12. `ci/readme-block.sh` -- add the two new block names to its header comment.

**Acceptance Criteria:**
- AC1 (story AC1; U-24, U-77, U-76, U-156, U-51, U-157). Given `README.md`, when `tests/ci/repo.test.sh` runs, then the sections, the bonus table, the teaser, the figures and the IPM sentences hold as in Boundaries and the matrix, and every row of Design Notes "Claims" holds on review.
- AC2 (story AC2; AD-12, AD-15). Given the final tree, when `ci/install-test.sh` and `ci/ipm-test.sh` run on fresh stacks, then they pass, with the Docker block and the load-form IPM block run verbatim, the task-2 line answering the README's answer, and the administrator opening the package install's dashboard.
- AC3 (U-152). Given the README's `ipm-commands` block, when `tests/ci/workflow.test.sh` runs, then it passes for the load form and the release form, and it fails for another folder or a second line.
- AC4 (DW-242, U-150). Given a seated page at the season's end, when its next read says the seat has ended, then the matrix row "Seat ends on the result" holds (`seat-fixtures.spec.js`). The README's dashboard section says R5, with its minutes equal to `Config` (`repo.test.sh`).
- AC5 (DW-246, U-153). Given the README, when `## Install with IPM` is read, then it holds R8's sentences on the unauthenticated routes, the four stops, the administrator sign-in and how to verify the install (`repo.test.sh`). The sign-in is the one `ci/ipm-test.sh` exercises.
- AC6 (DW-226). Given the content guide and `docs/season-dataset.md`, when `tests/ci/content-guide.test.sh` and `tests/ci/season-dataset.test.sh` run, then they pass, and each of D1's six points is in place, with (c), (d) and (f) quoting the code's current texts.
- AC7 (story AC1, ASSETS.md complete). Given ASSETS.md, when `tests/ci/web.test.sh` and `tests/ci/repo.test.sh` run, then the art, the weather samples and the teaser are each listed with source and license or status.
- AC8 (no regression). Given the final tree, when the gates run, then the shell suites, the browser suite, `ci/gate.sh content` (engine hash unchanged) and the full unit suite pass. The unit total stays 809.

### Review Findings

Code review 2026-12-14 (first full review; layers blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor, all on the session's model; 40 raw rows, 24 entries after grouping: high 1, medium 11, low 12; 12 rejected).

Decision-needed (resolved by Rule 15 disposition, not by a code change):
- [x] [Review][Defer] The README's TL;DR, demo section and Online Demo row say the demo can be played now, and nothing in the repository shows the host serves the release [README.md:10,115,128] — deferred: DW-264 decision-pending, human=confirm https://demo.ocurush.com/ocurush/ serves the release before the README is published
- [x] [Review][Defer] The IPM section does not say the install changes the instance (service user, open web applications, production items, KPIs, custom objects, IRIS BI), needs internet access for the kit, stops part way when the kit tables hold other rows, and has no uninstall [README.md:93-111] — deferred: DW-265 decision-pending (public text the spec does not give)
- [x] [Review][Defer] D9(2)'s release-day fill of the Survey, Article and Video rows turns `repo.test.sh` red, because task 10 pins them empty [tests/ci/repo.test.sh EMPTY_BONUSES] — deferred: DW-266 decision-pending (owner: edit the list with each fill, or pin only BI and Community Idea)

Patch (all applied in this review):
- [x] [Review][Patch] (high) The demo links named the bare host, which the repository's own proxy sample answers with 404 (only /ocurush/ is forwarded); the links now name https://demo.ocurush.com/ocurush/ [README.md:10,115,128]
- [x] [Review][Patch] (medium) The sudo sentence said "each `docker` command below" after the paragraph moved under the install block; "below" dropped [README.md:25]
- [x] [Review][Patch] (medium) The task-2 answer holds only on a new game: every Monday option changes PART010's crossing lot, and the route reads the stock as it stands; "On a new game," added [README.md:59]
- [x] [Review][Patch] (medium) R8c said the installer's lines end with `Install: done`; a package install (profile local) prints the Dashboard closing line after it; "end with" made "include" [README.md:105]
- [x] [Review][Patch] (medium, Rule 2) `day_phrase` and the dry/damp loop were copied between `repo.test.sh` and `season-dataset.test.sh`, and `fails_with` was a fourth copy; now `fails_with`, `day_phrase` and `dry_damp_days` live in `tests/ci/lib.sh` (the copies in repo, season-dataset and content-guide removed; `api-docs.test.sh` keeps its older copy) [tests/ci/lib.sh]
- [x] [Review][Patch] (medium, Rule 19) AC4's README half pinned only R5's minutes; `readme_dashboard_words` pins R5's sentences, with a broken copy [tests/ci/repo.test.sh]
- [x] [Review][Patch] (medium, Rule 19) `bad_block_name_fails` asked for a name no fixture marks, so it could not fail; replaced by marked-block fixtures `ipm.*` and `Task-2` [tests/ci/workflow.test.sh]
- [x] [Review][Patch] (low) ASSETS.md's opening said "every asset of this entry", wider than the file lists; now "every asset in this repository, and the teaser it links to," [ASSETS.md:3]
- [x] [Review][Patch] (low) The bonus-table loop read rows with IFS set to a tab, which joins two tabs and names the wrong defect for a claimed row with no proof; it splits on each tab, with a broken copy [tests/ci/repo.test.sh]
- [x] [Review][Patch] (low) D6's six claimed rows were not pinned as claimed; `CLAIMED_BONUSES`, with a broken copy [tests/ci/repo.test.sh]
- [x] [Review][Patch] (low) `no_video_file` missed git-quoted names and .mkv, .avi and .m4v files; with a broken copy [tests/ci/repo.test.sh]
- [x] [Review][Patch] (low) Nothing tied R8b to the block's form, so a release-day swap that kept R8b passed; `readme_ipm_form`, with two broken copies [tests/ci/repo.test.sh]
- [x] [Review][Patch] (low) Step 4c's no-credentials request wrote over the administrator's page and ignored curl's status, so a failed request read as "opened with no credentials"; its own file and `|| fail` [ci/ipm-test.sh]
- [x] [Review][Patch] (low) D1(b)'s "A reload that passes leaves a new game at day 0" had no broken copy; added [tests/ci/content-guide.test.sh]

Defer:
- [x] [Review][Defer] (medium) The proxy sample answers 404 at / while the teaser's end card names the bare host [deploy/nginx-ocurush.conf:63-65] — deferred: DW-263 routed to 8-2c (a root redirect to /ocurush/; the Planner redeploys)
- [x] [Review][Defer] (medium) In live weather any day can be damp, but check 10 and the recorded play-through do not catch a season whose humidity scenes skip a day (fixture-3day: day-at-most 2 of 3) [src/OcuRush/Engine/Advance.cls:207] — deferred: DW-267 routed to 9-1 (Rush Week covers every day)
- [x] [Review][Defer] (low) The guide's new "Build the stack from the folder you are about to save" names no command to start the gate's stack [docs/content-guide.md:524] — deferred: occurrence on DW-187 (9-1)
- [x] [Review][Defer] (low) The "raise a late truck and an expiring lot" days are pinned only as the days that are not damp [tests/ci/lib.sh dry_damp_days] — deferred: DW-268 wontfix-accepted
- [x] [Review][Defer] (low) The dashboard section's viewer sign-in reads as covering a package install, which also runs profile local and shows the link [README.md:71-73] — deferred: DW-269 wontfix-accepted
- [x] [Review][Defer] (low) R7 and (a2) describe the recorded week; a dry live forecast also takes Thursday's and Friday's damp air away [README.md:89] — by-design: D1 (a2) words, qualified and true
- [x] [Review][Defer] (low) ASSETS.md's art rows say "the owner", its teaser row "the author" [ASSETS.md:12,15] — by-design: the spine's Public text row names the owner "the owner"; the epic gives the teaser "the author"

Rejected:
- low, wontfix-theoretical: `day_phrase` writes "A to C" for days that are not a run (real when a season's dry or damp days are not consecutive).
- low, wontfix-theoretical: `readme_rushweek` fixes "six of the supplied files" and four rows per truck (real when a design has no lots or firm orders, or the generator writes other rows per truck).
- low, wontfix-theoretical: `literal_text` would split an ObjectScript literal holding `""` (real when a quoted fault text holds a doubled quote).
- low: the guide's slow-reload list omits the case of season row counts that are off (a tampered dataset only; the sentence is true as far as it goes).
- low: no `git clone` address (kept D8 text; the reader is on the repository's page).
- low: tasks 1 and 3 have no README pointer (decided in the implement review: R4 as specified).
- low: the demo section does not offer task 2 (new public text; the demo's answer depends on the seated player's game).
- low: the spec's own record (a date, a row count, the residual line) — the fix edits the spec under review.
- low: `ci/readme-block.sh`'s digit change is not in the Spec Change Log — it is in the Auto Run Result; the fix edits the spec.
- low: the spec names stacks `ocr-8-3-*` and runs one `ocr-8-3b-*` — process only; the fix edits the spec.
- low: AC8 has no `mutation:` line — decided in the implement review (a regression run).
- low: step 4c's sign-out checks only curl's status — the same as `ci/install-test.sh`'s viewer sign-out; the stack is removed on exit.

## Spec Change Log

## Review Triage Log

### 2026-12-13 -- Review pass
- verdicts: 26 rows (the four layers' findings, one row per claim where several layers or points shared it) -- high 0, medium 1, low 23, false 2, maybe-false 0
- findings:
  - `[low]` `[reject]` Blind: IPM load folder text ("Give the folder you cloned to") needs an edit by the reader -- R8b is the spec's veto text (D3); the test pins the folder
  - `[low]` `[reject]` Blind: BI row empty, IPM row cites module.xml for a load form -- U-76 and D6/R10 words as specified
  - `[low]` `[reject]` Blind: bug row proof is vague -- R10 words as specified
  - `[low]` `[reject]` Blind: only task 2 has a walk-through; 21-day boundary not stated -- R4 as specified; `Lots.cls` MINDAYS says "after the asOf date plus minDays", matching "more than 21 days"
  - `[low]` `[reject]` Blind and Edge: a kept `seasonEnd` reply with no `result` shows `lastDayNoResult` -- reachable only on a server fault, text is truthful ("start a new game", Join shows); the spec says "the kept reply is at phase seasonEnd", and narrowing it adds a guard
  - `[low]` `[reject]` Blind: the keep rule is written in `render` and `handle` -- two sites with different jobs (what to show, what to keep); no divergence path found
  - `[low]` `[patch]` Blind: `docs/content-guide.md` joins the refusal quote and the new advice as "): A reload ..." -- patched to "). A reload ..."; guide test green
  - `[low]` `[reject]` Blind and Edge: the admin account is left behind when step 4c fails early; the no-credentials check asserts only the title's absence -- the stack is throwaway and removed on exit; the absence of the title is what M4 measured
  - `[false]` `[reject]` Edge: a newer body is dropped when a seated read answers seatEnded -- the answer of a seat that has ended holds no game (AD-10), so nothing newer is lost
  - `[low]` `[reject]` Edge: non-whole-minute Config values truncate in `figure_is` -- the parameters are whole minutes; theoretical
  - `[low]` `[reject]` Edge: task-2 command with a second URL, a continuation or a missing `--max-time` -- the README holds one line; theoretical
  - `[low]` `[reject]` Edge: cookie jar removed before the no-credentials request -- the request is meant to carry no session
  - `[low]` `[reject]` Edge: CRLF or trailing space in the ipm block -- theoretical; `workflow.test.sh` pins the block
  - `[low]` `[reject]` Edge: the TL;DR repeats the compose command with no pin -- R1 words as specified
  - `[low]` `[reject]` Edge: `## ` inside a fenced block would read as a heading -- the README has none
  - `[low]` `[reject]` Edge: "Restarting the container starts a new game" has no added test -- `docs/api.md` "A restart" (8.2) is its source (Design Notes Claims)
  - `[false]` `[reject]` Edge: guide check 10 quotes a fault of Advance, not the loader -- the text says the loader does not check it and that the advance stops with the quoted text
  - `[medium]` `[patch]` Verification-gap: the task-2 comparison passes when both `jq -S` sides are empty -- patched: `jq -e .` guards on the README's answer and the live body before the comparison; `ci/install-test.sh` rerun green
  - `[low]` `[reject]` Verification-gap: the release-form branch of `ci/ipm-test.sh` is never run -- run once on this tree with the release line (passed); the owner's D9 swap keeps it green
  - `[low]` `[patch]` Verification-gap: step 4c has no `mutation:` line -- mutated the title expectation, red observed, reverted; line written
  - `[low]` `[reject]` Verification-gap: AC8 has no mutation line -- the spec says it has none of its own
  - `[low]` `[patch]` Verification-gap: `no_video_file` has no broken-copy variant -- added one (a listed `.mp4`); `repo.test.sh` 73 passed
  - `[low]` `[reject]` Verification-gap: `readme_ipm_sentences` has one variant for nine pieces -- task 10 asks one variant per check
  - `[low]` `[reject]` Verification-gap: README Rush Week figures and the wording pins are tied to no code -- spec-bound (Claims table reads them from the docs and the code; the pins are wording pins by design)
  - `[low]` `[reject]` Verification-gap: an empty `$link` would make `grep -qF` match anything; `ipm_fixture_refused` ambiguity; `no_video_file` reads the working tree -- the link is non-empty today, the paired allowed fixtures prove the harness, and the tree is the subject
  - `[low]` `[reject]` Intent-alignment (descriptive, five rows): the hidden-tab path is not driven in the page test, executable checks live in the container scripts, the README's numbers rest on authoring -- the spec scopes the page test to the scripted reads, and AC2 is run on fresh stacks

## Design Notes

**Governing decisions:**
- AD-12: the clean-clone tests run the README's commands verbatim, on throwaway stacks.
- AD-15: the IPM path runs `Installer.Run` outside IPM's transaction, and the clean-clone test runs the README's exact IPM command.
- AD-13: the README states the unauthenticated routes, the local viewer, the 127.0.0.1 ports, and that a package install has no viewer.
- AD-14: the four tasks; the README's `curl` line passes `asOf`.
- AD-10: the idle rule the README states, and the seat ending that the page change works with. The rule does not change.
- AD-9: the page renders only server state. Keeping the last server answer adds no game rule.
- AD-8: the "What is real here" wording.
- AD-18 and AD-19: the demo section, and the qualifier that the weather is recorded.
- AD-11: ASSETS.md and the teaser.
- AD-17: no timing claims, and no number changed.
- AD-7: there is no `src/OcuRush` change, so the reports stand.
- The Consistency Conventions rows "Public text" and "README".

No AC contradicts an AD's Rule.

**Ledger inbox:**
- DW-226: AC6, tasks 3, 4 and 11.
- DW-242: AC4, tasks 1, 5 and 6, and D2.
- DW-246: AC5, tasks 1 and 10 (R8).

None is declined.

**Integration ACs:** no service, module or shared component is introduced. AC2 exercises the README against real stacks, and AC4 exercises the page against the server's real answer shapes.
- **Consumes:**
  - 8.1: `module.xml`, `ci/ipm-test.sh`, the closing lines and the preflight.
  - 8.2: the demo profile, the teaser words and the restart behavior.
  - 7.1: the dashboard and the viewer.
  - 7.2: "What is real here".
  - 6.1: Rush Week and `docs/season-dataset.md`.
- **Consumed-by:**
  - 8.2c: its README-facing changes must keep `repo.test.sh` green, and its hidden-tab title sits beside task 5's change in `main.js`.
  - The owner on release day (D9).

**Extend, don't copy:**
- The README checks extend `tests/ci/repo.test.sh`, where the README checks already live.
- The new blocks reuse `ci/readme-block.sh`.
- The admin sign-in copies `install-test.sh`'s cookie-jar lines inline. 8.1 recorded that the two scripts keep inline helpers, and a shared library is out of scope.
- The page test extends `seat-fixtures.spec.js` beside its sibling at :239.
- The document pins extend the two existing document tests.

### Measured (plan stage, arm64 Mac, 2026-12-14; throwaway stacks `ocr-8-3p-ipm`, each removed by the run's own cleanup; scratch clone of `cc85739`)

- **M1. The load form passes the IPM test.** The scratch clone's README block was `zpm "load /home/irisowner/repo/ocurush"`, the folder where `ci/ipm-test.sh` already copies the files. `ci/ipm-test.sh` passed in full:
  - the USER refusal and the UnknownUser `%All` refusal (before any step);
  - the success: first install 54, 47 and 49 s in three runs, second 20 to 21 s, identical state;
  - no viewer or grant, health 200 `{"status":"ok","version":"0.1.0","ready":true,"weatherMode":"live",...}`;
  - the Rush Week play-through and the fixture-3day reload.

  The final folder, `/home/irisowner/OcuRush`, differs only in its name (inference). The implement stage's run is the evidence.
- **M2. Task 2 on a package (local, Rush Week) install at day 0.** `GET /ocurush/api/lots/next/PART010?asOf=2026-12-11` with no credentials answered 200:
  `{"itemId":"PART010","asOf":"2026-12-11","minDays":21,"lot":{"uid":"6742eed0-28ce-41d8-9e13-4f691b079fe2","productId":"PART010","siteLocationId":"LOC-WARE-001","quantity":1804,"expirationDate":"2027-01-03T11:24:00Z","daysLeft":23}}`.
  This is the same answer `docs/api.md:104` gives for fixture-3day. `/ocurush/` answered 200 with no credentials. The Docker local install runs the same season (inference); task 8 checks it.
- **M3. The bug reports.** `gh issue view` on the public tracker `intersystems-community/sco-bug-reports` shows that issues 12, 13 and 14 were opened 2026-12-04 by the account that owns this repository's GitHub remote. They are open. 12 is the KPI issues 500, 13 the analysis left by a deleted issue, and 14 `CheckIssueAnalysisStatus`.
- **M4. The admin sign-in to the package dashboard (U-153).** In the scratch clone, a probe after `ci/ipm-test.sh`'s package checks made a `%All` user in `%SYS` with `Security.Users.Create` and a random password that was never printed (created: 1).
  - That user read the dashboard link with one cookie jar: 200, titled "Dashboard Viewer". A sign-out followed.
  - The same link with no credentials answered 200 with the login page and no "Dashboard Viewer" title.
  - So R8f states the sign-in as it was tested, and task 7 makes that probe part of the test.

### Claims (the README's facts and where they come from)

| Claim | Source |
|---|---|
| The idle minutes: 30 alone, 3 with someone waiting, 5 minutes and a one-minute notice. The queue holds 20 | `Config.cls:24-39`, `StoreSeat` (the same in every profile) |
| Each problem is a product issue raised by a KPI | AD-2. `docs/api.md` `real.issue.kpi` |
| The four tasks | AD-14. `Suppliers.cls`, `Game.cls:71`, `Weather.cls`, `BI/Dashboard.cls` |
| On-time score (U-51) | `Suppliers.cls:15-60`: the KPI's value in whole percent. Worded as U-51 gives it |
| Task 2 answer | M2. `Lots.cls:11` (21 days). `docs/api.md:89-104` |
| Restart starts a new game | `docs/api.md` "A restart" (8.2) |
| No sign-in on `/ocurush` and `/ocurush/api` | `Installer.cls:440` (AutheEnabled 64). M2 |
| The four stops | `PreflightWords` :126-139 |
| Verify: `Activate SUCCESS`, `Install: done`, health, a rerun changes nothing | `ci/ipm-test.sh:203-204`, step 4. M1 |
| IPM in `%SYS`, mapped globally | the spine's Stack row for IPM (8.1 M1) |
| Rush Week: 20 rows in six files, days, prefix, damp days | `docs/season-dataset.md:3-6,17-35,45-47,54-62` |
| One problem off per day, in recorded weather only | `PlayThrough.cls:124,736-746` |
| Embedded Python | the seven methods in Code Map |
| Demo: the forecast with a recorded fallback, no dashboard link, a new game for every player | AD-18. `Installer.StepWeather` (:403-418: live when the forecast service resolves the warehouse, else recorded). `Config.cls:148-151`. `docs/api.md` "The seat" |
| Image 6.5 GB, about 2.3 GB in use | `docs/handoff/platform-facts.md:13`. Unchanged README text |

### Decided in-stage

- **D1. The DW-226 sentences.**
  - (a) In the guide, after :95: "The play-through checks this in recorded weather only. In live weather a damp day can raise all three kinds, and nothing faults it." The phrase `a day that raises all three fails the play-through` stays.
  - (a2) In `season-dataset.md:62`: "In the recorded weather the play-through uses, every day keeps one of the three kinds of scene away: Monday to Wednesday raise a late truck and an expiring lot, Thursday and Friday a late truck and damp air. In live weather a damp forecast can bring damp air on any day."
  - (b) At :518-519: "A reload changes the active season but not the stack's installed `content/` folder, and the content gate plays that folder. Build the stack from the folder you are about to save, reload it with `ci/content-reload.sh` if it is not yet active, then run `ci/content-gate.sh`." In "Reloading a season", add: "A reload that passes leaves a new game at day 0, ready to play."
  - (c) A new "Before you save" sentence: "When a day's scenes are not ready after its advance, the play-through advances again, and the report then fails with `Day <d> of game <g> needed <n> more advance(s) before every scene was ready; a player's page does not advance again, so a player would have seen the scene fail.`"
  - (d) Another new sentence there: "A report that passes still fails the gates when a later effect was applied in no game: `ci/content-gate.sh` prints `4. the later effect of the option <id> was applied in no game; nothing was copied`, and `ci/gate.sh content` prints `content: <season>: the later effect of the option <id> was applied in no game`."
  - (e) At :480: "A change to the `design` object or to `dayZero` makes the game generate the season's rows again and load them, which is the slower path. A reload of another season, or a stack whose snapshot or product cubes are not current, takes it too."
  - (f) Check 10: "10. On each day, each kind that has a scene on that day has one whose only conditions are day conditions. The loader does not check a kind that has no scene on a day: an event of that kind then stops its advance with `The event <uid> matches no scene of the season <id>, so the day was not advanced.`"
  - The `<...>` stand for the values the code fills in. Check (c), (d) and (f) against the code's texts as they are on the final tree.
- **D2. DW-242: the README line plus the page change (U-150).**
  - The page change is small: about 10 lines in `main.js`, no new words, a test beside an existing one, and no change to the engine hash.
  - It does not keep the seat. A hidden tab still sends nothing (AD-10), and taking the seat again starts a new game. So the README line is still needed.
  - The kept result is read-only: the page is not seated, so it shows no game action.
- **D3. The IPM load form and its folder.**
  - `zpm "load /home/irisowner/OcuRush"` is the folder a `git clone` makes in the contest image's own user's home.
  - The test copies the files there and runs the line verbatim. So a README that names another folder fails the test. That is the pin.
  - The release form keeps today's filesystem-repository path in the test. So the owner's release-day swap keeps the test green (D9).
- **D4. Section order.**
  - The epic's nine items keep their relative order.
  - `## Install with IPM` and `## The online demo` go after the dataset section and before the bonus table. "Try a warehouse task" then follows the Docker launch directly, as the bonus criterion asks.
  - There is no separate "judges' tour" from the Contest Planner's draft. The TL;DR, R4 and R9 cover it, and smaller is better.
- **D5. No company name.** The TL;DR says "a gift-basket warehouse" and does not name the kit's company. The game's own text names no company (U-16), and that is the simplest consistent choice.
- **D6. The bonus rows claimed.**
  - Claimed: Build Your Own Dataset, Embedded Python, Docker Container Usage, IPM Package Deployment, Online Demo, and Find a Bug (M3; 12 and 13 claimed, 14 listed).
  - Empty: Business Intelligence Visualization (U-76), Implement an InterSystems Community Idea (none named), Complete the Survey, both articles and Video. Each of those is empty until it exists (D9).
- **D7. The task-2 answer is pinned.** `ci/install-test.sh` compares the live answer of the README's own line with the README's answer block, so the two cannot drift.
- **D8. The kept README install text.** The requirements paragraph, the build paragraph, the port override (both forms) and the removal command keep their words. The requirements move below the block, to follow the epic's order.
- **D9. The owner's release-day edits.** These are not done in this story.
  - (1) After `ocurush` is in the community registry, replace the `ipm-commands` line with `zpm "install ocurush"`, and delete R8's sentence that names the clone folder (R8b). `tests/ci/workflow.test.sh` and `ci/ipm-test.sh` accept the release form.
  - (2) Fill the Survey, First Article, Second Article and Video rows (Proof and `+`) when each exists. The teaser is never the Video row.
  - (3) Paste R1 into the Open Exchange listing.

### Decided in-stage (veto window)

The README's new public text, exact words. The implement stage uses these words. Where the final tree contradicts one, it corrects that one to the code and says so in its result.

- **R1, the TL;DR (also the Open Exchange listing text):**
  > **OcuRush** is a browser game built on InterSystems Supply Chain Orchestrator (SCO). You run a gift-basket warehouse through the holiday rush, one day at a time. Play the week before you work it.
  >
  > - **The three problems are the game.** A day can bring a late truck, stock close to its expiry date, or damp air on the way. Each one is a real issue that SCO raises from a KPI. Your choice completes the issue's workflow in SCO, and a choice with effects changes the warehouse data that later days play on.
  > - **The four contest tasks are in it:** a supplier on-time KPI, an API that names the next lot to pack, humidity alerts from a weather forecast, and a warehouse dashboard.
  > - **You can see what is real.** Every scene has a "What is real here" panel: the product's issue, the KPI that raised it, where each figure comes from, and the calls the game made to SCO.
  > - **Play it now** at https://demo.ocurush.com, in your browser, with nothing to install. One player plays at a time, and anyone else waits in a short queue.
  > - **Or install it** with one command: `docker compose up -d --build --wait`.
- **R2, the teaser (U-156, U-143):** `[Teaser (30 s)](https://www.youtube.com/watch?v=Ejkxns9Mv6c): made by the author with Google Gemini (Veo), AI-generated.`
- **R3, after the install command:** "When the command returns, open http://127.0.0.1:52773/ocurush/ in your browser to play. Restarting the container starts a new game." (The page asks for the seat by itself on load: `web/js/main.js:378`.)
- **R4, `## Try a warehouse task`:**
  - "Contest task 2 is an API that names the next lot to pack. With the game installed, ask it which lot of the part PART010 to pack next on the season's day 0, December 11, 2026. It needs no seat and no sign-in:"
  - The block `curl "http://127.0.0.1:52773/ocurush/api/lots/next/PART010?asOf=2026-12-11"`.
  - "It answers with the lot that expires first among those with more than 21 days left on that date:"
  - The block with M2's JSON on one line.
  - "Use your port in place of 52773 if you chose another. The game packs by the same rule."
- **R5, added to `## The warehouse dashboard`:** "The link opens the dashboard in a new tab, and the game tab sends nothing while it is hidden. Come back to the game tab within 30 minutes, or within 3 minutes if someone else is waiting for the seat: after that the seat ends. The game tab then still shows the season's result, and taking the seat again starts a new game." Also: "The supplier on-time figure is the product's on-time KPI value as the product rounds it."
- **R6, `## What is real here`:** "Every scene has a "What is real here" panel. It shows what the product holds for the scene: the issue and its status, the KPI that raised it with its value and thresholds, each figure in the scene and where it comes from (a product record or a rule of the game), the game's own rules that apply, and the calls the game made to the product, with their status and time. For damp air it also shows how the forecast was read: live from the National Weather Service, or from a recorded sample."
- **R7, `## Rush Week: the entry's own dataset`:**
  - "Rush Week is this entry's own dataset. It is five game days, Monday, December 14 to Friday, December 18, 2026, played from the contest's supplied data as of Friday, December 11."
  - "The season generator (`OcuRush.Season.Generator`) adds 20 rows to six of the supplied files, all with the prefix `RW`: four trucks with their lines and purchase orders, two lots and two firm orders. The supplied rows stay as they are."
  - "The season sets which trucks may slip, which lots cross the 21-day line on which day, and which days are damp."
  - D1 (a2)'s two sentences.
  - "[docs/season-dataset.md](docs/season-dataset.md) lists every row and every figure that moves."
- **R8, `## Install with IPM`:**
  - "On your own Supply Chain Orchestrator instance, OcuRush also installs as an IPM package. It needs IPM 0.10.11 (the InterSystems Package Manager), loaded in the namespace %SYS and mapped to every namespace with `zpm "enable -map -globally"`. In an IRIS terminal, in the namespace SC, run:"
  - The block.
  - (R8b) "It loads OcuRush from a clone of this repository in /home/irisowner/OcuRush. Give the folder you cloned to, one the instance can read."
  - (R8c) "The install has worked when IPM prints `Activate SUCCESS` with no `ERROR!` and the installer's lines end with `Install: done`. Then `/ocurush/api/health` on the instance's web port answers with `"status":"ok"` and `"ready":true`, and `/ocurush/` plays the game. Running the command again changes nothing."
  - (R8d, DW-246) "A package install serves the game's pages (`/ocurush`) and its API (`/ocurush/api`) without sign-in on the instance's own web port. The Docker install binds its port to 127.0.0.1. On your instance, anyone who can reach the web port can play the game and call its API."
  - (R8e, U-153) "The install stops before any of its steps, on purpose, in four cases: in a namespace other than SC, inside a transaction, when UnknownUser holds %All, and when the instance's web server is off or has no port. Its message says what to change."
  - (R8f, U-153) "A package install makes no viewer account. Open the dashboard at `/csp/sc/_DeepSee.UserPortal.DashboardViewer.zen?DASHBOARD=OcuRush/Warehouse.dashboard` on the instance's web port, and sign in with an administrator account of the instance."
- **R9, `## The online demo`:** "Play at https://demo.ocurush.com. There is nothing to sign in to. One player plays at a time, and up to 20 more wait in a queue. Every player starts a new game at the start of the season. While someone is waiting, the seat passes on after 3 minutes without activity, or after 5 minutes without a game action and a one-minute notice. The demo reads the humidity from the National Weather Service forecast for the warehouse, and from a recorded sample when the forecast cannot be read. It has no dashboard link. It shows the same score and supplier on-time figures on the board and on the result screen."
- **R10, `## Bonuses`:** "Bonus points this entry claims, in the contest's table." Then the table:
  - Build Your Own Dataset | "Rush Week, made by `OcuRush.Season.Generator` over the supplied data: see "Rush Week: the entry's own dataset" and `docs/season-dataset.md`" | +
  - Business Intelligence Visualization | (empty) | (empty)
  - Embedded Python | "Python methods fetch and read the weather forecast (`OcuRush.Engine.Weather`), generate the season (`OcuRush.Season.Generator`), and download and check the supplied data (`OcuRush.Install.Kit`)" | +
  - Docker Container Usage | "`Dockerfile` and `docker-compose.yml`: see "Install"" | +
  - IPM Package Deployment | "`module.xml`: see "Install with IPM"" | +
  - Online Demo | "https://demo.ocurush.com" | +
  - Implement an InterSystems Community Idea | (empty) | (empty)
  - Find a Bug in Supply Chain Orchestrator | "Reported by the author: [issue 12](https://github.com/intersystems-community/sco-bug-reports/issues/12) and [issue 13](https://github.com/intersystems-community/sco-bug-reports/issues/13), also [issue 14](https://github.com/intersystems-community/sco-bug-reports/issues/14)" | +
  - Complete the Survey, First Article on Developer Community, Second Article on Developer Community, Video | (empty) | (empty)
- **R11, ASSETS.md's teaser row** (task 2).
- **D1's six document sentences** are public text too, and are listed here for the same veto.

### Size

The plan fits one reviewed implement pass:
- the README and ASSETS.md;
- two document edits;
- about 10 lines of `main.js` and one Playwright test;
- three shell-test extensions;
- two clean-clone script changes.

There is no ObjectScript change and no report regeneration. No split is proposed.

## Verification

**Shared surfaces:**
- README.md, which these read: `ci/install-test.sh`, `ci/ipm-test.sh`, `tests/ci/repo.test.sh`, `tests/ci/workflow.test.sh`, `tests/e2e/dashboard.spec.js` (the password), `.github/workflows/amd64-install.yml` (the install block) and the installer's closing line (the section name).
- ASSETS.md: `web.test.sh`.
- The two content documents: their two tests.
- The seated page's behavior after the seat ends: `seat-fixtures.spec.js` (:239 must stay green).
- The unit total: 809, unchanged. No class is added or changed.

Every test added or changed passes on a fresh environment, in either order.

Every command runs in the foreground with `timeout: 600000`. On this machine the harness may move a call to the background after 180 s. Then wait for its completion notice, never start a second copy, and never end the turn while it runs. Its output goes to a file in the session scratchpad. Stacks are named `ocr-8-3-*`, with at most two `ocr-*` at once, each removed by its starter.

**Commands:**
- (loop) `bash tests/ci/repo.test.sh`, `bash tests/ci/workflow.test.sh`, `bash tests/ci/content-guide.test.sh`, `bash tests/ci/season-dataset.test.sh`, `bash tests/ci/web.test.sh`, `bash tests/ci/platform-facts.test.sh` -- expected: pass.
- (loop) `OCR_STORY_KEY=8-3 bash ci/e2e.sh browser e2e/seat-fixtures.spec.js e2e/phases.spec.js` -- expected: pass.
- (once) `OCR_STORY_KEY=8-3 bash ci/ipm-test.sh` -- expected: `ipm-test: ok`, with the load form, the admin line and the timings recorded.
- (once) `OCR_STORY_KEY=8-3 bash ci/install-test.sh` -- expected: pass, with the `task-2:` line.
- (once) `bash ci/gate.sh shell`, then `bash ci/gate.sh content`, then `bash ci/gate.sh paths`, with no `ocr-*` stack up -- expected: PASS. The content gate passing shows the engine hash is unchanged.
- (once) `OCR_STORY_KEY=8-3 bash ci/e2e.sh browser`, then `OCR_STORY_KEY=8-3b OCR_STACK_PROFILE=local bash ci/e2e.sh browser e2e/dashboard.spec.js` -- expected: pass.
- (once) Hermeticity: `e2e/seat-fixtures.spec.js` then `e2e/phases.spec.js`, and the reverse order, each on a fresh stack -- expected: pass.
- (once) The full unit suite on a fresh `ocr-8-3-u1`:
  - Split the `%UnitTest.TestCase` classes of `src/OcuRush/Test` into batches of about 100 tests, as 8.2b did in 9 batches.
  - Run each batch in one foreground call: `OCR_UNIT_STACK=ocr-8-3-u1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh`.
  - Expected: 809 declared and 809 passed.

**Pinning mutations** (each one run, red observed, reverted, and the tree confirmed unchanged with `git status --short`; recorded as a `mutation:` line):
- AC1: README rows Survey and Video swapped → `repo.test.sh` red. The teaser note's "the author" made "the owner" → red.
- AC2: the README's `ipm-commands` folder made `/home/irisowner/Elsewhere` → `ci/ipm-test.sh` red. The README's `task-2-answer` `daysLeft` made 24 → `ci/install-test.sh` red.
- AC3: the `ipm-commands` line made `zpm "install ocurush-x"` → `workflow.test.sh` red.
- AC4: the `seasonEnd` keep in `main.js` removed → the new `seat-fixtures.spec.js` test red. R5's "30 minutes" made "20 minutes" → `repo.test.sh` red.
- AC5: R8d removed → `repo.test.sh` red.
- AC6: the guide's (c) quote missing "more" → `content-guide.test.sh` red.
- AC7: the teaser row removed from ASSETS.md → `repo.test.sh` red.
- AC8: none of its own. It is a regression run.

Mutations run on the implemented tree (each applied, red observed, reverted from a copy, and the tree confirmed byte-identical with `cmp`):
- mutation: AC1, README rows Complete the Survey and Video swapped -> `tests/ci/repo.test.sh` red (the bonus table check).
- mutation: AC1, the teaser note's "the author" made "the owner" -> `tests/ci/repo.test.sh` red (the teaser check).
- mutation: AC2, the `ipm-commands` folder made `/home/irisowner/Elsewhere` -> `ci/ipm-test.sh` red ("the install in USER did not say to run it in the namespace SC").
- mutation: AC2, the `task-2-answer` `daysLeft` made 24 -> `ci/install-test.sh` red ("the README's task-2 answer is not what its command answers").
- mutation: AC3, the `ipm-commands` line made `zpm "install ocurush-x"` -> `tests/ci/workflow.test.sh` red.
- mutation: AC4, the `seasonEnd` keep in `web/js/main.js` removed (`reply = r.body;` always) -> the new `seat-fixtures.spec.js` test "a seat that ended on the season result keeps the result..." red.
- mutation: AC4, R5's "30 minutes" made "20 minutes" -> `tests/ci/repo.test.sh` red (the figures check, naming SEATIDLEALONE).
- mutation: AC5, R8d removed from the IPM section -> `tests/ci/repo.test.sh` red (the IPM sentences check).
- mutation: AC6, the guide's (c) quote made "needed <n> advance(s)" (missing "more") -> `tests/ci/content-guide.test.sh` red (the re-advance quote check).
- mutation: AC7, the teaser row removed from ASSETS.md -> `tests/ci/repo.test.sh` red (the teaser check).
- mutation: AC2/AC5, the administrator check's title expectation in `ci/ipm-test.sh` step 4c made `Dashboard Viewer X` -> `ci/ipm-test.sh` red ("the package install's dashboard page is not titled 'Dashboard Viewer' for an administrator account"). File restored from a copy, byte-identical.
- mutation: no_video_file broken-copy variant (a listed `media/trailer.mp4`) -> `tests/ci/repo.test.sh` check "a video file in the listing is found" passes only because the check fails on it.
- Release form run once: the README's `ipm-commands` line made `zpm "install ocurush"` (restored from a copy, byte-identical) -> `ci/ipm-test.sh` passed (`ipm-test: ok, elapsed=49 second=20`), through the filesystem-repository branch.

QA stage (each mutation applied to the real file, red observed, the file restored from a copy and the tree confirmed unchanged with `cmp` and `git status --short`):
- mutation: AC1, the Online Demo row's `+` removed in `README.md` -> `tests/ci/repo.test.sh` red ("the row 'Online Demo' has a proof and no '+'"). The Rush Week figures check (QA, new) is pinned by nine broken copies (days, last day, day 0, prefix, row total, trucks, damp days, and two seasons with another Wednesday or four days).
- mutation: AC2, the README's `task-2-commands` asking `PART011` in place of `PART010` -> `ci/install-test.sh` red ("the README's task-2 answer is not what its command answers"; the stack was removed).
- mutation: AC3, `ipm-commands` made `zpm "load /home/irisowner/ocurush"` -> `tests/ci/workflow.test.sh` red.
- mutation: AC4 (page), the `seatEnded && showsResult(reply)` clause removed from `render` in `web/js/main.js` -> `seat-fixtures.spec.js` "a seat that ended on the season result keeps the result..." red (the result is not visible). A second mutation, `showsResult` always true (every phase kept) -> the sibling "a seat that ended shows its line and Join..." (:239) red (the game area is not empty), which pins "every other phase still empties the game area".
- mutation: AC4 (README), each of `QUEUECAP`, `SEATIDLEWAITING`, `SEATIDLEALONE`, `SEATACTIONIDLE` and `SEATNOTICE` raised in a scratch copy of `Config.cls` (never in `src/OcuRush`) -> `readme_figures` fails naming that parameter; with the real `Config.cls` it passes. The test reads the parameter from the class file.
- mutation: AC5, "inside a transaction, " removed from R8e -> `tests/ci/repo.test.sh` red (the IPM sentences check).
- mutation: AC6 (d), the printed line of `ci/content-gate.sh` ("applied in no game" made "applied in nowhere") -> `tests/ci/content-guide.test.sh` red ("'Before you save' does not give '4. the later effect of the option <id> was applied in nowhere; nothing was copied'"); the same for `ci/gate.sh` ("no game" made "no run"). Before the QA edit the test read the script's line with its words fixed in the pattern and went red as "the line was not read"; the pattern now reads the words from the script.
- mutation: AC6 (f), the guide's quote in check 10 ("so the day was not advanced" made "so the day did not advance") -> `tests/ci/content-guide.test.sh` red (check 10 does not quote the fault of `Advance.cls:207`).
- mutation: AC6 (a2), "In the recorded weather the play-through uses, every day keeps" made "In every weather, every day keeps" in `docs/season-dataset.md` -> `tests/ci/season-dataset.test.sh` red. The clause "Monday to Wednesday raise a late truck and an expiring lot" made "Monday to Tuesday" went unnoticed (27 passed) before the QA edit; the new `kinds_away_agree` check, which builds the sentence from the season's weather samples, now fails it.
- mutation: AC7, the `nws-2026-12-07.json` row removed from `ASSETS.md` -> `tests/ci/repo.test.sh` red ("ASSETS.md does not name the weather sample content/weather/nws-2026-12-07.json").
- mutation: `ci/readme-block.sh`, its name check turned off -> `tests/ci/workflow.test.sh` stayed green (48 passed) before the QA edit, because the old refusal test asked for a name no README marks and the reader failed on "no block" anyway. The four new fixtures (a marked block named with a space, a slash, a semicolon, and one that begins with a digit) go red (4 failed) with the check off.

Files created or changed by the QA stage (QA):
- `tests/ci/repo.test.sh` (QA): `readme_rushweek` with `number_word` and `day_phrase`, one check on the real README and season, nine broken copies.
- `tests/ci/workflow.test.sh` (QA): `odd_name_refused`, four checks for a block name the reader must refuse.
- `tests/ci/content-guide.test.sh` (QA): the two gate-line patterns read the words from the scripts.
- `tests/ci/season-dataset.test.sh` (QA): `kinds_away_agree` and `day_phrase`, one check and three broken copies.

QA runs (the dev slot was not used; stacks `ocr-8-3-qa-*` were removed by their starters):
- Hermeticity, reverse order, on one fresh stack `ocr-8-3-qa-rev`: `e2e/phases.spec.js` alone 80 passed, then `e2e/seat-fixtures.spec.js` alone 35 passed. Forward order, `OCR_STORY_KEY=8-3-qa bash ci/e2e.sh browser e2e/seat-fixtures.spec.js e2e/phases.spec.js` on a fresh stack, after the QA edits: 115 passed.
- Shell suites after the QA edits: repo 83, workflow 52, content-guide 98, season-dataset 31, web 23, platform-facts 7, all passed.
- `ci/ipm-test.sh` step 4c read for secret handling (no change): the password is made with `od` from `/dev/urandom` into a shell variable, goes to the instance on a session's standard input and to curl on its `-K -` standard input (never in an argument), no failure message holds it, and the cookie jar and body files are in the scratch folder, which the exit trap removes. The user lives in the throwaway container (`ci/ipm-compose.yml` has no volume), so it is removed with the stack on success, on a failed check and on INT or TERM; the script also deletes it by name on success.

Code review (each mutation applied to the real file, red observed, the file restored from a copy and the tree confirmed unchanged with `cmp`, `git status --short` and `git diff --stat`):
- mutation: AC4 (README), R5's sentence "The game tab then still shows the season's result, and taking the seat again starts a new game." removed from `README.md` -> `tests/ci/repo.test.sh` red ("README's dashboard section holds R5's sentences ...").
- mutation: AC1, the Find a Bug row made `| Find a Bug in Supply Chain Orchestrator | | |` -> `tests/ci/repo.test.sh` red ("the row 'Find a Bug in Supply Chain Orchestrator' is not claimed"). The Online Demo row's proof removed with its `+` kept -> red, now named "the claimed row 'Online Demo' has no proof".
- mutation: AC5/D9, the `ipm-commands` line made `zpm "install ocurush"` with R8b kept -> `tests/ci/repo.test.sh` red ("the block is the release form and the section still says to load from a clone").
- mutation: AC3 (`ci/readme-block.sh`), the name check turned off (`true || {`) -> `tests/ci/workflow.test.sh` red, 6 failed (space, slash, semicolon, leading digit, `ipm.*`, `Task-2`).
- mutation: AC6 (b), the guide's "A reload that passes leaves a new game at day 0, ready to play." changed -> `tests/ci/content-guide.test.sh` red (reload phrases).
- mutation: AC6 (a2) after the helpers moved to `tests/ci/lib.sh`, "Monday to Wednesday raise" made "Monday to Tuesday raise" in `docs/season-dataset.md` -> `tests/ci/season-dataset.test.sh` red (kinds of scene); the README's "Thursday and Friday a late truck and damp air" made "Wednesday and Friday ..." -> `tests/ci/repo.test.sh` red (Rush Week damp days).
- Runs after the review's patches: shell suites repo 91, workflow 53, content-guide 99, season-dataset 31, web 23, platform-facts 7, and every other `tests/ci` suite that sources `lib.sh` (api-docs 45, build 19, content-gate 86, content-reload 29, demo 28, e2e 18, gate 8, host-timings 60, local-paths 23, package 19, stack-cap 14, stack 65, unit-test 13), all passed. `OCR_STORY_KEY=8-3cr bash ci/ipm-test.sh`: `ipm-test: ok, elapsed=47 second=21`, the load form, step 4c's administrator line; no secret in the output; the stack was removed.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** The README is rewritten in the order the epic gives (TL;DR with the teaser line, Install, Try a warehouse task, the dashboard, What is real here, Rush Week, Install with IPM, the online demo, Bonuses). Its Docker, task-2 and IPM blocks are run verbatim by the clean-clone scripts; its idle minutes and queue size are read from `Config` by `tests/ci/repo.test.sh`. ASSETS.md lists the teaser. The two content documents carry D1's six corrections, pinned to the code's own fault texts. The game tab keeps the season's result when the seat ends on it. No file under `src/OcuRush` changed. No R-text (R1 to R11, D1) needed correcting to the code.

**Files changed.**
- `README.md`: the rewrite; the `ipm-commands` block holds `zpm "load /home/irisowner/OcuRush"`; new blocks `task-2-commands` and `task-2-answer`.
- `ASSETS.md`: the teaser section and the widened opening sentence.
- `docs/content-guide.md`, `docs/season-dataset.md`: D1 (a) to (f), (a2).
- `web/js/main.js`: keeps a `seasonEnd` reply when the seat ends on it (DW-242, U-150).
- `tests/e2e/seat-fixtures.spec.js`: the new test beside the one at :239.
- `ci/install-test.sh`: the task-2 check and its `task-2:` line, with JSON guards.
- `ci/ipm-test.sh`: the load form copies to `/home/irisowner/OcuRush`; the release form keeps the repository path; new step 4c, an administrator opens the package dashboard.
- `ci/readme-block.sh`: header lists the new blocks; the name check now allows digits (needed by `task-2-*`).
- `tests/ci/repo.test.sh`, `tests/ci/workflow.test.sh`, `tests/ci/content-guide.test.sh`, `tests/ci/season-dataset.test.sh`: the new pins and broken-copy variants.

**Review findings (this pass).** 26 triage rows from four layers: patches applied 4 (1 medium, 3 low: the task-2 JSON guards; the guide's sentence join; the step-4c mutation line; the `no_video_file` variant), deferred 0 (the frontmatter `deferred:` list is unchanged), every rejected finding with its reason in `## Review Triage Log`. Follow-up review recommended: false (one medium patched, no high).

**Verification.**
- Unit totals: 809 declared, 809 passed, 0 failed (9 batches on `ocr-8-3-u1`: 100, 100, 100, 100, 95, 91, 93, 95, 35). No class changed.
- `ci/install-test.sh` (final run, after the patches): `ok, elapsed=71`; `task-2: the README's command answered 200 and the README's answer`.
- `ci/ipm-test.sh`: `ok, elapsed=48 second=20` with the load form (`clone: the tracked files are at /home/irisowner/OcuRush and no repository is registered`), the USER and UnknownUser `%All` refusals fired, identical state on the second install, rush-week play-through 81 s and fixture-3day 42 s. The admin line: "an account of the instance with %All opens /csp/sc/_DeepSee.UserPortal.DashboardViewer.zen?DASHBOARD=OcuRush/Warehouse.dashboard (200, 'Dashboard Viewer'), signs out, and the link without credentials does not open it; the account is removed". A second run with the release-form line passed too (`elapsed=49 second=20`). The random password was never printed (the full output was checked).
- Browser suite: 211 passed (full); `seat-fixtures` + `phases` 115 passed, `seat-fixtures` alone 35, `phases` alone 80; the local-profile `dashboard.spec.js` 2 passed.
- Shell suites after the patches: repo 73, workflow 48, content-guide 98, season-dataset 27, web 23, platform-facts 7, all passed.
- Gates: `ci/gate.sh shell`, `content` and `paths` PASS (content run on the implemented tree before the review patches, which touch no engine or content file; the engine hash is unchanged).
- Hermeticity: `seat-fixtures` and `phases` each alone on a fresh stack and combined, all green (Playwright orders files alphabetically; no reverse-order run was forced).
- Mutations: every `mutation:` line is under `## Verification`.

**Residual risks.** The release-day swap (D9) is the owner's; both forms are green in `ci/ipm-test.sh`. The README's Rush Week figures and wording pins are checked against the docs, not against the season code.
