---
title: "Story 4.5b: The packing line's baskets hold the drawn products"
type: 'feature'
created: '2026-12-09'
status: 'done'
baseline_revision: '1d22c30d5112dc778abd61cdb0d4d74f7c768a69'
baseline_commit: '1d22c30d5112dc778abd61cdb0d4d74f7c768a69'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/docs/art-direction.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** The day's board picture (`packing-line`) shows gift baskets filled with a red apple, a snowy cookie and a pine sprig, the kit's default filler. The board does not show the products the season is about, even though Story 4.5 drew them.

**Approach:** Owner decision U-102, option 1. Every basket in `web/art/packing-line.js` gets contents through the kit's `basket(x, y, scale, contents)`: small versions of 4.5's candy cane, gingerbread cookie and chocolate Santa. The chocolate Santa moves from its item module into the kit as a part, so it is shared and not copied. The `packing-line` alt text names the products. The existing art checks are extended: a new board test, the ruled alt, and the tree pin for `packing-line` only.

## Boundaries & Constraints

**Always:**
- Reuse 4.5's kit parts `candyCane()` and `gingerbread()`. Add `chocolateSanta(x, y, scale)` to `web/art/kit.js`, made of the shapes now in `chocolate-santa.js` (moved, not copied), and have that module draw through it. Its look in the badge stays the same (Rule 2).
- Flat cut-paper, paint by class and tokens only. No new token or paint class is expected, because the parts reuse 4.5's `.cane`, `.dough`, `.icing`, `.choc*`, `.rack`, `.skin`, `.red-fill` and `.pine`. `web.test.sh` stays green.
- Each product reads as its product at the board's size. This is checked by eye on a render kept in the scratchpad, and by a size floor in Playwright.
- The `season-result` tree, its pin, the one empty place on the line, the workers, lamps, pallet and boxes stay as they are.
- Failure output holds ids, keys and counts only, never an alt text or a page text.

**Never:**
- No change to `content/`, `src/`, `GET /state`, `state-shape.json`, `docs/api.md`, `WORDS`, `view.js`, `art.js` or any page element. No change to `docs/art-direction.md` or `ASSETS.md`: the row already names `packing-line` and `kit.js`.
- No visual-regression or screenshot comparison, and no art polish beyond the ACs (Contest Planner directive).
- No copied part. If a part does not read at board size, change its position or scale in the basket. A simpler variant, if one is needed, is an option of the same kit part.
- No third-party asset, font or package.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Board drawn | `state-outcome` (board not null) | `[data-key="board"]` figure `packing-line`: every basket (a `g` with a direct `path.handle` child, 7 of them) has exactly three direct `g` children, holding `.cane`, `.dough` and `.choc` once each, and no direct `circle` (the old filler) | none |
| Product size | the desktop project, 1280x800 | each of those 21 product groups renders at least 12 CSS px tall | the test lists basket index and part class |

</intent-contract>

## Code Map

- `web/art/packing-line.js` -- l.24: four line baskets `basket(x, 198, 1.9)`. l.28: three pallet baskets at scale 1.5, 1.5 and 1.4. All seven draw the default filler today.
- `web/art/kit.js` -- l.136-151 `basket(x, y, scale, filled = true)`: an array draws the trees in basket units (width 19, rim at -10), between the body and the front ribbon; the default branch has no caller after this story and stays (Decided 3). l.154 `candyCane` (foot at x, y; 61 tall at scale 1). l.173 `gingerbread` (middle at x, y, wrapped in `translate(x y) scale(s) translate(-48 -47)`): the pattern for the Santa part.
- `web/art/chocolate-santa.js` -- l.8-22: the figure's shapes, in badge units. The shadow ellipse (l.6) is the badge's and stays in the item.
- `web/art/gift-basket.js` -- the working example of contents in basket units (`candyCane(-8.5, -9, 0.16)`, `gingerbread(0.5, -13.3, 0.115)`).
- `web/art/catalog.json` -- the `packing-line` entry (l.22).
- `tests/e2e/art.spec.js` -- header l.1-8; ruled alts l.116-131 (`packing-line` l.121); `expectDrawn` and "the day board shows packing-line" l.142-206 (wiring, token paint, more than 20 shapes); tree pin `EARLIER` l.365-380 (title "...the trees they were before the item pictures"); gift-basket contents l.382-391; live season l.512-573, whose `expectPicture('[data-key="board"]', 'packing-line')` checks the svg and the catalog alt.
- `tests/playwright.config.js` -- desktop 1280x800 (where `art.spec.js` runs), tablet 820x1180.

## Tasks & Acceptance

**Execution:**
1. `web/art/kit.js` -- Add `chocolateSanta(x, y, scale)`: the shapes of `chocolate-santa.js` l.8-22, in a group with `translate(x y) scale(s) translate(-48 -48)` (middle at x, y). Give it a doc comment like its siblings.
2. `web/art/chocolate-santa.js` -- `item(<the shadow ellipse>, chocolateSanta(48, 48, 1))`. The shapes stay the same and in the same order, inside one wrapper group whose transform is the identity.
3. `web/art/packing-line.js` -- All seven baskets get the same three contents from one local helper: a candy cane, a gingerbread cookie and a chocolate Santa, side by side and rising above the rim. Start from `gift-basket.js`'s placements (the Santa where its wrapped box stands) and tune them in the render check. Update the header comment.
4. `web/art/catalog.json` -- The `packing-line` alt becomes R-1's text.
5. `tests/e2e/art.spec.js` -- Extend (R-2):
   - (a) the ruled-alt test takes R-1's `packing-line` text;
   - (b) `EARLIER['packing-line']` takes the new tree's JSON length and sha-256, while `season-result`'s line stays byte for byte; reword the test title and comment to "the trees pinned for them", because "before the item pictures" no longer holds;
   - (c) add, in "each picture is drawn", the test "the day board's baskets hold the candy cane, the gingerbread cookie and the chocolate Santa". It opens `state-outcome` and checks the Matrix rows "Board drawn" and "Product size" in the page's DOM: at least 7 baskets; per basket, the three content groups and no direct `circle`; each content group's `getBoundingClientRect().height` at least 12;
   - (d) update the header comment.

**Acceptance Criteria:**
- AC1 (contents): Given the final tree, when the board draws `packing-line`, then every basket holds the candy cane, the gingerbread cookie and the chocolate Santa from the kit parts, and none holds the old filler (5c).
- AC2 (readable): Given the desktop viewport, when the board is drawn, then each product is at least 12 CSS px tall (5c), and the render check reads each as its product (manual).
- AC3 (alt): Given the catalog, when the ruled-alt test runs, then `packing-line`'s alt equals R-1 byte for byte, and the other eight alts are unchanged (5a).
- AC4 (pins): Given the final tree, when the pin test runs, then `packing-line` matches its new pin and `season-result` matches its 4.5 pin, which is unchanged (5b).
- AC5 (integration, live): Given a real `ocr-4-5b-*` stack, when a season is played to its result, then each settled board shows the `packing-line` svg labeled with the new alt (the existing live season test).
- AC6 (art only, none weakened): Given the final tree, when `git diff --name-only` is read, then it holds only the Task 1-5 files and this spec. `web.test.sh` and the regression specs pass, the chocolate-santa badge test stays green, and no assertion is loosened.

### Review Findings

Code review, 2026-12-09: four layers (blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor), 10 rows, no high and no medium. Each patch below is low, has low fix-risk, is in-story and spec-clear.
- [x] [Review][Patch] The badge test finds the identity wrapper by its transform alone and lifts it out, so an opacity, filter or class added to the kit part's wrapper would change the badge while the test stays green [tests/e2e/art.spec.js:409]
- [x] [Review][Patch] The file header and the `BADGE` comment do not name the badge test, and do not say who updates its line [tests/e2e/art.spec.js:1-9, 402]
- [x] [Review][Patch] The narrow-screen placeholder test still uses `season-result`, which is no longer the longest alt. The new `packing-line` alt (195 characters) fits at 320 px (review probe), but no test holds it [tests/e2e/art.spec.js:265]

Rejected:
- verification-gap: QA's badge test is uncommitted. `false`: review stages never commit; the lead commits QA's file after this stage.
- acceptance-auditor: the badge pin test goes beyond R-2. `false`: R-2 rules on changes to the 4.4 and 4.5 tests, and none is weakened. The QA test adds a guarantee, and its `mutation:` line is under the QA-stage results.
- verification-gap + acceptance-auditor: the spec still says the badge tree is not pinned (R-2, the residual risks line, the implement triage reasons). `low`, rejected because the fix is a spec edit. This note records that QA's test now pins the badge shapes.
- edge-case-hunter: the 12 px floor is checked at 1280x800 only. `low`, by-design: AC2 and Decided 5 bind the desktop viewport.
- edge-case-hunter: `basket()`'s default filler has no caller. `low`, by-design: Decided 3 keeps it as documented kit behavior.

## Spec Change Log

- 2026-12-09 (lead, spec validation): R-1/R-2 kept (veto U-104); R-3 decided. See `### Lead rulings`.

## Review Triage Log

### 2026-12-09 - Review pass
- verdicts: 21 findings - high 0, medium 0, low 19, false 2, maybe-false 0; 1 patched (comment only), 20 rejected as spec-bound, art polish or theoretical
- findings:
  - Blind 1 `[low]` `[reject]` the 12 px floor depends on the viewport; only 1280x800 is checked - the spec fixes the floor at the desktop project (Decided 5); the 820x1180 render was viewed by eye; a narrow-viewport case is beyond the ACs.
  - Blind 2 `[low]` `[reject]` the chocolate-santa badge tree is not pinned (the new identity wrapper group) - the intent limits the pin to `packing-line` ("the tree pin for `packing-line` only"); the badge look is shown by the recorded Node check against `aab29e8`; adding a pin changes the ruled test surface.
  - Blind 3 `[low]` `[reject]` the cane overlaps the cookie and the Santa's bobble passes the rim by about 0.2 unit - cut-paper overlap is allowed, no AC bounds it, the render check read each product; further tuning is art polish (planner directive).
  - Blind 4 `[low]` `[reject]` the pin is a change-detector and loses meaning - the pin and its reworded title are R-2 as ruled (veto U-104); the behavior test is the separate guard.
  - Blind 5 `[low]` `[reject]` no z-order check of contents against the front band - the pinned tree hash fixes the order; the kit's array branch already draws contents between body and ribbon.
  - Blind 6 `[low]` `[patch]` the header comment line in `art.spec.js` runs past the wrap width - re-wrapped the sentence in the header (comment only).
  - Edge 1 `[low]` `[reject]` "at least 7 baskets" and presence-only class check - Task 5c words the test as "at least 7 baskets"; the matrix's "once each" is read as present per group (implement note).
  - Edge 2 `[false]` `[reject]` no visibility wait before measuring heights - `locator.evaluate` waits for the svg to attach and the test passed in both orders on a fresh stack; the board has only an opacity fade, which does not change the box.
  - Edge 3 `[low]` `[reject]` the Santa clips the cookie and hangs past the rim - same as Blind 3 (art polish; the render shows the three products side by side).
  - Edge 4 `[low]` `[reject]` the product bases sit in front of the basket body below the rim - the same placement as `gift-basket.js`; no AC on it; the render reads.
  - Edge 5 `[low]` `[reject]` narrow viewports are not covered - same as Blind 1.
  - Edge 6 `[false]` `[reject]` an `svg > .choc` selector would break on the new wrapper group - a grep of `web/theme` and `web/js` finds no `svg >` selector, and `web.test.sh` and the badge wiring test are green.
  - Gap 1 `[low]` `[reject]` the badge's own call arguments and its shadow are not pinned - same as Blind 2 (spec-bound; the Node check is the stated evidence).
  - Gap 2 `[low]` `[reject]` the size floor measures bounding boxes only, so overlap or occlusion passes - same as Blind 3; the floor is the automated half of AC2, the render is the other.
  - Gap 3 `[low]` `[reject]` the pin table is still named `EARLIER` - Task 5b names `EARLIER['packing-line']`; a rename is cosmetic.
  - Gap 4 `[low]` `[reject]` `basket()`'s default filler branch has no caller and no test - kept by Decided 3.
  - Intent 1 `[low]` `[reject]` the test asserts at least 7 baskets, not exactly 7 - same as Edge 1.
  - Intent 2 `[low]` `[reject]` the test fixes the class order cane, dough, choc - stricter than the intent, and the order is the drawn order; no harm.
  - Intent 3 `[low]` `[reject]` "reads as its product" is covered by the floor and a scratchpad render that is not in the diff - by design (Decided 6).
  - Intent 4 `[low]` `[reject]` the badge tree gains an identity wrapper group - same as Blind 2; R-2 names this.
  - Intent 5 `[low]` `[reject]` the alt is checked through the catalog, and the live season checks the figure label - AC3 and AC5 as written.

## Design Notes

### For the lead's ruling (veto window; planned in full, built as written unless vetoed)
- **R-1, public text: the new `packing-line` alt**, replacing the 4.4 text:
  > Workers pack holiday gift baskets of candy canes, gingerbread cookies and chocolate Santas along a lit packing line at the end of the day, with one place on the line still waiting for its basket.
  It keeps 4.4's "what is wrong" clause (the empty place) and names only what is drawn: one sentence, US English, ASCII, no digit (passes the catalog regex). No other public text changes.
- **R-2, changes to 4.4/4.5 tests and guarantees beyond the pin and the alt:** the pin test's title and comment are reworded (5b), because the old wording would be false for `packing-line`. `chocolate-santa.js` draws through the new kit part, so its tree (not pinned) gains one identity wrapper group; its look is unchanged and its catalog, badge and wiring tests stay green. New guarantee: the 12 px size floor on the board's products (5c). None is weakened.
- **R-3, art direction:** no departure. The products are rule 6's "the products themselves"; the red stripes and buttons replace the red apples, so the board's warm accents stay as they are (rule 3). "Readable at 48 pixels" binds item badges; the board's products follow the AC's "readable at the board's size".

### Lead rulings (spec validation, 2026-12-09, unattended run; policy d15df50a7)
- **R-1 the new `packing-line` alt and R-2 the named test changes: kept as written** (veto U-104). **R-3:** no departure (decide).

### Decided in-stage (each reversible inside this story)
1. Epic context reused: valid, and no planning file is newer than it. Continuity is from 4.5 (`done`).
2. All seven baskets (line and pallet) get the products, because the filler is in all of them. They all hold the same three, so the picture stays simple.
3. `basket()`'s default filler branch stays: it is documented kit behavior, and removing it is a kit change outside the ACs.
4. The Santa part is anchored at its middle, like `gingerbread`, so the badge call is the identity.
5. Size floor: 12 CSS px at 1280x800 (inference; at about 1.6 px per unit the expected heights are 20-30 px). If a measured height is lower, the drawing changes, never the floor.
6. The render check is a scratchpad screenshot of the board figure at 1280x800 and 820x1180, viewed once and never committed or compared.
7. The test is DOM-side, which anchors it to the drawn board. Tree identity is already covered by the wiring check and the pin.

### Governing ADs (Rule 6)
- **AD-11:** art through the catalog, tokens only, one module per id; the alt text lives in the catalog.
- **AD-9:** no state shape, route or page change; the page holds no product knowledge.
- **AD-12:** only `ocr-4-5b-*` stacks; the slot is not touched.
- **Conventions:** Public text (R-1); Output (ids and counts only).

### Integration (Rules 1-2)
- **Consumes:** 4.5's `candyCane`, `gingerbread`, `basket(..., contents)` and the chocolate Santa's shapes; 4.4's catalog, `art.js` and checks.
- **Integration AC:** AC5. The real stack's board shows the redrawn `packing-line` with its new alt. No new loader, module kind or page element is added.
- **Consumed-by:** `packing-line.js` and `chocolate-santa.js` (the new `chocolateSanta` part). No later story is named.
- **Extend, don't copy:** `chocolateSanta` is moved, not copied. 5c sits beside `expectDrawn` and reuses `open` and `FIGURE`.

### Ledger (Rule 17)
- Inbox empty.

## Verification

Run from the repository root (the working directory the spawn prompt names), and check first that `git rev-parse --show-toplevel` equals it.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`, and nothing that mutates a remote or triggers CI. Never read or write `_bmad-output/unattended`, never run `_bmad/scripts/unattended-inbox.sh`, and never read or grep `deferred-work.md`.
- Never `rm` a computed path (Rule 22). Read each document once (Rule 13).
- Every command runs in the foreground with `timeout: 600000`, one spec, suite or filter per call, and each call finishes under 150 s. Never send two test-runner calls in one message. Never use `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once. Pass all of this, with the working directory, to every subagent.
- **Host guard:** before each `ci/stack.sh up`, time `docker ps`. If it takes more than 10 s, or an `up` times out, start nothing more and report it, with no retry. A `401` or "OAuth token revoked" means stop and report.
- State-changing work runs only on `ocr-4-5b-*` stacks this run starts and removes, at most two at once, on 127.0.0.1. The slot `c50-rush-a` (`ocurush-slot-a`, `SC`) is for read-only probing only.
- 🔒 Never print a credential value, a seat token, an engine-log row's text, a capture's text, a failed assertion's text or a product error text. Print counts, booleans, codes and seconds. Send each run's output to a file under `/private/tmp/claude-501/s/052536197376/scratchpad/`, in the folder `impl-4-5b/` (QA: `qa-4-5b/`; review: `cr-4-5b/`). Print only `grep -E '^ +[0-9]+ (passed|failed|flaky|skipped)'` and the failing titles from `grep -E '^ +[0-9]+\) '`.

**Shared surfaces:** the `packing-line` alt and tree pin, which `art.spec.js` reads; the stack's one seat and queue (the live test clears it before and after, and takes its own).

Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (once) `time docker ps`, then `bash ci/stack.sh up 4-5b e2e`. Copy page files in with `docker compose -f docker-compose.yml -p ocr-4-5b-e2e cp web/<f> iris:/opt/ocurush/web/<f>`. Gate evidence comes from a stack built from the final tree.
- (loop) `bash tests/ci/web.test.sh > <scratch>/impl-4-5b/web.txt 2>&1; echo rc=$?`.
- (loop) `art.spec.js` in three calls, `OCR_E2E_STACK=ocr-4-5b-e2e bash ci/e2e.sh browser e2e/art.spec.js <filter> > <scratch>/impl-4-5b/art-<n>.txt 2>&1; echo rc=$?`, with the filters `--grep-invert "live"`, `-g "the game plays when the art fails"` and `-g "a live season"`.
- (once, final tree) Regression, one call each, the same way: `frame`, `motion`, `phases` (about 2.1 min), `seat`, `season`, `board-null`, `tablet` and `heartbeat`. No contract spec, unit batch or content gate is run, because no route, shape, `content/` or `src/` file changes.
- (once) Hermeticity: build a fresh `ocr-4-5b-f2` from the final tree, after removing `e2e` if two stacks are up. Run the three `art` calls forward, then in reverse, one call each, all green. Then remove `f2`.
- (once) With no `ocr-*` stack up, one call each: `bash ci/local-paths.sh`; `bash ci/gate.sh paths` (`PASS paths`); last, `bash ci/gate.sh shell` (`PASS shell`; about 150-230 s, once, never re-submitted).
- (once) **Mutations (Rule 19):** back up, mutate (the stack's copy for the page-side 5c and live checks; the repo file for the Node-side 5a and 5b), observe red, restore with `cp`, and check that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC1: one line basket back to `basket(x, 198, 1.9)` -> 5c red;
  - AC2: the Santa's scale in the basket x0.25 -> 5c red at the size floor;
  - AC3: one word of the `packing-line` alt -> 5a red;
  - AC4: one `packing-line` coordinate changed -> 5b red;
  - AC5: the stack's served `catalog.json` `packing-line` alt changed -> the live season red at the board;
  - AC6: a literal color (`'#D9483B'`) added to `packing-line.js` -> `web.test.sh` red (literal-color rule). The chocolate Santa's unchanged look is shown by the Node check below, not by a mutation, because the wiring test compares the DOM with the module's own tree.

**Manual checks:**
- Render check (Decided 6): screenshot `[data-key="board"] figure` on `state-outcome` at 1280x800 and at 820x1180, into `<scratch>/impl-4-5b/`, and look at it. Each basket shows a striped cane, a person-shaped cookie and a molded Santa, each readable as its product.
- Node, once: import `chocolate-santa.js` at `aab29e8` (from a scratch copy of `web/art/` at that commit) and the final one. Walking each tree's shapes in order, without the identity group, gives the same list. Record the result here.
- `git diff --name-only` (with untracked files) holds only the Task 1-5 files and this spec: no `content/`, `src/`, `docs/`, `ASSETS.md`, `view.js`, `art.js`, `_bmad/` or `irislib/` file. There is no non-ASCII byte in the changed files (Rule 14).
- At the end, `ci/stack.sh names` lists no `ocr-4-5b-*` project.

**Implement-stage results (2026-12-09):**
- Final tree: `web.test.sh` 23 passed, 0 failed. `art.spec.js` on `e2e` and again on the fresh `f2`, forward and in reverse: 32 + 4 + 1 passed each way. Regression on `e2e`: frame 29, motion 5, phases 94, seat 3, season 1, board-null 1, tablet 1, heartbeat 1, all passed. `ci/local-paths.sh` and `gate.sh paths` pass. `gate.sh shell` not run (the parent runs it). No non-ASCII byte in the changed files. `ci/stack.sh names` lists no project.
- New pin: `packing-line` 39858 / `0278d6f4895f7239da0d5809aae8a1ca968a3fa438909c6237ba7f2375d62efe`; `season-result` unchanged (13115, same sha).
- Render check: board figure viewed at 1280x800 and 820x1180 (scratchpad, not committed); each basket shows a striped cane, a person-shaped cookie and a hooded Santa with belt, each readable. The 5c "Board drawn" row checks each content group holds its class (`.cane`, `.dough`, `.choc` at least once; the Santa's three tones use `.choc` three times).
- Node check: `chocolate-santa.js` at `aab29e8` and the final one give the same 17 shapes in the same order (tag and attrs equal), and the same filtered groups: true.
- mutation: one line basket back to `basket(x, 198, 1.9)` (stack copy) -> 5c red (basket index list not empty)
- mutation: the Santa's scale in the basket x0.25 (stack copy) -> 5c red at the 12 px size floor
- mutation: one word of the `packing-line` alt (repo file) -> 5a red (ruled alts)
- mutation: one `packing-line` coordinate (cane x -7.5 to -7.4, repo file) -> 5b red (pin test)
- mutation: the stack's served `catalog.json` `packing-line` alt changed -> the live season red at `expectPicture`
- mutation: literal color `'#D9483B'` added to `packing-line.js` -> `web.test.sh` red (literal-color rule, 6 failed); all restored with `cp`, `git status --short` and `git diff --stat` unchanged.

**QA-stage results (2026-12-09):**
- New test: `art.spec.js` "the chocolate Santa badge draws the same shapes through the kit part as it did before" pins the `chocolate-santa` tree, with its one identity wrapper group lifted out, to the tree at `aab29e8` (2008 / `6f02bc9de8d99824522fc59040fa9839f862a9ae943e12d5f86ad5e67543004a`); nothing pinned the badge before (QA).
- Fresh `ocr-4-5b-q1`, `art.spec.js` forward (`--grep-invert "live"` 33 passed, `the game plays when the art fails` 4 passed, `a live season` 1 passed) and in reverse (1, 4, 33 passed), `frame.spec.js` 29 passed; `web.test.sh` 23 passed, 0 failed. Each mutation was restored with `cp` and `git diff --stat` was unchanged.
- mutation: one line basket back to `basket(x, 198, 1.9)` (stack copy) -> the day board's baskets test, red at the basket-index check (QA)
- mutation: the Santa's scale in the basket 0.17 to 0.04 (stack copy) -> the day board's baskets test, red at the 12 px size floor (QA)
- mutation: one word of the `packing-line` alt in `catalog.json` (repo file) -> the ruled alt test red (QA)
- mutation: one `packing-line` coordinate (cane x -7.5 to -7.4, repo file) -> the tree pin test red (QA)
- mutation: the stack's served `catalog.json` `packing-line` alt changed -> the live season test red at the board picture (QA)
- mutation: literal color `'#D9483B'` added to `packing-line.js` (repo file) -> `web.test.sh` red, 6 failed (QA)
- mutation: one number of the chocolate Santa's face path in `kit.js` (5.4 to 5.5, repo file) -> the badge shapes test red (QA)

**Review-stage results (2026-12-09):**
- Fresh `ocr-4-5b-fin`, built after the last patch: `art.spec.js --grep-invert "live"` 33 passed, `the game plays when the art fails` 4 passed, `a live season` 1 passed, `frame.spec.js` 29 passed, `season.spec.js` 1 passed. With no stack up: `web.test.sh` 23 passed, 0 failed; `gate.sh paths` PASS; `ci/local-paths.sh` rc 0; `gate.sh content` PASS. `ci/stack.sh names` lists no project.
- Render check: board figure viewed at 1280x800 (scratchpad, not committed). The seven baskets hold a striped cane, a person-shaped cookie and a hooded, belted Santa, each readable. Product heights are 21.5 to 37.7 CSS px.
- mutation: a direct `circle` added to the basket contents in `packing-line.js` (stack copy) -> the day board's baskets test red at the basket-index check (review)
- mutation: `opacity: 0.5` added to the wrapper group of `chocolateSanta` in `kit.js` (repo file) -> the badge shapes test red at the wrapper count (review)
- mutation: the placeholder's `overflow: visible` set to `hidden` in `frame.css` (stack copy) -> the narrow-screen placeholder test red, now on the longest alt (`packing-line`) (review)

## Auto Run Result

Status: done
Blocking condition: none

- Summary: every basket on the `packing-line` board (four on the line, three on the pallet) holds a candy cane, a gingerbread cookie and a chocolate Santa through `basket(..., contents)`, replacing the kit's default filler. The chocolate Santa is now the kit part `chocolateSanta(x, y, scale)`, and `chocolate-santa.js` draws through it (same 17 shapes in the same order, shown by the Node check). The `packing-line` alt is R-1's text.
- Files changed:
  - `web/art/kit.js`: new `chocolateSanta` part.
  - `web/art/chocolate-santa.js`: draws through the kit part.
  - `web/art/packing-line.js`: a local `packed` helper gives all seven baskets the three products.
  - `web/art/catalog.json`: the `packing-line` alt.
  - `tests/e2e/art.spec.js`: ruled alt, new `packing-line` pin (the `season-result` pin unchanged), reworded pin title and comment, and the new board test with the 12 CSS px floor.
- Review: 21 findings from four layers; patches applied 1 (header comment re-wrap, low); deferred 0; rejected 20 (18 low, 2 false), each with its reason in the Review Triage Log.
- Follow-up review recommended: false (no high, no medium patched).
- Verification: see the implement-stage results above. After the review patch (a comment only): `ci/local-paths.sh` rc 0, `gate.sh paths` PASS, `gate.sh shell` PASS (once, with no `ocr-*` stack up). No `ocr-4-5b-*` stack remains.
- Residual risks: the badge tree is not pinned (spec limits the pin to `packing-line`); the 12 px floor is checked at 1280x800 only; the products overlap a little in the baskets (art, accepted at the render check).
