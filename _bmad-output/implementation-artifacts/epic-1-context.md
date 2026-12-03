# Epic 1 Context: Install from a clean clone

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

A judge clones the repository, runs one command, and has the contest image running with the contest kit fetched at its pinned commit, checked and loaded by the product's own loader, OcuRush's product objects in place (service user, production items, web applications, the game's custom objects and their cubes) and a health route answering, on arm64 macOS and amd64 Linux. The epic also delivers what every later epic builds and tests through: the one idempotent installer, the throwaway test stacks and local gate, the one product gateway, and a single amd64 CI check. A red gate or a red amd64 run must always mean a real defect, never a flake.

## Stories

- Story 1.1: Throwaway stacks and the one-command form
- Story 1.2: The installer loads the supplied data
- Story 1.3: The product gateway and the service user
- Story 1.4: OcuRush's product objects and a health page
- Story 1.5: The amd64 install check on GitHub Actions
- Story 1.6: The game's custom objects and their cubes
- Story 1.7: Epic 1 gap-fill

## Requirements & Constraints

- One command from a clean clone installs everything: `docker compose up -d --build --wait` (installer runs at image build). A judge whose port 52773 is taken sets `OCURUSH_WEB_PORT`; with `sudo` the variable goes after `sudo`. Install tests run the README's install commands verbatim.
- Kit: 17 files at commit `90f15b90705043aab2cd79092db925acc3604a62`, each checked against a committed SHA-256 manifest; BOM file fixed; loaded with the product's loader; row counts checked. Any mismatch or short count stops the install with a plain message. A rerun changes nothing. No CSV is ever committed.
- Security: ports bind to 127.0.0.1 by default; no `%All` on an unauthenticated application; no shipped account is created, changed or signed in as; secrets are never printed, logged or committed.
- Timing: clean install to playable at most 3 minutes after the image pull.
- A product cube build that loses its lock is retried; the install never reports success with a cube left unbuilt.
- Custom objects are create-only and cannot be deleted: names and attributes are final at the first install.
- CI runs only on included Actions minutes; more than 10 runs to get it green goes back to the planner.
- Public text: plain US English; the owner is "the owner" (they/them); reference source cited by class and method, never pasted.

## Technical Decisions

- **One installer** `OcuRush.Install.Installer.Run(root, profile)`, idempotent, fixed step order: service user and roles; enable IRIS BI for `/csp/sc`; fetch and check the kit; fix BOM; load and count; custom objects; load and compile the cube classes in `src/OcuRush/BI/Late/` (outside the normal compile, only after the objects exist); production items and settings; web applications; then later epics add the dashboard, `ActivateSeason` and reset to day 0. Docker, IPM and test stacks all call this one entry point. `root` is `/opt/ocurush/` in the image; profile (`local`, `demo`, `test`) comes from `OCURUSH_PROFILE` (default `local`) and sets only `OcuRush.Engine.Config`.
- **One product gateway** (`OcuRush.Product.*`): only it calls `SC.*`, `Ens*` or `Security.*`. Product operations with a documented route go over loopback REST (`/api/SC/...`) as the service user. In-process exceptions are one gateway method each, naming its letter in the doc comment; those this epic touches: (a) cube sync, (c) dataset load, (d) building our own cubes, (h) production configuration at install, (i) security setup and the service user's interoperability credential (stored at install, read to sign in). (h) and (i) also cover test-support methods called only from `OcuRush.Test.*`; tests get no package exemption. A unit test fails on any unlettered in-process call. The gateway may write `OcuRush.Store.CallLog` and nothing else in Store; it never writes to the current device.
- **Service user** `ocurushsvc`: random password, no forced change, only the product API roles needed, password held only as an interoperability credential. `OcuRushPlayer` never holds `%Ens_Credentials`; a request-time credential read gets access for that one read only (privileged routine with `AddRoles`, or a business operation's Credentials setting), else back to the owner.
- **Production** items and settings change only through `Ens.Config` plus `Ens.Director`, from one list, never by editing or compiling the product's production class. `OcuRush Workflow` (with its role) and a 1 s `Queue Issue Analysis` poll are set in this epic; they survive production restarts (tested).
- **Web**: `/ocurush` (static) and `/ocurush/api` are unauthenticated with only the role `OcuRushPlayer` (needs `%DB_SC:R`), no CSP session. `GET /ocurush/api/health` answers `200` with the version. API errors are `{"error":{"code","message"}}` with camelCase keys.
- **Custom objects** (Story 1.6): `RushEvent` (with a `payload` JSON attribute), `RushLedger`, `HumidityReading`, created through the documented data model API via the gateway as the service user; the product names their classes `SC.Data.<Name>`. Before creating, decide `HumidityReading`'s shape so the humidity KPI raises one issue per day (daily row or payload JSON), and list `RushLedger`'s and `HumidityReading`'s attributes in the spine (or give each a payload JSON attribute). A second run finds them and changes nothing. A cube class over a custom object does not compile until the object exists.
- **Product defects to step around**: percentage KPIs return 500 on a zero denominator; the KPI listings call fails for a custom-object KPI; Boolean custom attributes read back in two forms (read through one gateway helper); the rebuild-all task reports success when a cube lost its lock, so check each cube's latest build row.
- **Testing**: gating suites run only on throwaway compose projects `ocr-<story-key>-<purpose>` (at most two, 127.0.0.1, removed on failure) via `ci/` scripts; `ci/gate.sh` is the local gate; the dev slot is never gate evidence. The amd64 workflow (`ubuntu-24.04`, `ci-check/**` and `main` only, `permissions: contents: read`, no secrets, pinned `actions/checkout`) proves the platform but does not gate stories.
- **Naming**: classes `OcuRush.<Layer>.<Name>` in `src/OcuRush/`, no `_`; production items start `OcuRush `; KPI and cube names start `OcuRush`; engine globals only under `^OcuRush.*`.
- **Spine edits** follow Rule 20; an AD Rule cited by done stories changes only by owner decision.

## Cross-Story Dependencies

- Story 1.6 needs Story 1.3's gateway REST call and service user. After 1.6 commits, the epic head is pushed to `ci-check/epic1-amd64` so the amd64 workflow proves the whole install.
- Later stories append to the same production-item list: `OcuRush Scene` (2.5), `OcuRush Entry` and `OcuRush Choice` (2.6), `OcuRush Weather` (3.3); 3.3 and 4.2 add health fields; 2.7 adds the play-through to the amd64 workflow.
- 2.4 must measure the gateway's REST call (and its call-log write) under the `OcuRushPlayer` role; the role widens only by a ruled privileges change, never with credential access.
- 7.1 builds the dashboard on BI enabled for `/csp/sc`; Epic 7 creates the local-profile viewer account; 8.3 completes the README whose install section this epic starts.
