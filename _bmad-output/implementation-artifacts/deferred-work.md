# Deferred Work Ledger

See _bmad/custom/skill-rules.md Rule 15 (entry grammar) and Rule 17 (the drain).

### DW-1: No artifact records what an advance does to the world: which SC_Data tables/columns change, how a delivery becomes stock, packing need (daily demand x BOM qty), order fulfilment, what counts as a late sales order
- source: readiness-gate 2026-12-03 | severity: high | fix-risk: low | footprint: out-of-footprint
- evidence: spine AD-1(e)/AD-2 and epics 2.4 silent; spike world rules were throwaway
- 2026-12-03T08:46:00Z status=routed owner=2-4-an-advance-raises-the-day-s-issue by=readiness note=record the world-step rule (spine row or AD-2 extension, Rule 20) before implementing; also feeds 2.3 reset registry, 3.1, 3.4
- 2026-12-04T04:38:27Z owner=2-4b-the-day-s-world-step by=spec_gate note=Story_2.4_split_(U-19)
- 2026-12-04T08:26:03Z status=resolved-by:2-4b-the-day-s-world-step by=adjudication note=World_step_Conventions_row_in_spine;Engine.World_Plan/Apply;Test.World_figures

### DW-2: Forward dependency: the 2.2 day-0 test reads each supplier's on-time share and the next-expiring lot, and the 2.3 reset fingerprint includes the task-1 KPI, but the KPI is created in 3.1 and the full lot rule arrives in 3.2
- source: readiness-gate 2026-12-03 | severity: high | fix-risk: low | footprint: out-of-footprint
- evidence: epics 2.2/2.3 vs 3.1/3.2
- 2026-12-03T08:46:00Z status=routed owner=2-2-season-activation-and-the-generator-s-kit-passthrough by=readiness note=either create the task-1 KPI earlier or limit 2.2/2.3 tests to figures that exist by then and have 3.1/3.2 extend them (tier-1 amendment; same applies to 2.3)
- 2026-12-04T00:25:54Z status=routed owner=3-1-late-suppliers-and-the-on-time-kpi-task-1 by=spec_gate note=residual:day-0_on-time_share_check_moved_to_3.1_with_AC_bullet;2.2_tests_inventory_figures_and_next-expiring_lot_through_the_data_API
- 2026-12-05T08:47:01Z owner=3-1-the-supplier-on-time-kpi-task-1 by=x0 note=Epic_3_split_and_X.0_re-own
- 2026-12-05T21:49:17Z status=resolved-by:3-1-the-supplier-on-time-kpi-task-1 by=adjudication note=on-time_part:SeasonActivation:TestDayZeroOnTimeSharesEqualTheKit;fingerprint_part:Reset:TestTheFingerprintHoldsTheOnTimeOfEachSupplier+content_gate;lot-rule_part_already_with_3.2_per_U-17

### DW-3: Weather call order vs the advance lock: phase 1 writes humidity events under the lock and no lock holder may wait on the production, yet OcuRush Weather is a synchronous production call writing readings before phase 2
- source: readiness-gate 2026-12-03 | severity: high | fix-risk: low | footprint: out-of-footprint
- evidence: spine Consistency (Concurrency), AD-2, AD-14 vs epics 3.3
- 2026-12-03T08:46:00Z status=routed owner=3-3-humidity-from-a-weather-source-task-3 by=readiness note=record that the weather call runs before phase 1, outside the lock, run-stamped, and phase 1 detects humidity from readings already written (2.4 design should leave this slot)
- 2026-12-05T08:47:01Z owner=3-3-humidity-readings-from-the-weather-service-task-3 by=x0 note=Epic_3_split_and_X.0_re-own
- 2026-12-06T17:02:26Z status=resolved-by:3-3-humidity-readings-from-the-weather-service-task-3 owner=3-3-humidity-readings-from-the-weather-service-task-3 by=adjudication note=call_after_refusal+plan,before_phase1,no_world_lock,run-stamped,Take_rechecks_run_under_lock;pinned_by_Weather:TestTheCallComesBeforePhaseOneOutsideTheLock,Weather:TestAStaleRequestWritesNoReading,Advance:TestARefusedAdvanceMakesNoWeatherCall

### DW-4: The product raises one issue per KPI and record, so hourly HumidityReading rows would raise one issue per reading; story 3.3 expects one per day and no artifact says which record uid becomes the sceneId
- source: readiness-gate 2026-12-03 | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: spine AD-2 + Conventions (Custom objects) vs epics 3.3
- 2026-12-03T08:46:00Z status=routed owner=1-4-ocurush-s-product-objects-and-a-health-page by=readiness note=custom objects are final at first install: decide the HumidityReading shape (daily peak/summary row or payload JSON) before creating it, record in spine
- 2026-12-03T11:54:53Z owner=1-6-the-game-s-custom-objects-and-their-cubes by=unattended note=split from 1.4 (custom objects need 1.3's gateway)
- 2026-12-03T20:27:13Z status=resolved-by:1-6-the-game-s-custom-objects-and-their-cubes by=adjudication note=HumidityReading_one_row_per_run_and_day_U-10_in_spine;CustomCubes_test_reads_PeakHumidity_MAX

### DW-5: RushLedger and HumidityReading are create-only (final at first install) but no artifact lists their attributes; only RushEvent's payload is recorded
- source: readiness-gate 2026-12-03 | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: spine Conventions (Custom objects); epics 1.4
- 2026-12-03T08:46:00Z status=routed owner=1-4-ocurush-s-product-objects-and-a-health-page by=readiness note=list both objects' attributes in the spine (Rule 20) before 1.4 creates them, or give each a payload JSON attribute like RushEvent
- 2026-12-03T11:54:53Z owner=1-6-the-game-s-custom-objects-and-their-cubes by=unattended note=split from 1.4 (custom objects need 1.3's gateway)
- 2026-12-03T20:27:13Z status=resolved-by:1-6-the-game-s-custom-objects-and-their-cubes by=adjudication note=RushLedger_and_HumidityReading_attributes_listed_in_spine_Custom_objects_row_U-10;CustomObjects_list_matches

### DW-6: 1.2's install test and 1.5's workflow run the README's commands verbatim, but no Epic 1 story creates a README (8.3 writes it)
- source: readiness-gate 2026-12-03 | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: epics 1.2/1.5 vs 8.3; README.md is a 10-byte stub
- 2026-12-03T08:46:00Z status=routed owner=1-2-the-installer-loads-the-supplied-data by=readiness note=create a minimal README install section in 1.2, which 8.3 completes
- 2026-12-03T11:27:24Z status=resolved-by:1-2-the-installer-loads-the-supplied-data by=adjudication note=delivered in 1.2 (cr confirmed); see spec-1-2-the-installer-loads-the-supplied-data.md Review Findings

### DW-7: ActivateSeason loads a generated dataset containing every kit row again with the same loader; nothing says whether DataLoader replaces, appends or upserts, so day-0 counts may double
- source: readiness-gate 2026-12-03 | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: spine AD-4/AD-15; epics 1.2, 2.2
- 2026-12-03T08:46:00Z status=routed owner=2-2-season-activation-and-the-generator-s-kit-passthrough by=readiness note=measure DataLoader on a second load (throwaway stack) and record the rule in the spine
- 2026-12-04T01:49:03Z status=resolved-by:2-2-season-activation-and-the-generator-s-kit-passthrough by=adjudication note=measured_and_implemented;spine_Conventions_Season_load_and_kit_check;tests_in_SeasonActivation

### DW-8: Late trucks have two sources: AD-14/story 3.1 slip shipments of suppliers under a KPI threshold, AD-4/story 6.1 has the season design fix two to four late trucks a day; nothing says which wins
- source: readiness-gate 2026-12-03 | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: spine AD-14 vs AD-4; epics 3.1 vs 6.1
- 2026-12-03T08:46:00Z status=routed owner=3-1-late-suppliers-and-the-on-time-kpi-task-1 by=readiness note=record one rule, e.g. the design names the slips and the KPI only flags and quotes the supplier
- 2026-12-05T08:47:01Z owner=3-1b-trucks-from-late-suppliers-slip by=x0 note=Epic_3_split_and_X.0_re-own
- 2026-12-06T00:22:38Z status=resolved-by:3-1b-trucks-from-late-suppliers-slip by=adjudication note=one_rule(design_names_candidates;KPI_gate_decides)_in_spine_World_step(U-48);Slip:TestTheDayStep..,Slip:TestAnOverdueNamedTruckSlipsOnDayOne,WorldRule,SupplierOnTimeGame:TestTheSlipTableHolds..;6.1_bullets_written

### DW-9: Day 0 is Fri Dec 11 and day 1 is Mon Dec 14: nothing says what the first advance does with Sat/Sun Dec 12-13 arrivals, orders and expiries; fixture season dates are not recorded
- source: readiness-gate 2026-12-03 | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: spine AD-4
- 2026-12-03T08:46:00Z status=routed owner=2-4-an-advance-raises-the-day-s-issue by=readiness note=state whether an advance plays every calendar date between game days or only the listed days, and give the fixture's dates
- 2026-12-04T04:38:27Z owner=2-4b-the-day-s-world-step by=spec_gate note=Story_2.4_split_(U-19)
- 2026-12-04T08:26:03Z status=resolved-by:2-4b-the-day-s-world-step by=adjudication note=World_step_Conventions_row_in_spine;Engine.World_Plan/Apply;Test.World_figures

### DW-10: AD-3's rule that a decision still pending 15 s after the click becomes failed and the page offers to choose again is in no story; it clashes with a different option answering 409, and re-choice after a completed workflow is undefined
- source: readiness-gate 2026-12-03 | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: spine AD-3 vs epics 2.6
- 2026-12-03T08:46:00Z status=routed owner=2-6-a-choice-is-carried-out-at-once-and-confirmed-behind-it by=readiness note=add to 2.6 ACs and state the re-choice semantics
- 2026-12-04T18:50:17Z owner=2-6c-the-product-confirms-the-choice by=spec_gate note=Story_2.6_split_(decide)
- 2026-12-05T00:46:08Z status=routed owner=2-6d-a-choice-that-was-not-carried-out-can-be-chosen-again by=lead note=split_U-32;semantics_drafted_in_spec-2-6c_Design_Notes
- 2026-12-05T05:08:51Z status=resolved-by:2-6d-a-choice-that-was-not-carried-out-can-be-chosen-again by=adjudication note=pinned_in_2.6d_tests

### DW-11: No story owns AD-15 step 2 enable IRIS BI for /csp/sc; 7.1 assumes it is done and Epic 1 claims FR23 prepared
- source: readiness-gate 2026-12-03 | severity: low | fix-risk: low | footprint: out-of-footprint
- evidence: spine AD-15 step 2 vs epics
- 2026-12-03T08:46:00Z status=routed owner=1-4-ocurush-s-product-objects-and-a-health-page by=readiness note=add the BI-enable step to the installer in 1.4
- 2026-12-03T13:18:56Z status=resolved-by:1-4-ocurush-s-product-objects-and-a-health-page by=adjudication note=StepEnableBI turns BI on for /csp/sc; TestProductBIIsOn + BI drift test; AC1 mutation red without it

### DW-12: Spine Deferred still lists which kit rows the generator keeps although AD-4 adopted keeps every kit row; spike sizing of a full replacement dataset (about 120 lots) conflicts with day 0 equalling the kit
- source: readiness-gate 2026-12-03 | severity: low | fix-risk: low | footprint: out-of-footprint
- evidence: spine Deferred vs AD-4; spike-findings
- 2026-12-03T08:46:00Z status=routed owner=2-2-season-activation-and-the-generator-s-kit-passthrough by=readiness note=mark the Deferred item resolved by AD-4 (Rule 20) and note the spike sizing counts only post-snapshot additions
- 2026-12-04T01:49:03Z status=resolved-by:2-2-season-activation-and-the-generator-s-kit-passthrough by=adjudication note=measured_and_implemented;spine_Conventions_Season_load_and_kit_check;tests_in_SeasonActivation

### DW-13: platform-facts says the kit CSV headers do not match the product's column names and need mapping, while the handoff and spine say the loader loads the kit format unchanged
- source: readiness-gate 2026-12-03 | severity: low | fix-risk: low | footprint: out-of-footprint
- evidence: platform-facts Data vs handoff s2 and AD-4
- 2026-12-03T08:46:00Z status=routed owner=1-2-the-installer-loads-the-supplied-data by=readiness note=confirm on the slot or a throwaway stack and note which load route needs mapping
- 2026-12-03T11:27:24Z status=resolved-by:1-2-the-installer-loads-the-supplied-data by=adjudication note=delivered in 1.2 (cr confirmed); see spec-1-2-the-installer-loads-the-supplied-data.md Review Findings

### DW-14: Story 2.6 requires applied within 0.5 s of the click, while AD-17's timing test and story 3.4 allow 2 s and the gate fails only past twice the target
- source: readiness-gate 2026-12-03 | severity: low | fix-risk: low | footprint: out-of-footprint
- evidence: epics 2.6 vs AD-17, 3.4
- 2026-12-03T08:46:00Z status=routed owner=2-6-a-choice-is-carried-out-at-once-and-confirmed-behind-it by=readiness note=align 2.6 with AD-17: 0.5 s target for outcome shown, 2 s test bound for applied
- 2026-12-04T18:50:17Z owner=2-6b-the-choice-is-carried-out by=spec_gate note=Story_2.6_split_(decide)
- 2026-12-05T00:11:52Z status=resolved-by:2-6b-the-choice-is-carried-out by=adjudication note=click_to_applied_67-161ms_warm,417ms_first_after_restart;within_0.5s;pool_risk_DW-85

### DW-15: UX-DR7 tablet use is tested by no story
- source: readiness-gate 2026-12-03 | severity: low | fix-risk: low | footprint: out-of-footprint
- evidence: epics UX-DR7
- 2026-12-03T08:46:00Z status=routed owner=4-1-the-page-plays-the-season by=readiness note=add a tablet viewport to 4.1's browser run, or record why not
- 2026-12-08T19:45:59Z status=resolved-by:4-1-the-page-plays-the-season owner=4-1-the-page-plays-the-season by=lead note=tablet.spec.js plays New game and day 1 by tap to the board at 820x1180 touch+isMobile, no sideways scroll each step; red on 1500px element and 300-char word mutations

### DW-16: ci/stack.sh with a build: section: a failed up before any container exists may leave a built image; down --rmi local skips an image that also has an image: tag; OCR_STACK_READY_TIMEOUT does not bound the build
- source: _bmad-output/implementation-artifacts/spec-1-1-throwaway-stacks-and-the-one-command-form.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: edge-case review of 1.1; unverified until 1.2 adds the Dockerfile; project_exists looks only at containers, networks and volumes
- 2026-12-03T09:13:03Z status=routed owner=1-2-the-installer-loads-the-supplied-data by=harvest note=verify and fix when 1.2 adds build: to docker-compose.yml
- 2026-12-03T09:36:21Z occurrence=1-1-throwaway-stacks-and-the-one-command-form note=image: beside build: tags the built image as the upstream pin; image_is_pinned and stack.test.sh IMAGE lock that shape
- 2026-12-03T09:36:21Z occurrence=1-1-throwaway-stacks-and-the-one-command-form note=stack.sh leaves OCURUSH_PROFILE and a git-ignored .env to the caller; no way to pick test or demo
- 2026-12-03T11:27:24Z status=resolved-by:1-2-the-installer-loads-the-supplied-data by=adjudication note=delivered in 1.2 (cr confirmed); see spec-1-2-the-installer-loads-the-supplied-data.md Review Findings

### DW-17: AD-18 says the demo host overrides only ports and restart policy, yet the demo needs installer profile demo
- source: _bmad-output/implementation-artifacts/spec-1-1-throwaway-stacks-and-the-one-command-form.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: spine AD-18 vs AD-15; found while planning 1.1
- 2026-12-03T09:13:03Z status=routed owner=1-1-throwaway-stacks-and-the-one-command-form by=harvest note=planned in 1.1
- 2026-12-03T09:13:03Z status=resolved-by:1-1-throwaway-stacks-and-the-one-command-form by=harvest note=1.1 decision: profile comes from OCURUSH_PROFILE build argument (spine Deferred item resolved, commit 66b9a81); 8.2 inherits it

### DW-18: No .dockerignore: the build context src/, content/, web/ takes git-ignored files a clean clone lacks, so a stack may not build what a judge builds
- source: spec-1-1-throwaway-stacks-and-the-one-command-form.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: 1.1 decision: the Dockerfile copies src/, content/ and web/; no .dockerignore exists; *.csv and other ignored data can sit on disk there (AD-15 Prevents)
- 2026-12-03T09:36:29Z status=routed owner=1-2-the-installer-loads-the-supplied-data by=cr note=add a .dockerignore that mirrors .gitignore when 1.2 adds the Dockerfile
- 2026-12-03T11:27:25Z status=resolved-by:1-2-the-installer-loads-the-supplied-data by=adjudication note=delivered in 1.2 (cr confirmed); see spec-1-2-the-installer-loads-the-supplied-data.md Review Findings

### DW-19: The build-time install decision does not say how OcuRush classes are loaded before Installer.Run; a Docker-only load step would encode the BI/Late exclusion apart from module.xml
- source: spec-1-1-throwaway-stacks-and-the-one-command-form.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: spine Deferred item names only start, Installer.Run and stop in the RUN step; AD-15 keeps src/OcuRush/BI/Late/ outside the normal compile, which IPM's module.xml will also encode
- 2026-12-03T09:36:29Z status=routed owner=1-2-the-installer-loads-the-supplied-data by=cr note=unverified: settled by where 1.2 puts the load step; keep one definition of the package's class set
- 2026-12-03T11:27:25Z status=resolved-by:1-2-the-installer-loads-the-supplied-data by=adjudication note=delivered in 1.2 (cr confirmed); see spec-1-2-the-installer-loads-the-supplied-data.md Review Findings

### DW-20: The judge's one command publishes 127.0.0.1:52773, which a judge's own IRIS often holds; the README install section must name OCURUSH_WEB_PORT
- source: spec-1-1-throwaway-stacks-and-the-one-command-form.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: docker-compose.yml defaults to 52773 (spec-decided); on the build machine 52773 is already bound and up fails with port already allocated
- 2026-12-03T09:36:29Z status=routed owner=1-2-the-installer-loads-the-supplied-data by=cr note=README install section (DW-6) names OCURUSH_WEB_PORT for a taken 52773; the install test runs it verbatim
- 2026-12-03T11:27:25Z status=resolved-by:1-2-the-installer-loads-the-supplied-data by=adjudication note=delivered in 1.2 (cr confirmed); see spec-1-2-the-installer-loads-the-supplied-data.md Review Findings

### DW-21: The compose healthcheck allows start_period plus 120 x 5 s, so a judge's up --wait reports a start that never turns healthy only after about 10 minutes
- source: spec-1-1-throwaway-stacks-and-the-one-command-form.md | severity: low | fix-risk: med | footprint: in-story
- evidence: docker-compose.yml healthcheck interval 5s, retries 120, start_period 10s; the judge's command has no --wait-timeout
- 2026-12-03T09:36:29Z status=wontfix-accepted owner=1-1-throwaway-stacks-and-the-one-command-form by=cr note=reopen_if=up --wait hangs past 3 min on a never-healthy start in 1.2's install test or 1.5's workflow

### DW-22: A repeat Installer.Run on an instance whose first cube build failed finds the kit loaded and skips the cubes
- source: _bmad-output/implementation-artifacts/spec-1-2-the-installer-loads-the-supplied-data.md | severity: low | fix-risk: low | footprint: in-story
- evidence: StepLoadKit returns at already-loaded before BuildProductCubes; a cubes-built flag would fix it
- 2026-12-03T10:38:15Z status=open owner=1-2-the-installer-loads-the-supplied-data by=harvest note=close at 1.2 review or adjudication
- 2026-12-03T11:27:25Z status=resolved-by:1-2-the-installer-loads-the-supplied-data by=adjudication note=cubes-built flag in ^OcuRush.Config + TestLoadStepBuildsCubesAnEarlierRunLeftUnbuilt (cr patch)

### DW-23: The build-bound test asserts no built image within seconds of the kill, before a still-building daemon could tag one
- source: _bmad-output/implementation-artifacts/spec-1-2-the-installer-loads-the-supplied-data.md | severity: low | fix-risk: low | footprint: in-story
- evidence: tests/ci/stack.test.sh build bound case
- 2026-12-03T10:38:15Z status=open owner=1-2-the-installer-loads-the-supplied-data by=harvest note=close at 1.2 review or adjudication
- 2026-12-03T11:27:25Z status=resolved-by:1-2-the-installer-loads-the-supplied-data by=adjudication note=60 s settle check in tests/ci/stack.test.sh (QA), re-observed against ci/bounded.sh

### DW-24: Kit.Fetch retry loop and failure message have no unit test; the gateway no-device-output rule has no capture test
- source: _bmad-output/implementation-artifacts/spec-1-2-the-installer-loads-the-supplied-data.md | severity: low | fix-risk: low | footprint: in-story
- evidence: manifest base URL fixed, needs a seam; LoadKit/BuildProductCubes redirect output
- 2026-12-03T10:38:15Z status=open owner=1-2-the-installer-loads-the-supplied-data by=harvest note=close at 1.2 review or adjudication
- 2026-12-03T11:27:25Z status=resolved-by:1-2-the-installer-loads-the-supplied-data by=adjudication note=KitDouble Fetch tests + LoadKit and BuildProductCubes no-device-output tests (QA + cr)

### DW-25: ci/install-test.sh checks elapsed time only after the README command returns, so a hung build is not cut off at 360 s
- source: _bmad-output/implementation-artifacts/spec-1-2-the-installer-loads-the-supplied-data.md | severity: med | fix-risk: low | footprint: in-story
- evidence: stack.sh 900 s bound not used by the README command
- 2026-12-03T10:38:15Z status=open owner=1-2-the-installer-loads-the-supplied-data by=harvest note=close at 1.2 review or adjudication
- 2026-12-03T11:27:25Z status=resolved-by:1-2-the-installer-loads-the-supplied-data by=adjudication note=ci/bounded.sh timer stops the README command past 360 s (cr patch)

### DW-26: OcuRush.Test.Kit runs SQL on SC_Data.Carrier outside OcuRush.Product.*; AD-1 names no exemption for test classes
- source: spec-1-2-the-installer-loads-the-supplied-data.md | severity: med | fix-risk: med | footprint: in-epic
- evidence: TestPartialStateInsideATransaction deletes and counts SC_Data.Carrier rows (rolled back) to make a partial state; 1.3's letter test checks product calls outside the gateway
- 2026-12-03T11:22:58Z status=routed owner=1-3-the-product-gateway-and-the-service-user by=cr note=1.3's letter test sets its scope for OcuRush.Test.*; an AD-1 test exemption is a Rule 20 spine call
- 2026-12-03T13:16:35Z occurrence=1-4-ocurush-s-product-objects-and-a-health-page
- 2026-12-03T16:01:21Z occurrence=1-7-epic-1-gap-fill
- 2026-12-03T18:39:12Z status=resolved-by:1-3-the-product-gateway-and-the-service-user by=adjudication note=Kit_partial-state_test_rewritten_via_Installer.LoadKitFrom_seam;letter_test_covers_test-support_methods_(h)(i)_per_U-7;Test.Boundary_green

### DW-27: README port override fails for sudo users: sudo drops OCURUSH_WEB_PORT set before it, so Compose falls back to 52773
- source: spec-1-2-the-installer-loads-the-supplied-data.md | severity: med | fix-risk: low | footprint: in-story
- evidence: README says to put sudo before each docker command; OCURUSH_WEB_PORT=52774 sudo docker compose ... loses the variable under sudo's default env_reset
- 2026-12-03T11:22:58Z status=decision-pending owner=burndown by=cr note=public README text (veto window); recommend: sudo OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait
- 2026-12-03T11:27:40Z status=routed owner=1-5-the-amd64-install-check-on-github-actions by=unattended note=veto ruling U-1: adopt the sudo-inside form; 1.5 edits the README line
- 2026-12-03T14:18:01Z status=resolved-by:1-5-the-amd64-install-check-on-github-actions by=adjudication note=README sudo-inside line + repo.test.sh check + AC4 mutation (cr confirmed)

### DW-28: Kit work folders are built from the manager directory, not root; AD-15 says no class builds a path any other way
- source: spec-1-2-the-installer-loads-the-supplied-data.md | severity: low | fix-risk: low | footprint: in-story
- evidence: Kit.WorkDir, KitDir and LoadDir use %File.ManagerDirectory(); the spec's Boundaries put the kit under the manager directory, never under root
- 2026-12-03T11:22:58Z status=by-design owner=1-2-the-installer-loads-the-supplied-data by=cr note=spec Boundaries: kit under the manager dir, never under root; lead may clarify AD-15's path rule (Rule 20)

### DW-29: A kit table holding more rows than the manifest classifies as partial, so a repeat Run stops
- source: spec-1-2-the-installer-loads-the-supplied-data.md | severity: low | fix-risk: low | footprint: in-story
- evidence: Kit.Classify treats any count other than the manifest's as out of line; rows added after install (a season) would stop a repeat Run
- 2026-12-03T11:22:58Z status=by-design owner=1-2-the-installer-loads-the-supplied-data by=cr note=matrix row Partly loaded; 2.2 decides how a re-run treats a loaded season against Kit.State()
- 2026-12-03T20:53:06Z status=routed owner=2-2-season-activation-and-the-generator-s-kit-passthrough by=readiness note=retro_A7:Kit.Classify_reads_partial_once_ActivateSeason_adds_kit-table_rows;2.2_must_keep_AD-15_repeat_install_working
- 2026-12-04T01:49:03Z status=resolved-by:2-2-season-activation-and-the-generator-s-kit-passthrough by=adjudication note=measured_and_implemented;spine_Conventions_Season_load_and_kit_check;tests_in_SeasonActivation

### DW-30: The correction branches of EnsurePlayerRole, EnsureWebApplication and EnableProductBI (repairing drift on a second install) have no test
- source: _bmad-output/implementation-artifacts/spec-1-4-ocurush-s-product-objects-and-a-health-page.md | severity: med | fix-risk: low | footprint: in-story
- evidence: implement self-review; only the create and unchanged paths are tested
- 2026-12-03T12:40:39Z status=open owner=1-4-ocurush-s-product-objects-and-a-health-page by=harvest note=close at 1.4 review or adjudication
- 2026-12-03T13:18:56Z status=resolved-by:1-4-ocurush-s-product-objects-and-a-health-page by=adjudication note=drift tests in OcuRush.Test.WebApps cover role, granted roles, five app properties, Enabled, BI flag; mutations red on ocr-1-4-cr

### DW-31: Test.Production:TestDriftedSettingIsCorrected restores the interval milliseconds after the drifted Queue Issue Analysis job starts; UpdateProduction can then fail to stop that job within 30 s
- source: spec-1-4-ocurush-s-product-objects-and-a-health-page.md | severity: med | fix-risk: high | footprint: in-story
- evidence: On the long-lived review stack ocr-1-4-cr the test failed 5 of 9 runs with ErrJobNotStopped (a stop requested 4 ms after the job started never completed, also with a 2 s drift); it passed in every fresh-stack gate run seen (implement, QA, review: 4)
- 2026-12-03T13:16:35Z status=escalated owner=burndown by=cr note=flaky gate risk; no documented readiness signal for a just-started host; reopen probe: unit run red on ErrJobNotStopped
- 2026-12-03T13:16:43Z status=escalated owner=burndown by=cr note=correction to evidence: 4 of 7 review-stack runs failed (3 of 4 with the 30 s drift, 1 of 3 with 2 s)
- 2026-12-03T14:25:18Z owner=1-7-epic-1-gap-fill status=routed by=unattended note=decided early (decide): fix in gap-fill story 1.7; a flaky unit gate threatens every later story
- 2026-12-03T16:06:46Z status=resolved-by:1-7-epic-1-gap-fill by=adjudication note=drift saved only (DriftQueueAnalysisInterval), no job stopped; Production 10 of 10 on a stack up over 5 min

### DW-32: Api.Page takes the content type from %CSP.StreamServer.FileClassify, which answers application/octet-stream for mjs, json, woff2, webp and map, and text/text for txt
- source: spec-1-4-ocurush-s-product-objects-and-a-health-page.md | severity: low | fix-risk: low | footprint: in-story
- evidence: Measured on a throwaway stack: js, css, svg, png, ico and html classify correctly; the listed extensions do not. web/ holds only index.html today
- 2026-12-03T13:16:35Z status=by-design owner=1-4-ocurush-s-product-objects-and-a-health-page by=cr note=spec says the type comes from FileClassify; reopen_if a story (4.1) serves a web/ file with one of these extensions

### DW-33: The amd64 workflow should run the scripted play-through after the health check once it exists (AD-12; Story 1.5's AC says 'and the scripted play-through once it exists'), but Story 2.7's ACs do not say to add it
- source: spec-1-5-the-amd64-install-check-on-github-actions.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: 1.5 plan observation; spec Consumed-by names 2.7
- 2026-12-03T13:29:53Z status=routed owner=2-7-the-play-through-and-the-content-gate by=readiness note=veto ruling: add the step in 2.7
- 2026-12-05T08:19:37Z status=resolved-by:2-7-the-play-through-and-the-content-gate by=adjudication note=amd64_workflow_runs_ci/content-gate.sh_after_health_check;workflow_test_updated

### DW-34: flake: ci/install-test.sh cube check read SalesShipmentCube empty once on a fresh install, then passed on rerun
- source: _bmad-output/implementation-artifacts/spec-1-5-the-amd64-install-check-on-github-actions.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: seen by the 1.5 implement stage; the cube-build check reads the BI cube log after BuildProductCubes
- 2026-12-03T13:47:42Z status=routed owner=burndown by=harvest note=flake; burn-down with priority
- 2026-12-03T14:09:40Z status=routed owner=burndown by=cr note=QA did not reproduce it: 4 fresh installs, 60 cube-built reads across a minute synch
- 2026-12-03T14:09:40Z status=routed owner=burndown by=cr note=cause(inference): build row saved before a 1 s cube lock; a minute synch holds it -> #20005, row has no CubeSize
- 2026-12-03T14:09:40Z status=routed owner=burndown by=cr note=probe: on next sighting read that row's EventStatus (#20005 confirms); fix: installer checks each kit cube's CubeSize
- 2026-12-03T14:18:01Z owner=1-6-the-game-s-custom-objects-and-their-cubes status=routed by=adjudication note=1.6 adds cube builds through the same RetryOnLock path; confirm the cause (EventStatus #20005 on the build row) and make the install fail or retry on it
- 2026-12-03T14:25:18Z owner=1-7-epic-1-gap-fill status=routed by=unattended note=gap-fill story 1.7 (U10) while 1.3 is stopped
- 2026-12-03T16:06:46Z status=resolved-by:1-7-epic-1-gap-fill by=adjudication note=RebuildAllCubes reads this run's build rows; lost lock retried, a lock that never clears stops the install naming the cube; CubeBuild tests with mutations

### DW-35: The amd64 proof (Story 1.5's green ci-check run) comes before 1.3's and 1.6's install steps, and no ci-check run is planned after the install epic's last story (AD-12)
- source: spec-1-5-the-amd64-install-check-on-github-actions.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: AD-12: the workflow's first run comes right after the install epic. 1.5 runs it with 1.3 stopped (U-2) and 1.6 waiting, so the service user, custom objects and late cubes (REST calls during docker build, not measured) first meet amd64 on main
- 2026-12-03T14:09:40Z status=routed owner=1-6-the-game-s-custom-objects-and-their-cubes by=cr note=after 1.6's commit the lead pushes the epic head to ci-check/epic1-amd64 and records a green amd64 run (AD-12)
- 2026-12-03T20:35:27Z status=resolved-by:1-6-the-game-s-custom-objects-and-their-cubes by=adjudication note=epic_head_36a9253_pushed_to_ci-check/epic1-amd64;run_47196912054_success_covers_1.3_and_1.6_install_steps

### DW-36: README line 5 says to put sudo before each docker command; applied to the port override line it gives the DW-27 form, which the next lines then correct
- source: spec-1-5-the-amd64-install-check-on-github-actions.md | severity: low | fix-risk: low | footprint: in-story
- evidence: README.md:5 'put it before each docker command below' read with line 20 gives 'OCURUSH_WEB_PORT=52774 sudo docker compose ...', which loses the variable; lines 23-27 show the sudo form
- 2026-12-03T14:09:40Z status=by-design owner=1-5-the-amd64-install-check-on-github-actions by=cr note=spec-bound: README changes only by the sudo line; 8.3 completes the README; reopen_if 8.3 keeps line 5 as is

### DW-37: ci/health-check.sh makes one attempt right after --wait, while the compose healthcheck counts any HTTP answer as healthy; the spec's reason (1.4's install test reads health at once) is inaccurate
- source: spec-1-5-the-amd64-install-check-on-github-actions.md | severity: med | fix-risk: low | footprint: in-story
- evidence: docker-compose.yml healthcheck runs curl -s without -f on UtilHome.csp; ci/install-test.sh reads health only after the build-log checks and four iris session calls
- 2026-12-03T14:13:38Z status=by-design owner=1-5-the-amd64-install-check-on-github-actions by=cr note=arm64: 3/3 fresh starts answered health 0 s after --wait; reopen_if the CI run's step 4 is red with refused, 5xx or 404

### DW-38: RebuildAllCubes reads every build row after its start ID, so the product's own midnight cube rebuild (SC_SCDailyTask) overlapping an install or unit run is read as this run's
- source: spec-1-7-epic-1-gap-fill.md | severity: low | fix-risk: med | footprint: in-story
- evidence: SC.Tasks.DailyTask runs SC.Core.Tasks.BuildCubes at 00:00 (task 1000, not suspended); its in-progress row (5001) returns at once and its 20005 rows force a retry; never a false pass
- 2026-12-03T16:01:21Z status=wontfix-accepted owner=1-7-epic-1-gap-fill by=cr note=reopen_if=an install or unit run fails in RebuildAllCubes with Build In Progress or another cube's error near 00:00 container time

### DW-39: Gateway.Rest from an OcuRushPlayer request writes OcuRush.Store.CallLog, which needs write access PLAYERRESOURCES (%DB_SC:R) does not give (unmeasured)
- source: spec-1-3-the-product-gateway-and-the-service-user.md | severity: med | fix-risk: med | footprint: out-of-footprint
- evidence: no test runs Rest under the player role; settle with a probe app like /ocurush/api; widening PLAYERRESOURCES is a privileges call (veto window, AD-13), or move the log write behind the privileged routine
- 2026-12-03T17:48:25Z status=routed owner=2-4-an-advance-raises-the-day-s-issue by=harvest note=first player-path Rest call is 2.4's
- 2026-12-03T18:38:14Z occurrence=1-3-the-product-gateway-and-the-service-user note=also unmeasured: Rest's CaptureStart/CaptureStop device switch inside a %CSP.REST request (redirected output)
- 2026-12-03T21:48:43Z occurrence=2-0-epic-1-deferred-cleanup
- 2026-12-03T22:10:52Z occurrence=2-0-epic-1-deferred-cleanup by=cr note=measured: Rest under the player probe signs in, then its CallLog row fails with <PROTECT> (no longer unmeasured)
- 2026-12-04T04:38:28Z owner=2-4d-the-game-s-routes by=spec_gate note=Story_2.4_split_(U-19)
- 2026-12-04T06:18:11Z occurrence=2-4-the-product-raises-an-event-s-issue-and-reset-removes-it note=engine role needs SELECT on SC_Core_Data_Internal.IssueAnalysis and SC_Data.Issue too (DeleteGameAnalyses, AnalysisCount)
- 2026-12-04T13:35:16Z status=resolved-by:2-4d-the-game-s-routes by=adjudication note=routes_via_Engine.Turn_per-call_OcuRushEngine;allowlist;POST_game_during_reset;turn_lock_serializes;clean-start_tests_full_suite_passes_on_fresh_stacks

### DW-40: The built image holds the service password: StepServiceUser runs in docker build, so the credential database (scsecondary) is in the image layer
- source: spec-1-3-the-product-gateway-and-the-service-user.md | severity: med | fix-risk: high | footprint: in-story
- evidence: Install runs at image build (AD-15, Dockerfile RUN); Ens.Config.Credentials keeps the password in ^Ens.SecondaryData.Password in scsecondary, a file in the layer; the intent's Never list says no password in the image layers' files
- 2026-12-03T18:38:12Z status=escalated owner=burndown by=cr note=owner: read 'files' as authored files (as AD-13's 'never written to a file') or rotate the password at container start
- 2026-12-03T20:48:12Z status=wontfix-accepted by=unattended note=reopen_if=an_OcuRush_image_is_pushed_to_a_registry_or_copied_off_the_building_machine;veto_U-11
- 2026-12-04T11:09:27Z status=routed owner=8-2-the-demo-profile-runs-unattended by=owner note=U-11:keep_for_images_built_on_a_player's_own_machine;reopen_condition_met_by_the_approved_release_plan_gate_4;fix_in_8.2_before_any_image_leaves_the_machine_that_built_it
- 2026-12-13T15:41:11Z status=resolved-by:8-2-the-demo-profile-runs-unattended owner=8-2-the-demo-profile-runs-unattended by=lead note=Seal in the image RUN step (Installer.Run image 1); AC7 restated: throwaway build password leftover in 3 image files signs in nowhere (veto U-157); running password in 0 files of a fresh container

### DW-41: POST /api/SC/scbi/v1/kpiissues via Gateway.Rest as ocurushsvc answers HTTP 500 (no body) for an issue-raising KPI over a custom-object cube; in-process KpiIssueUtil.updateIssuesForKpi raises them
- source: spec-1-6-the-game-s-custom-objects-and-their-cubes.md | severity: med | fix-risk: med | footprint: out-of-footprint
- evidence: measured planning 1.6 on ocr-1-6-probe: KPI defs 200, kpi values 3, kpiissues 500 with and without uid listing; not diagnosed (roles, custom-object KPI defect, other)
- 2026-12-03T19:03:04Z status=routed owner=2-4-an-advance-raises-the-day-s-issue by=harvest note=2.4 raises the first real issue; an in-process raise needs an AD-1 letter (amendment, veto/U7)
- 2026-12-03T23:59:48Z note=owner_U-12:2.4_diagnoses_first;fix_within_REST_if_possible(e.g._service-user_role);else_AD-1_letter_(j)_in-process_KpiIssueUtil.updateIssuesForKpi_one_lettered_method;OcuRushPlayer_gains_nothing;product_defect=minimal_reproduction_for_the_Contest_Planner
- 2026-12-04T04:38:27Z owner=2-4-the-product-raises-an-event-s-issue-and-reset-removes-it by=spec_gate note=Story_2.4_split_(U-19)
- 2026-12-04T06:20:34Z status=resolved-by:2-4-the-product-raises-an-event-s-issue-and-reset-removes-it by=adjudication note=role_OcuRushKpiRead_SELECT_on_listing;kpiissues_raises_issue;letter_(j)_unused;Test.Issues

### DW-42: Gateway.BuildOwnCube trusts the cube event row; %BuildCube can skip source rows with fact errors (its pBuildStatistics errors count) and still write an OK build row
- source: spec-1-6-the-game-s-custom-objects-and-their-cubes.md | severity: med | fix-risk: low | footprint: in-story
- evidence: %BuildCube(cube,0,0) is called without pBuildStatistics, so a row that fails to load into the fact table is not seen; the 1.6 cubes read only typed sourceProperty values the product validates, so no such row was shown reachable
- 2026-12-03T20:18:13Z status=wontfix-theoretical owner=1-6-the-game-s-custom-objects-and-their-cubes by=cr note=real when a cube level or measure gets a sourceExpression or untyped source; then pass .stats to %BuildCube and fail on stats(errors)>0

### DW-43: Gateway.Rest under an OcuRushPlayer request needs a test (call-log write and output capture under %CSP.REST) and Gateway.Refusal a method-and-path allowlist for the product routes the game sends
- source: epic-1-retro-2026-12-03.md | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: retro epic 1 action item 5 (with DW-39)
- 2026-12-03T20:53:27Z status=routed owner=2-4-an-advance-raises-the-day-s-issue by=x0 note=from epic-1-retro-item-5
- 2026-12-03T22:10:52Z occurrence=2-0-epic-1-deferred-cleanup by=cr note=part measured: Rest's output capture under %CSP.REST left the JSON reply intact; the call-log write fails (DW-39)
- 2026-12-04T04:38:28Z owner=2-4d-the-game-s-routes by=spec_gate note=Story_2.4_split_(U-19)
- 2026-12-04T13:35:16Z status=resolved-by:2-4d-the-game-s-routes by=adjudication note=routes_via_Engine.Turn_per-call_OcuRushEngine;allowlist;POST_game_during_reset;turn_lock_serializes;clean-start_tests_full_suite_passes_on_fresh_stacks

### DW-44: EnsureProductionItems should reconcile an existing item's ClassName, PoolSize and Enabled and call UpdateProduction whenever the running production is out of date, even when the saved configuration matches
- source: epic-1-retro-2026-12-03.md | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: retro epic 1 action item 6
- 2026-12-03T20:53:27Z status=routed owner=2-5-the-scene-appears by=x0 note=from epic-1-retro-item-6
- 2026-12-04T16:08:05Z status=resolved-by:2-5-the-scene-appears by=adjudication note=EnsureProductionItems_reconciles_and_updates_running_production;Test.Production

### DW-45: Installer should check it runs in namespace SC, stop when UnknownUser holds %All, read the web port instead of fixed 52773, and report OcuRush classes no longer under src/
- source: epic-1-retro-2026-12-03.md | severity: low | fix-risk: low | footprint: out-of-footprint
- evidence: retro epic 1 action item 7
- 2026-12-03T20:53:27Z status=routed owner=8-1-the-ipm-package by=x0 note=from epic-1-retro-item-7
- 2026-12-13T07:00:09Z status=resolved-by:8-1-the-ipm-package owner=8-1-the-ipm-package by=lead note=Preflight (namespace SC, TLevel 0, %All on UnknownUser via the SystemFacts list fix, web server and port) stops before any step; stored web port; Classes: report; pinned by TestPreflightRefusesEachCase and ipm-test step 1b

### DW-46: Leave src/OcuRush/Test out of the local and demo images, and check PROFILE against local, demo and test in the Dockerfile RUN step before iris session
- source: epic-1-retro-2026-12-03.md | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: retro epic 1 action item 8
- 2026-12-03T20:53:27Z status=routed owner=8-2-the-demo-profile-runs-unattended by=x0 note=from epic-1-retro-item-8
- 2026-12-13T15:41:11Z status=resolved-by:8-2-the-demo-profile-runs-unattended owner=8-2-the-demo-profile-runs-unattended by=lead note=source stage leaves Test out of local and demo; PROFILE checked with P2 before iris session (QA, demo suite)

### DW-47: Loader.Load can still throw: %New parses the vocabulary before the Try, and a season id or content string past the 32 KB subscript limit makes Fault throw again inside the Catch
- source: spec-2-1-the-content-schema-the-loader-and-the-fixture.md | severity: low | fix-risk: low | footprint: in-story
- evidence: Fault keys i%Seen by file, path and message, and tSeen/tListed/OptionIds use ids as subscripts; P3's Catch calls Fault again. A long content string aborts the walk as one fault at the season file
- 2026-12-03T23:53:46Z status=wontfix-theoretical owner=2-1-the-content-schema-the-loader-and-the-fixture by=cr note=real when a caller passes a season id, or a content file holds a key or value, over 32 KB, or the vocabulary XData fails to parse

### DW-48: No test checks that the vocabulary XData is consistent with itself (condition and verb kinds, day from/to, verb params, slot keys, param type min and max)
- source: spec-2-1-the-content-schema-the-loader-and-the-fixture.md | severity: low | fix-risk: low | footprint: in-story
- evidence: ContentVocabulary pins verbs against classes, params against Effect and the kind list only; a day value typo makes OnlyDayConditions and DayAllowed disagree silently; a verb with no params gives INVALID OREF
- 2026-12-03T23:53:46Z status=wontfix-accepted owner=2-1-the-content-schema-the-loader-and-the-fixture by=cr note=reopen_if=an Epic 3 vocabulary edit adds a condition, verb or slot key whose kinds, day or params entry a loader check misreads

### DW-49: The loader's shape walk knows only %Integer, %Boolean, %String, schema-class properties and list collections; another type (e.g. %Numeric for a rate) is checked as a string
- source: spec-2-1-the-content-schema-the-loader-and-the-fixture.md | severity: low | fix-risk: low | footprint: in-story
- evidence: WalkValue's Else branch treats every other datatype as a string and WalkField walks an array collection as one value; today's nine schema classes use none, so a valid file of a new type is refused loudly, never accepted wrongly
- 2026-12-03T23:53:46Z status=wontfix-accepted owner=2-1-the-content-schema-the-loader-and-the-fixture by=cr note=reopen_if=a schema property of another type or an array collection is added and the fixture test shows 'The value must be a string.'

### DW-50: Fixture text '{daysLeft} days left' in expiry-short-dated reads '1 days left' when the slot is 1
- source: spec-2-1-the-content-schema-the-loader-and-the-fixture.md | severity: low | fix-risk: low | footprint: in-story
- evidence: expiry-short-dated is the expiry catch-all, so any lot can reach it; changing the string is public text beyond ruling U-16 (veto window); the other fixture strings claim only what each effect does
- 2026-12-03T23:53:46Z status=wontfix-accepted owner=2-1-the-content-schema-the-loader-and-the-fixture by=cr note=reopen_if=a fixture-3day scene view (2.5) or play-through report (2.7) shows daysLeft 1

### DW-51: An install re-run cannot resume an ActivateSeason that stopped after its rows loaded and before Keep: StepLoadKit reads the unrecorded season rows as kit rows (partial) and stops
- source: spec-2-2-season-activation-and-the-generator-s-kit-passthrough.md | severity: med | fix-risk: high | footprint: in-story
- evidence: Measured on ocr-2-2-cr: with ^OcuRush.Season removed and FX-DP-001 loaded, Installer.StepLoadKit stops 'partly loaded'; only a direct ActivateSeason call resumes. Docker installs run Run in the image build (a failure leaves no instance); a manual Run or the IPM path (8.1) meets it.
- 2026-12-04T01:33:53Z status=escalated owner=burndown by=cr note=fix moves Keep before the cube rebuild (ProductCubesBuilt=0 before the load) or adds a pending prefix node; 2.3/2.4 add steps here
- 2026-12-04T01:34:05Z status=escalated owner=burndown by=cr note=residual of DW-29 (kit-rows-only rule covers recorded seasons and OCR- rows; not unrecorded season rows)
- 2026-12-04T01:49:02Z status=routed owner=2-3-new-game-run-number-and-reset by=lead note=decide:keep_the_ruled_^OcuRush.Season_layout;fix_by_ordering_Keep_before_the_cube_rebuild_so_a_stopped_activation_leaves_a_record_and_Run_resumes;2.3_adds_steps_to_the_same_sequence
- 2026-12-04T04:11:37Z status=resolved-by:2-3-new-game-run-number-and-reset by=adjudication note=Keep_before_cube_rebuild;install-test_resume_through_Installer.Run_to_run_3

### DW-52: Reset over documented REST may exceed AD-17's 1 s on a warm instance after a full five-day game (about 100 calls at about 10 ms each, inference)
- source: spec-2-3-new-game-run-number-and-reset.md | severity: med | fix-risk: med | footprint: in-epic
- evidence: planner estimate from measured 8-13 ms warm REST calls; the fixture game is 3 days
- 2026-12-04T02:09:31Z status=routed owner=2-7-the-play-through-and-the-content-gate by=harvest note=2.7 measures reset after the play-through; if over, an AD-1 change for SQL under (g) is a re-architecture for the owner
- 2026-12-04T05:34:48Z occurrence=2-4-the-product-raises-an-event-s-issue-and-reset-removes-it note=ClearIssues_one_DELETE_per_issue_about_19ms;bound_holds_to_about_40_issues
- 2026-12-04T18:50:17Z occurrence=2-6-a-choice-is-accepted-at-once note=measured:a_new_game_within_5s_of_a_choice_waits_4.0-4.9s_on_the_product's_issue_lock(completeissueworkflow_answers_after_5s);2.7_measures_reset_after_the_last_completion
- 2026-12-04T23:30:01Z occurrence=2-6b-the-choice-is-carried-out note=unmeasured:reset_right_after_a_keep_choice;the_product's_completion_for_a_keep_option_sometimes_takes_10_s_not_5_s
- 2026-12-05T08:19:37Z status=resolved-by:2-7-the-play-through-and-the-content-gate by=adjudication note=reset_0.085-0.52s_after_completions_settle;play-through_waits_for_quiet_before_reset_and_fails_past_2x

### DW-53: Reset, Snapshot.Take and Fingerprint read each registry table through ListRecords, which errors at 1000 rows; a game writing 1000 rows to one table makes every reset fail and leaves the game resetting
- source: spec-2-3-new-game-run-number-and-reset.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: ListRecords refuses a full page; called with 1000; full-game row counts not measured (unverified)
- 2026-12-04T03:17:22Z status=routed owner=2-7-the-play-through-and-the-content-gate by=harvest note=2.7 measures a full play-through's row counts; page through if near the cap
- 2026-12-04T03:51:14Z occurrence=2-3-new-game-run-number-and-reset
- 2026-12-05T08:19:37Z status=resolved-by:2-7-the-play-through-and-the-content-gate by=adjudication note=largest_registry_table_154_rows_after_full_game;report_records_counts_every_run

### DW-54: Activating a season whose dataset differs from the snapshot's while OCR- game rows exist ends in a refuse-refuse circle (Take refuses on game rows; Reset refuses on the other dataset)
- source: spec-2-3-new-game-run-number-and-reset.md | severity: med | fix-risk: med | footprint: out-of-footprint
- evidence: EnsureSnapshot calls Reset(1) only for equal datasets; path needs ReloadSeason (5.1) (unverified)
- 2026-12-04T03:17:22Z status=routed owner=5-1-reload-a-season-into-a-running-instance by=harvest note=ReloadSeason must reset before taking the new snapshot
- 2026-12-10T05:35:21Z status=resolved-by:5-1-reload-a-season-into-a-running-instance owner=5-1-reload-a-season-into-a-running-instance by=lead note=5.1:ReloadSeason/StepActivateSeason_turn_hold/refuse_after_played_day;tests_SeasonReload,ReloadGuards,Reset_lock_scan;cr_verified

### DW-55: Cubes.SynchProductCubes trusts the product sync task's status without reading new synch rows, so a cube that silently lost its lock stays stale after Reset
- source: spec-2-3-new-game-run-number-and-reset.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: BuildProductCubes checks the cube event log for the same reason; sync task behavior not measured (unverified)
- 2026-12-04T03:17:22Z status=routed owner=2-4-an-advance-raises-the-day-s-issue by=harvest note=2.4's KPI issues read the synced cubes; check synch rows as BuildProductCubes does
- 2026-12-04T03:51:14Z occurrence=2-3-new-game-run-number-and-reset
- 2026-12-04T04:38:27Z owner=2-4-the-product-raises-an-event-s-issue-and-reset-removes-it by=spec_gate note=Story_2.4_split_(U-19)
- 2026-12-04T06:20:34Z status=resolved-by:2-4-the-product-raises-an-event-s-issue-and-reset-removes-it by=adjudication note=SynchProductCubes_checks_synch_rows;unfinished_rows_retried;Test.CubeBuild

### DW-56: Snapshot.Take with no snapshot records whatever the product holds, so a game's changed quantities could become the baseline; Take refuses only OCR- rows
- source: spec-2-3-new-game-run-number-and-reset.md | severity: med | fix-risk: med | footprint: in-story
- evidence: reachable only by killing the snapshot mid-game and re-running the installer (unverified)
- 2026-12-04T03:17:22Z status=wontfix-theoretical owner=2-3-new-game-run-number-and-reset by=harvest note=real if anything deletes ^OcuRush.Snapshot while a game is played; then compare the take with the kit fingerprint

### DW-57: ActivateSeason's rebuild clause on an unset ProductCubesBuilt flag and Keep-before-count are pinned only through Installer.Run
- source: spec-2-3-new-game-run-number-and-reset.md | severity: low | fix-risk: low | footprint: in-story
- evidence: no test calls ActivateSeason directly with a recorded season, no load and the flag at 0
- 2026-12-04T03:17:22Z status=wontfix-accepted owner=2-3-new-game-run-number-and-reset by=harvest note=reopen_if=a direct ActivateSeason caller is added (ReloadSeason, 5.1)

### DW-58: POST /game must stay open while Engine.Reset.InProgress(): a reset or new game that stops (error or process death) leaves the game resetting, and the next NewGame is its only recovery, so a 409 on POST /game would strand the seat
- source: spec-2-3-new-game-run-number-and-reset.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: epics.md 2.4 says mutating routes answer 409 while InProgress(); Reset/NewGame mark resetting before the REST phase and only Finish clears it (Engine.Reset Mark/Finish)
- 2026-12-04T03:51:14Z status=routed owner=2-4-an-advance-raises-the-day-s-issue by=cr note=2.4: exempt POST /game from the reset-in-progress 409 (it runs the recovering NewGame); answer 409 on every other mutating route
- 2026-12-04T04:38:28Z owner=2-4d-the-game-s-routes by=spec_gate note=Story_2.4_split_(U-19)
- 2026-12-04T13:35:17Z status=resolved-by:2-4d-the-game-s-routes by=adjudication note=routes_via_Engine.Turn_per-call_OcuRushEngine;allowlist;POST_game_during_reset;turn_lock_serializes;clean-start_tests_full_suite_passes_on_fresh_stacks

### DW-59: The world lock's name and 10 s timeout are literals in Engine.Reset Mark and Finish, with no shared accessor for the other lock takers AD's Concurrency row lists (advance, effects, seat)
- source: spec-2-3-new-game-run-number-and-reset.md | severity: low | fix-risk: low | footprint: in-story
- evidence: Engine.Reset Mark and Finish each write Lock +^OcuRush.Lock("world"):..#LOCKSECONDS; Reset.#CALLLOG repeats Gateway.#CALLLOG
- 2026-12-04T03:51:14Z status=wontfix-accepted owner=2-3-new-game-run-number-and-reset by=cr note=reopen_if=a second class takes ^OcuRush.Lock("world") with its own literal or timeout
- 2026-12-04T09:08:32Z note=reopen_condition_met_by_2.4c_(second_lock_holder);settled_by_Engine.WorldLock;adjudicate_at_2.4c
- 2026-12-04T10:53:00Z status=resolved-by:2-4c-an-advance-raises-the-day-s-issue by=adjudication note=Engine.WorldLock_single_accessor;Test.WorldLock;Test.Reset_lock_scan

### DW-60: ResetRegistry.CheckDeclarations ignores a malformed Writes/Inserts line (no colon, HTML-wrapped) when the same method also holds a valid one, so that second write goes unchecked
- source: spec-2-3-new-game-run-number-and-reset.md | severity: low | fix-risk: low | footprint: in-story
- evidence: CheckMethod counts a method as declared on any one matching line; non-matching lines are skipped silently
- 2026-12-04T03:51:14Z status=wontfix-accepted owner=2-3-new-game-run-number-and-reset by=cr note=reopen_if=an (e) method's doc comment holds a Writes or Inserts line that does not match the grammar

### DW-61: ci/unit-test.sh fails only when fewer Test methods ran than are declared, so a Test method declared in a base class (run once per subclass) can make up for a class that never started
- source: spec-2-3-new-game-run-number-and-reset.md | severity: low | fix-risk: low | footprint: out-of-footprint
- evidence: Review mutation: Method TestNeverRuns() in the abstract ScratchCase gave 'unit: 186 passed, 0 failed, 173 declared' and PASS; the check is passed+failed -lt declared
- 2026-12-04T04:07:45Z status=wontfix-accepted owner=2-3-new-game-run-number-and-reset by=cr note=reopen_if=a base test class declares a Test method, or a unit run prints more passed than declared

### DW-62: No test makes Reset.ClearIssues fail, so nothing pins that an error there stops the reset with the game still resetting
- source: spec-2-4-an-advance-raises-the-day-s-issue.md | severity: med | fix-risk: low | footprint: in-story
- evidence: Test.Reset pins the stop only for RestoreTables; ignoring ClearIssues' status would mark the game ready with issues left
- 2026-12-04T05:34:48Z status=open owner=2-4-the-product-raises-an-event-s-issue-and-reset-removes-it by=harvest note=needs a gateway double or a refused call as the failure seam
- 2026-12-04T06:18:11Z status=resolved-by:2-4-the-product-raises-an-event-s-issue-and-reset-removes-it by=cr note=Test.Reset:TestAResetThatCannotClearTheIssuesStaysResetting (Test.ResetDouble) pins it; QA mutation red; rerun green

### DW-63: Nothing makes a call inside the real Reset.ClearIssues fail, so its own error checks after DeleteGameAnalyses, ListRecords and DeleteRecord are unpinned (only Execute's check is, through Test.ResetDouble)
- source: spec-2-4-an-advance-raises-the-day-s-issue.md | severity: low | fix-risk: med | footprint: in-story
- evidence: VG review: removing an If $$$ISERR(tSC) Return tSC inside ClearIssues leaves every test green; a seam needs a class parameter for the Issues and Dataset classes
- 2026-12-04T06:18:24Z status=wontfix-accepted owner=2-4-the-product-raises-an-event-s-issue-and-reset-removes-it by=cr note=reopen_if=a reset returns OK while a game issue or an analysis remains (fingerprint after reset not the starting one)

### DW-64: Issues.EnsureKpiDefinition's check of a 200 answer holding Status Error has no test, so a refused KPI update could report updated unnoticed
- source: spec-2-4-an-advance-raises-the-day-s-issue.md | severity: low | fix-risk: low | footprint: in-story
- evidence: Blind review: deleting the Status=Error check leaves every test green; the measured trigger is a PUT body the product refuses with HTTP 200
- 2026-12-04T06:18:24Z status=wontfix-accepted owner=2-4-the-product-raises-an-event-s-issue-and-reset-removes-it by=cr note=reopen_if=an activation succeeds while GET kpi/definitions/<name> differs from OcuRush.Install.KpiDefinitions

### DW-65: The game uid prefix OCR- is defined twice, Issues.GAMEPREFIX and Snapshot.GAMEPREFIX, pinned equal only by Test.Issues:TestTheIssuePrefixIsTheSnapshotPrefix
- source: spec-2-4-an-advance-raises-the-day-s-issue.md | severity: low | fix-risk: med | footprint: in-story
- evidence: Blind review: ClearIssues filters issues with Snapshot's and DeleteGameAnalyses analyses with Issues'; one definition needs a changed DeleteGameAnalyses signature and member map
- 2026-12-04T06:18:24Z status=wontfix-accepted owner=2-4-the-product-raises-an-event-s-issue-and-reset-removes-it by=cr note=reopen_if=a third class defines the OCR- prefix, or TestTheIssuePrefixIsTheSnapshotPrefix goes red

### DW-66: Test.Issues:TestTheSecondKindNeedsItsOwnDefinition writes a scratch copy of the active season with code like Test.SeasonActivation.WriteContent instead of a shared helper
- source: spec-2-4-an-advance-raises-the-day-s-issue.md | severity: low | fix-risk: med | footprint: in-story
- evidence: Review Rule 2 check: about 8 of its 20 lines repeat WriteContent's export-and-write steps; its scene set differs (one scene kept, one added)
- 2026-12-04T06:18:24Z status=wontfix-accepted owner=2-4-the-product-raises-an-event-s-issue-and-reset-removes-it by=cr note=reopen_if=a third test class writes a scratch copy of the active season

### DW-67: Engine.World.Apply writes while a reset is in progress: Engine.Reset restores the tables outside the world lock, so an Apply in that window inserts lots the reset missed
- source: spec-2-4b-the-day-s-world-step.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: Engine.Reset marks the game resetting under the lock, then lists and restores the registry tables outside it (class doc steps 2-3). Apply checks only the lock owner and the run. AD-5 (1): mutating calls answer 409 reset-in-progress. Reachable once 2.4c's advance calls Apply.
- 2026-12-04T08:14:39Z status=routed owner=2-4c-an-advance-raises-the-day-s-issue by=cr note=2.4c's advance refuses under the world lock while Engine.Reset.InProgress(), before World.Apply; pin it with a test
- 2026-12-04T10:52:59Z status=resolved-by:2-4c-an-advance-raises-the-day-s-issue by=adjudication note=Commit_refuses_reset-in-progress_under_the_lock;Test.Advance

### DW-68: AD-5 'refused, logged' has no log to write to: OcuRush.Engine.Log (Conventions Output, AD-18) is built by no Epic 2 story, so Engine.World.Apply's stale-run refusal is only returned
- source: spec-2-4b-the-day-s-world-step.md | severity: med | fix-risk: med | footprint: out-of-footprint
- evidence: AD-5 Rule: under the engine lock, work whose run is not the current run is refused, logged and changes nothing. Apply, the first such refusal, returns an error naming both runs and writes nothing; no OcuRush.Engine.Log class exists and no story before Epic 8 creates one.
- 2026-12-04T08:14:42Z status=escalated owner=burndown by=cr note=decide which story builds Engine.Log (a stored-data format) before refusals ship, or where 'logged' goes until then
- 2026-12-04T16:05:17Z occurrence=2-5-the-scene-appears by=cr note=SceneProcess.OnRequest ends a stale, gone or resetting request with a bare OK and no trace (AD-5 refused, logged)
- 2026-12-04T22:32:57Z occurrence=2-6b-the-choice-is-carried-out note=Choice.Apply_refusals_are_silent_like_the_scene_process_and_OcuRush_Choice_exits
- 2026-12-05T00:46:08Z occurrence=2-6c-the-product-confirms-the-choice note=OcuRush_Choice_confirmation_stops_silently_on_reset_or_other_run
- 2026-12-05T05:14:17Z occurrence=2-6d-a-choice-that-was-not-carried-out-can-be-chosen-again note=an_intermittent_advance_500_(DW-97)_could_not_be_diagnosed_without_an_engine_log
- 2026-12-05T08:23:50Z status=routed owner=3-1-late-suppliers-and-the-on-time-kpi-task-1 by=unattended note=decision_sheet_veto_U-37;build_Engine.Log_in_Story_3.0(X.0)_re-own_there_at_Epic_3_start
- 2026-12-05T08:47:01Z owner=3-0-epic-2-deferred-cleanup by=x0 note=Epic_3_split_and_X.0_re-own
- 2026-12-05T12:44:51Z status=resolved-by:3-0-epic-2-deferred-cleanup by=adjudication note=OcuRush.Engine.Log_built;every_AD-5_refusal_and_route_500_logged;Test.EngineLog_and_refusal_tests_pin_rows
- 2026-12-05T13:04:38Z note=U-41_correction:(a),(d)_met_in_8d668fc;(b)_half_met_row_cap_open_as_DW-116;(c)_purge_open_until_8.2_release_gate;inbox_U-43

### DW-69: Advance phase 2 (Raise, outside the lock) is not serialized against a second advance or a reset that starts during it
- source: spec-2-4c-an-advance-raises-the-day-s-issue.md | severity: med | fix-risk: med | footprint: in-epic
- evidence: deferred by 2.4c implement; phase 2 runs outside the world lock by design (no REST under the lock)
- 2026-12-04T10:08:46Z status=routed owner=2-4d-the-game-s-routes by=harvest note=the routes serialize advance, new game and reset (one at a time, single seat)
- 2026-12-04T10:51:39Z occurrence=2-4c-an-advance-raises-the-day-s-issue by=cr note=a reset during phase 2 makes MarkOpen a no-op yet Advance returns OK; MarkFailed checks no run
- 2026-12-04T13:35:17Z status=resolved-by:2-4d-the-game-s-routes by=adjudication note=routes_via_Engine.Turn_per-call_OcuRushEngine;allowlist;POST_game_during_reset;turn_lock_serializes;clean-start_tests_full_suite_passes_on_fresh_stacks

### DW-70: No test pins 'exactly one issue per scene' in Advance.Raise's issue lookup
- source: spec-2-4c-an-advance-raises-the-day-s-issue.md | severity: med | fix-risk: low | footprint: in-story
- evidence: deferred by 2.4c implement
- 2026-12-04T10:08:46Z status=open owner=2-4c-an-advance-raises-the-day-s-issue by=harvest note=close at QA or review
- 2026-12-04T10:51:39Z status=resolved-by:2-4c-an-advance-raises-the-day-s-issue by=cr note=TestTwoIssuesForOneSceneAreAnError and TestNoIssueForOneSceneIsAnError (QA) pin it; mutations red

### DW-71: No test pins MarkOpen's moved-on guard (a day already advanced past is not reopened)
- source: spec-2-4c-an-advance-raises-the-day-s-issue.md | severity: low | fix-risk: low | footprint: in-story
- evidence: deferred by 2.4c implement
- 2026-12-04T10:08:46Z status=open owner=2-4c-an-advance-raises-the-day-s-issue by=harvest note=close at QA or review
- 2026-12-04T10:51:39Z status=resolved-by:2-4c-an-advance-raises-the-day-s-issue by=cr note=TestOpeningTheDayDoesNothingWhenTheGameMovedOn (QA) pins the run, day and status guard; mutations red

### DW-72: A scene whose issue has left 'open' stays raised and blocks the next advance until 2.6 adds the applied state
- source: spec-2-4c-an-advance-raises-the-day-s-issue.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: noted by 2.4c implement
- 2026-12-04T10:08:46Z status=routed owner=2-6-a-choice-is-carried-out-at-once-and-confirmed-behind-it by=harvest note=2.6's applied state must release the day
- 2026-12-04T18:50:17Z owner=2-6b-the-choice-is-carried-out by=spec_gate note=Story_2.6_split_(decide)
- 2026-12-05T00:11:52Z status=resolved-by:2-6b-the-choice-is-carried-out by=adjudication note=day_gate_passes_applied_or_failed_scenes;next_advance_198-385ms_after_applied

### DW-73: Reset deletes the game's issues before their analyses; an issue deleted while its analysis is still 'created' leaves an orphan that the product's Queue Issue Analysis retries every 30 s and that blocks every later analysis on the instance (product tracker issue 13)
- source: contest-50/sco-bugs/repro/bug-5-kpiissues-invalid-oref/bug6-queue.log (Contest Planner, measured) | severity: med | fix-risk: low | footprint: in-epic
- evidence: measured by the Contest Planner: orphan stays created, Run Issue Analysis fails Object to Load not found; deleting the orphan unblocks; reset 100 ms after an advance is the risky case
- 2026-12-04T10:08:46Z status=routed owner=2-5-the-scene-appears by=lead note=first in-game analysis starts in 2.5
- 2026-12-04T10:51:39Z occurrence=2-4c-an-advance-raises-the-day-s-issue by=cr note=AdvanceDouble tests reset under 1 s after a real analysis start; two full runs on ocr-2-4c-cr left 0
- 2026-12-04T10:51:39Z by=cr note=Reset.ClearIssues already deletes analyses (DeleteGameAnalyses) before issues; play starts none before 2.5
- 2026-12-04T10:53:00Z note=correction:Reset.ClearIssues_already_deletes_analyses_before_issues_(2.4_review);2.5_still_owns_the_test:reset_right_after_an_advance_with_an_analysis_created_then_a_later_analysis_completes
- 2026-12-04T16:08:05Z status=resolved-by:2-5-the-scene-appears by=adjudication note=reset_after_advance_with_analysis_created_leaves_none;later_analysis_completes;Test.Scene

### DW-74: flake: full unit suite on a fresh stack failed once in Advance, Issues, Reset and World (TestNoIssueForOneSceneIsAnError, TestOpeningTheDayDoesNothingWhenTheGameMovedOn, TestPhaseOneRefusesAPlanOfAnotherRun, TestPhaseOneRunsUnderTheLockAndCallsNoProductApi, TestRerunningPhaseTwoChangesNothing, TestTheAdvanceRefusesWhenThereIsNoGame, ...), then passed on two unchanged reruns
- source: lead fresh check after 2.4c review (ci/unit-test.sh, key 2-4c-fwd) | severity: med | fix-risk: med | footprint: in-epic
- evidence: 1 of 3 fresh full runs red; failures cascaded across four classes in one run, suggesting one test left shared state (a game left resetting or raising, an orphan analysis, or a held lock) that later classes inherit; per-class runs pass; failure text not captured
- 2026-12-04T11:06:32Z status=routed owner=2-4d-the-game-s-routes by=lead note=priority: make Advance/Reset tests start from a reset and assert a clean start (as Test.Reset does); capture failure text; rerun the full suite 3 times
- 2026-12-04T13:35:17Z status=resolved-by:2-4d-the-game-s-routes by=adjudication note=routes_via_Engine.Turn_per-call_OcuRushEngine;allowlist;POST_game_during_reset;turn_lock_serializes;clean-start_tests_full_suite_passes_on_fresh_stacks

### DW-75: EnsureEngineAccess's privilege-only repair is reported as a change by no test: DriftEngineAccess drifts the role, the application and a privilege together
- source: spec-2-4d-the-game-s-routes.md | severity: low | fix-risk: low | footprint: in-story
- evidence: Test.WebApps:TestEnsureEngineAccessRepairsDrift asserts changed=1, but EnsureRoutineApplication already sets it for the role and application drift; deleting the privilege comparison in Security.EnsureEngineAccess keeps every test green (verification-gap layer, 2.4d review).
- 2026-12-04T13:32:35Z status=wontfix-accepted owner=2-4d-the-game-s-routes by=cr note=reopen_if=a second install after only an engine SQL privilege was revoked prints 'Web: unchanged'

### DW-76: ci/unit-test.sh's failure-text queries (print_failures) run against IRIS in no automated test; only a stub check and the recorded probes cover them
- source: spec-2-4d-the-game-s-routes.md | severity: low | fix-risk: med | footprint: in-story
- evidence: tests/ci/unit-test.test.sh's stub docker answers canned FAIL lines whatever SQL it is sent; the queries were shown against IRIS only by the implement pass's dw74 and DIVIDE probes. A red run with an empty listing now says so on stderr.
- 2026-12-04T13:32:35Z status=wontfix-accepted owner=2-4d-the-game-s-routes by=cr note=reopen_if=a red ci/unit-test.sh run prints 'the second session gave no failure text'

### DW-77: tests/ci/unit-test.test.sh never runs ci/unit-test.sh's default path (its own stack.sh up and down); every check but one names OCR_UNIT_STACK
- source: spec-2-4d-the-game-s-routes.md | severity: low | fix-risk: med | footprint: in-story
- evidence: unit() always sets OCR_UNIT_STACK; the 2.4d review's check clears it only for a refusal before the start. The up and down path is run by every real gate.sh unit run, which would fail or leave a project behind.
- 2026-12-04T13:32:35Z status=wontfix-accepted owner=2-4d-the-game-s-routes by=cr note=reopen_if=a gate.sh unit run leaves an ocr-<key>-unit project behind or fails before starting one

### DW-78: Advance.Raise reads one issue with Dataset.GetRecord, which answers 500 as the service user while a custom analysis runs, so a phase-2 rerun after the analysis started fails
- source: spec-2-5-the-scene-appears.md | severity: med | fix-risk: low | footprint: in-story
- evidence: measured in 2.5 implement: GET issues/<uid> 500 during a custom analysis; Settle and the scene process already read through the issues list
- 2026-12-04T15:12:54Z status=open owner=2-5-the-scene-appears by=harvest note=patch Raise to read through the issues list, as Settle does
- 2026-12-04T16:05:17Z status=resolved-by:2-5-the-scene-appears by=cr note=Raise keeps the single read; on HTTP 500 it sends the start and takes the product's 400 still-running refusal as started; pinned (Advance)

### DW-79: No test holds a message in an OcuRush production queue, so reset's queue purge and the two ClearWork passes have no pin of their own
- source: spec-2-5-the-scene-appears.md | severity: med | fix-risk: low | footprint: in-story
- evidence: deferred by 2.5 implement
- 2026-12-04T15:12:54Z status=open owner=2-5-the-scene-appears by=harvest note=QA closes with a held-queue test
- 2026-12-04T16:05:17Z status=resolved-by:2-5-the-scene-appears by=cr note=QA tests hold a request in the OcuRush Scene queue and pin both ClearWork passes and the engine-role purge (Scene, Routes; mutations shown)

### DW-80: Every issue-raising KPI description written by EnsureKpiDefinition must be 128 characters or fewer: a longer one is accepted but kpiissues then raises no issue and reports no error (product tracker issue 15; SC.Data.Issue.description MAXLEN 128)
- source: Contest Planner relay of tracker issue 15 (2026-12-04) | severity: med | fix-risk: low | footprint: in-epic
- evidence: today's only KPI (OcuRushExpiry) has a 54-character description; no test enforces the bound
- 2026-12-04T16:18:37Z status=routed owner=3-1-late-suppliers-and-the-on-time-kpi-task-1 by=lead note=add a test over every KpiDefinitions entry when 3.1 adds the task-1 KPI
- 2026-12-05T08:47:01Z owner=3-1c-a-late-truck-is-a-supplier-scene by=x0 note=Epic_3_split_and_X.0_re-own
- 2026-12-06T05:05:29Z status=resolved-by:3-1c-a-late-truck-is-a-supplier-scene by=adjudication note=Issues:TestEveryIssueKpiDescriptionFitsTheIssueField(1-128_chars;cr_confirmed)

### DW-81: flake: on a fresh stack's first Test.State run, TestASceneNotYetComposedShowsItsStatusAndNoView got a non-200 advance; three later runs green; the implement stage also saw one stray issue after a reset (possibly the product's once-a-minute task racing a reset)
- source: spec-2-5b-the-state-shows-the-scene.md | severity: med | fix-risk: med | footprint: in-story
- evidence: unverified; failure text not captured
- 2026-12-04T17:17:46Z status=open owner=2-5b-the-state-shows-the-scene by=harvest note=QA: run Test.State several times on fresh stacks, capture the failure text, find the cause; tie to the product's minute tasks if confirmed
- 2026-12-04T18:06:01Z status=wontfix-theoretical owner=2-5b-the-state-shows-the-scene by=cr note=unreproduced: 5 fresh first runs, 15 reruns, 50 cycles; real if AdvanceDay fails again (its report now names the cause)
- 2026-12-05T00:46:08Z status=routed owner=2-7-the-play-through-and-the-content-gate by=harvest note=reproduced_2.6c_plan:stray_OcuRushExpiry_issue_empty_impactedObjectId_during_POST_game;Unclean_failed_~1min
- 2026-12-05T08:19:37Z status=resolved-by:2-7-the-play-through-and-the-content-gate by=adjudication note=mechanism_measured;reset_deletes_no-impacted-object_issues_of_own_KPIs_only;Issues_tests_pin_both_sides;reported_to_Planner_not_filed

### DW-82: The fixture's expiry scene text shows the raw lot uid (a UUID such as 6742eed0-...) to the player in its situation sentence
- source: lead smoke of 2.5b over HTTP | severity: low | fix-risk: low | footprint: in-epic
- evidence: fixture-3day scene text fills a lot slot with the product's lot uid
- 2026-12-04T18:15:32Z status=wontfix-accepted owner=2-5b-the-state-shows-the-scene by=lead note=reopen_if=Rush Week (Epic 6) scene text or the page (Epic 4) shows a raw lot uid to the player

### DW-83: Test of a reset 100 ms after a choice can run before the poll claims the decision, so it may not overlap a completion; the implement pass saw it fail once with no captured cause, then pass about 30 times
- source: spec-2-6-a-choice-is-carried-out-at-once-and-confirmed-behind-it.md | severity: med | fix-risk: low | footprint: in-story
- evidence: deferred by 2.6 implement; assertion messages now carry the answer body and Unclean text
- 2026-12-04T20:22:06Z status=open owner=2-6-a-choice-is-accepted-at-once by=harvest note=QA: make the test wait for the claim (Sent=1) before resetting, run it several times on fresh stacks
- 2026-12-04T21:54:53Z status=resolved-by:2-6-a-choice-is-accepted-at-once by=adjudication note=test_waits_for_claim_and_completion_start;3_fresh_first_runs_pass;new_game_~4.9s_overlaps_completion

### DW-84: No test drives SceneProcess.OnResponse over a refused or erroring Engine.Choice.Apply (the scene must stay ready, no report sent, no partial write)
- source: spec-2-6b-the-choice-is-carried-out.md | severity: med | fix-risk: low | footprint: in-story
- evidence: deferred by 2.6b implement
- 2026-12-04T23:30:01Z status=open owner=2-6b-the-choice-is-carried-out by=harvest note=QA closes with a double that makes Apply refuse and error
- 2026-12-05T00:11:52Z status=resolved-by:2-6b-the-choice-is-carried-out by=adjudication note=Test.SceneResponse_refusal,error,part-way;4_mutations_red

### DW-85: OcuRush Scene's pool (max(3, maxScenesPerDay + 1), 4 on the fixture) may be too small now that OnResponse holds a job 5-10 s in ReportAction: quick choices on consecutive days could delay a decision's applied past AD-17's 0.5 s (inference)
- source: spec-2-6b-the-choice-is-carried-out.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: unverified: each applied choice blocks its pool job in WorkflowActionStatus 5-10 s (measured 2.6b); the fixture has one scene a day, so no test fills the pool; settle by choosing every scene of the busiest day, advancing at once and choosing again, timing each applied
- 2026-12-05T00:09:36Z status=routed owner=2-7-the-play-through-and-the-content-gate by=cr note=maybe-false; 2.7's AD-17 timing test (each decision applied within 2 s) measures it; fix would be the pool size in Install.ProductionItems
- 2026-12-05T08:19:37Z status=routed owner=6-2-a-first-draft-of-rush-week-monday-to-wednesday by=adjudication note=fixture_has_one_scene_a_day_so_the_pool_never_fills;play-through_fails_any_choice_past_1s;Rush_Week_content_measures_it
- 2026-12-05T23:09:08Z occurrence=3-1b-trucks-from-late-suppliers-slip note=fixture-3day_(one_scene_a_day)_clickToApplied_max:2.7=0.471s,2.7_review=0.554s,3.1=0.495s,3.1b=0.575s_vs_0.5s_target(NFR1),1s_gate_limit
- 2026-12-06T00:20:25Z occurrence=3-1b-trucks-from-late-suppliers-slip note=cr:gate_max_0.509,0.556s(fresh);warm_rerun_0.131s;cold_1st_click_487ms=Choose88+Entry58+wf55+queue31+Apply255
- 2026-12-06T02:20:07Z note=3.1c measured a choice holding its job about 5.5 s; with pool 4 and two scenes a day the fixture's day-3 second click waited (clickToApplied 3.428 s fresh, 1.42-1.62 s warm); AD-15 pool raised to 2 x maxScenesPerDay (U-50); why a choice holds its job that long is open for 6.2
- 2026-12-06T05:02:17Z occurrence=3-1c-a-late-truck-is-a-supplier-scene note=cr fresh-stack content gates (pool 6): clickToApplied max 0.487s and 0.484s (15 samples); implement 0.505s
- 2026-12-06T05:11:33Z note=U-50 conditions (Planner 2026-12-06): 6.2 explains the 5.5 s job hold and shortens it if waiting; 6.2 warms the choice path at ActivateSeason and new game (gate keeps sampling the first click); the Planner records instance memory with the wider pools at the first demo deployment
- 2026-12-06T06:46:46Z occurrence=3-2-the-next-expiring-lot-api-task-2 note=implement content gate fresh stack: clickToApplied max 0.592 s (cold first click; 6.2 warms the path per U-50)
- 2026-12-06T07:58:00Z occurrence=3-2-the-next-expiring-lot-api-task-2 note=cr 3.2 content gate, fresh ocr-3-2-cg: clickToApplied max 0.489 s (15 samples, cold first click)
- 2026-12-06T09:37:53Z occurrence=3-2b-the-expiry-scene-names-the-next-good-lot note=implement content gates: clickToApplied max 0.577 s and 0.766 s on one run (cold first click; 6.2)
- 2026-12-06T10:43:16Z occurrence=3-2b-the-expiry-scene-names-the-next-good-lot note=cr content gate fresh ocr-3-2b-cg: clickToApplied max 0.491 s (15 samples, cold first click; 6.2 warms per U-50); no compose on the click path
- 2026-12-06T16:59:45Z occurrence=3-3-humidity-readings-from-the-weather-service-task-3 note=cr content gate fresh ocr-3-3-cg: clickToApplied max 0.596 s (15 samples, cold first click; 6.2 warms per U-50)
- 2026-12-06T20:09:32Z occurrence=3-3c-the-live-forecast-is-fetched-ahead-of-the-advance note=cr content gate fresh ocr-3-3c-cg: clickToApplied max 0.485 s (15 samples, cold first click; limit 1 s)
- 2026-12-07T01:11:21Z occurrence=3-3b-damp-weather-is-a-humidity-scene note=fresh ocr-3-3b-cg gate clickToApplied.max run1=0.569s run2=0.203s (target 0.5s, limit 1s); day 1 has two scenes
- 2026-12-07T05:21:29Z occurrence=3-4-choices-come-back-on-later-days note=cr gates fresh ocr-3-4-cg 0.584/0.215 s, ocr-3-4-cg2 0.663/0.212 s (clickToApplied max; cold first run; limit 1 s)
- 2026-12-07T14:23:11Z occurrence=3-4b-the-day-s-board-and-the-season-s-result note=implement content gate fresh ocr-3-4b-cg: clickToApplied max 0.548 s (0.5 s figure, 1 s limit); busiest-day decision applied 0.094-0.228 s
- 2026-12-07T16:10:26Z occurrence=3-4b-the-day-s-board-and-the-season-s-result note=cr final gates fresh ocr-3-4b-cg3 0.648 s, ocr-3-4b-cg4 0.566 s (clickToApplied max; 0.5 s target, 1 s limit)
- 2026-12-07T16:27:06Z occurrence=epic-3-amd64-proof note=amd64 CI run 47865473391: clickToApplied.max 1.351 s (18 samples) past the 1 s gate limit (target 0.5 s) -> content gate FAIL; Epic 2 amd64 0.748 s; local Mac 0.566-0.648 s
- 2026-12-07T21:51:11Z occurrence=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus note=cr fresh 0.75-CPU gates, final tree: cr1 0.440 s, cr2 0.400 s (clickToApplied max, 18 samples; target 0.5 s, limit 1 s)
- 2026-12-07T22:07:32Z occurrence=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus note=amd64 run 47928822231: clickToApplied.max 0.442 s, 0.478 s (was 1.351/1.516 s before 3.5); target 0.5 s met
- 2026-12-08T05:51:51Z occurrence=4-0-epic-3-deferred-cleanup note=cr fresh 0.75-CPU gate ocr-4-0-cr2: clickToApplied max 0.437 s (18 samples; target 0.5 s, limit 1 s); host load 7.9
- 2026-12-10T21:27:33Z owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=load note=retitle_repair(6.2+6.3 merged, U-78)
- 2026-12-11T04:17:43Z occurrence=6-1-the-generator-designs-the-week by=cr note=rework 1 Rush Week gates: clickToApplied past the 1 s limit in 3 of about 6 loaded-host runs (1.52 s; 1.08, 1.63 s at 2 CPUs); rerun max 0.304 s
- 2026-12-11T04:25:24Z occurrence=6-1-the-generator-designs-the-week note=lead_smoke_fresh_local_stack:rush-week_gate_red_twice:clickToApplied_1.705s,1.705s,1.669s_on_day4/5_supplier-late-truck(damp_days);others_0.26-0.30s(bimodal);pulled_into_6.1_rework_2_as_[Smoke]_HIGH
- 2026-12-11T05:32:36Z occurrence=6-1-the-generator-designs-the-week by=harvest note=rework2_fix:maxScenesPerDay_3->6_gives_12_jobs;26/27_rush-week_gates_pass;1_run_2.316s_day4_game2_with_no_job_queue_(unexplained,probe_off);10.1s_holds_in_~6%_of_220_choices_(cause_unknown,inference:product_closes_issue_late)
- 2026-12-11T05:56:22Z occurrence=6-1-the-generator-designs-the-week by=cr note=cr3: completeissueworkflow 5.0 s in all 220 calls; 10.1 s holds (~6%, 2 pre-fix runs) wait after it; handoff 5.1 s close
- 2026-12-11T05:56:22Z status=routed owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=cr note=cr3 measured: rush-week pools 12 add 11-13 irisdb, +0.07-0.09 GiB (2.0 GiB total); for the U-50 memory record
- 2026-12-11T06:24:05Z status=routed owner=6-2b-rush-week-meets-its-timing-targets by=lead note=split_from_6.2_at_plan(U-137)
- 2026-12-11T16:50:10Z status=resolved-by:6-2b-rush-week-meets-its-timing-targets owner=6-2b-rush-week-meets-its-timing-targets by=lead note=at 12 jobs per item (cap 6, U-138) every Rush Week gate click applied within 0.5 s on 2-CPU fresh stacks: implement 8/8 (0.219-0.261 s), QA 2/2 (0.268, 0.208), lead smoke 3/3 (0.310, 0.271, 0.276); probe sent 0.03-0.04 s on every slowest click, so the pools do not delay a choice (even the CR reload's 1.193 s click was sent in 0.032 s, see DW-205)

### DW-86: No test shows SceneProcess.OnResponse returning ReportAction's error after an applied choice (the scene request would not be marked an error)
- source: spec-2-6b-the-choice-is-carried-out.md | severity: low | fix-risk: med | footprint: in-story
- evidence: replacing the ReportAction assignment in OnResponse with a call that drops its status leaves every test green; failing WorkflowActionStatus needs an issue in workflow action error, a fixture 2.6c builds
- 2026-12-05T00:09:36Z status=wontfix-accepted owner=2-6b-the-choice-is-carried-out by=cr note=reopen_if=2.6c stages an issue in workflow action error, or any code reads SceneRequestCount(8) after a failed report
- 2026-12-05T02:05:07Z status=routed owner=2-6d-a-choice-that-was-not-carried-out-can-be-chosen-again by=lead note=reopen_if_met:2.6c_QA_stages_workflow_action_error(ChoiceConfirmed.StageActionError);2.6d_reworks_OnResponse
- 2026-12-05T05:08:51Z status=resolved-by:2-6d-a-choice-that-was-not-carried-out-can-be-chosen-again by=adjudication note=pinned_in_2.6d_tests

### DW-87: docs/api.md text beyond U-30's ruled wording: the not-ready row still says 'the scene is not ready' (an applied scene with a decision answers 202 same or 409 choice-made), and the implement review reworded two sentences (POST /game 'sometimes 10'; repeat choice 'as it then stands')
- source: spec-2-6b-the-choice-is-carried-out.md | severity: low | fix-risk: low | footprint: in-story
- evidence: AC 7 manual check (every error matches the code) fails on docs/api.md l.40; the two reworded sentences are measured-true (keep choice then new game: 6 of 6 answered 200, one after 10.28 s) but were not in the ruled texts
- 2026-12-05T00:09:36Z status=decision-pending owner=burndown by=cr note=veto_window public text; recommend l.40 'the scene is neither ready nor applied' and keep both reworded sentences
- 2026-12-05T00:11:52Z status=resolved-by:2-6b-the-choice-is-carried-out by=adjudication note=lead_ruled_veto_U-31;not-ready_row_reworded;two_sentences_kept

### DW-88: An issue in 'workflow action error' is not repaired by the advance: AD-3's repair is a re-report, which blocks 25 s and fails on that status; only a new analysis or PATCH status=closed closes it
- source: spec-2-6c-the-product-confirms-the-choice.md | severity: low | fix-risk: med | footprint: in-epic
- evidence: measured 2.6/2.6c: re-report on workflow action error blocks 25 s and fails; runissueanalysis 201 and PATCH {status:closed} 200 close it; no OcuRush code reports an error status
- 2026-12-05T00:46:08Z status=wontfix-theoretical owner=2-6c-the-product-confirms-the-choice by=lead note=reopen_if a run shows the product putting an issue in workflow action error on its own

### DW-89: The scene process's closed note in OnResponse is pinned by no test: only a report that closes the issue after the confirmation gave up would show it
- source: spec-2-6c-the-product-confirms-the-choice.md | severity: med | fix-risk: med | footprint: in-epic
- evidence: removing the note leaves every test green (Confirm writes the same row); a report later than 20 s needs a held completion on a real instance
- 2026-12-05T01:53:07Z status=routed owner=2-6d-a-choice-that-was-not-carried-out-can-be-chosen-again by=harvest note=2.6d builds the re-choice path through OcuRush Choice and the scene process again; pin the note there with a staged late report
- 2026-12-05T05:08:51Z status=resolved-by:2-6d-a-choice-that-was-not-carried-out-can-be-chosen-again by=adjudication note=pinned_in_2.6d_tests

### DW-90: docs/api.md said actionError follows only the 20 s wait; the confirmation also sets it at once on workflow action error
- source: spec-2-6c-the-product-confirms-the-choice.md | severity: low | fix-risk: low | footprint: in-story
- evidence: ProductStatusOf maps workflow action error to actionError
- 2026-12-05T01:53:16Z status=resolved-by:2-6c-the-product-confirms-the-choice owner=2-6c-the-product-confirms-the-choice by=lead note=lead reworded under ruling U-33

### DW-91: docs/api.md overclaims the repair: the advance row promises a new request for every carried-out actionError, and repaired is said to mean the product closed the issue
- source: spec-2-6c-the-product-confirms-the-choice.md | severity: med | fix-risk: low | footprint: in-story
- evidence: l.11 says each carried-out actionError is asked again, but RepairOf reports only at a cached workflow action triggered: nothing for workflow action error, which l.82 (U-33) names as an actionError cause. The mark branch asks nothing, and l.82's actionError also follows a failed completion.
- 2026-12-05T02:42:26Z status=decision-pending owner=burndown by=cr note=veto=public text beyond rulings U-32/U-33; proposed wording in the 2.6c spec's Review Findings
- 2026-12-05T02:45:03Z status=resolved-by:2-6c-the-product-confirms-the-choice by=adjudication note=lead_ruled_U-34;docs_l11_l82_reworded_to_match_code

### DW-92: A workflow action triggered cache row on an issue the product already closed makes every later advance re-report it, block 25 s and fail
- source: spec-2-6c-the-product-confirms-the-choice.md | severity: med | fix-risk: low | footprint: in-story
- evidence: Repair reports at a cached workflow action triggered and leaves actionError when the report fails. Confirm's Note can overwrite the scene process's closed note when the list lags an OK report. QA's failed-report test measured 25.2 s per advance, with the turn held.
- 2026-12-05T02:42:26Z status=wontfix-theoretical owner=2-6c-the-product-confirms-the-choice by=cr note=real if a list lags an OK report by 20 s or a play-through advance takes over 20 s; guard: Note never overwrites closed

### DW-93: Confirm's not-final round for a failed or empty issue list read is pinned by no test
- source: spec-2-6c-the-product-confirms-the-choice.md | severity: low | fix-risk: med | footprint: in-story
- evidence: Dropping the size guard in Confirm makes an empty read throw INVALID OREF and leaves the decision awaiting for good, with every test green; staging it needs a failed or empty list read.
- 2026-12-05T02:42:26Z status=wontfix-accepted owner=2-6c-the-product-confirms-the-choice by=cr note=reopen_if=a story stages a failed or empty issue list read for OcuRush Choice (2.6d re-choice); pin it there

### DW-94: The actionError waits of ChoiceConfirmed (AC 2) and ChoiceRepaired.StageActionError leave about 2 s over a 5 s completion; a 10 s completion runs out
- source: spec-2-6c-the-product-confirms-the-choice.md | severity: low | fix-risk: low | footprint: in-story
- evidence: actionError comes 20 s after the completion returns. AC 2's 28 s and the 110-round wait assume the measured 5.0 s completion (13 of 13); docs/api.md says it sometimes takes 10 s.
- 2026-12-05T02:42:26Z status=wontfix-accepted owner=2-6c-the-product-confirms-the-choice by=cr note=reopen_if=an actionError wait fails in ChoiceConfirmed or ChoiceRepaired with a completion of 8 s or more logged

### DW-95: On a re-choice's new analysis the scene process lists the unconfirmed issue (its AD-2 lookup) while AD-3 says no other code reads that issue until productStatus is final
- source: spec-2-6d-a-choice-that-was-not-carried-out-can-be-chosen-again.md | severity: med | fix-risk: high | footprint: in-story
- evidence: SceneProcess.OnRequest lists the issue by uid (a day call: no eventUid) each time Reanalyze's runissueanalysis runs it, while the re-chosen decision is pending/awaiting. A list read never waits on the product (spine Product defects, 2.6); the spec's Design Notes plan the re-run (AD-2 line).
- 2026-12-05T04:42:30Z status=decision-pending owner=burndown by=cr note=recommend by-design plus an AD-3 clause for the scene process's own list lookup on an analysis OcuRush Choice starts again
- 2026-12-05T05:08:51Z status=resolved-by:2-6d-a-choice-that-was-not-carried-out-can-be-chosen-again by=adjudication note=lead_ruled_by-design_U-35;AD-3_exception_clause_added

### DW-96: Test.Boundary does not see SQL on Ens or SC tables passed as a string to a test helper (GameCase.Count, ChoiceApplied.Text), so a test can read them outside a lettered gateway method unseen
- source: spec-2-6d-a-choice-that-was-not-carried-out-can-be-chosen-again.md | severity: med | fix-risk: med | footprint: out-of-footprint
- evidence: QA's ChoiceAgain.ChoiceRequests read Ens.MessageHeader through GameCase.Count and Test.Boundary stayed green; Boundary scans only SQL written inside &sql(, %ExecDirect(, Prepare( and $SYSTEM.SQL.Execute( (its own fixture flags the same query written directly).
- 2026-12-05T04:42:33Z status=routed owner=burndown by=cr note=the 2.6d instance was patched in review (the test now reads only the store); the scanner gap remains
- 2026-12-05T08:23:49Z owner=3-1-late-suppliers-and-the-on-time-kpi-task-1 by=burndown note=overflow:Epic_3_X.0_takes_it_at_epic_start;Boundary_scanner_gap_SQL_strings_passed_to_test_helpers
- 2026-12-05T08:47:01Z owner=3-0-epic-2-deferred-cleanup by=x0 note=Epic_3_split_and_X.0_re-own
- 2026-12-05T12:44:51Z status=resolved-by:3-0-epic-2-deferred-cleanup by=adjudication note=Test.Boundary_flags_Ens/SC_SQL_in_any_string_literal

### DW-97: POST /day/advance answered 500 server-error once: the first advance after the first POST /game on a fresh dev stack (2.6d smoke); not reproduced in 4 more fresh stacks and 7 warm game+advance rounds
- source: spec-2-6d-a-choice-that-was-not-carried-out-can-be-chosen-again.md | severity: med | fix-risk: med | footprint: in-epic
- evidence: lead smoke 2026-12-05 ~05:15Z on ocr-2-6d-smoke-dev: game 200, advance 500 server-error, stack removed before inspection; no engine log (DW-68) to name the cause; candidates (inference): the stray product issue of DW-81, or the production not yet fully started
- 2026-12-05T05:14:17Z status=routed owner=2-7-the-play-through-and-the-content-gate by=lead note=2.7's play-through runs many fresh-stack advances: capture ^ERRORS and the production log on any 500
- 2026-12-05T05:47:19Z status=wontfix-theoretical by=lead note=reopen_if_the_content_gate_capture_shows_a_first-advance_non-200;16_fresh_stacks_green_in_2.7_plan;capture_built_in_2.7

### DW-98: The fault paths inside PlayThrough.Game (a Turn error, a failed scene or decision, an actionError confirmation, the quiet timeout) have no negative test
- source: spec-2-7-the-play-through-and-the-content-gate.md | severity: med | fix-risk: low | footprint: in-story
- evidence: removing the handling of a failed or actionError decision leaves every test green; needs a double of PlayScene or Confirmations
- 2026-12-05T07:08:12Z status=open owner=2-7-the-play-through-and-the-content-gate by=harvest note=QA closes with a double returning each fault: Game errors and Run ends fail
- 2026-12-05T08:19:37Z status=resolved-by:2-7-the-play-through-and-the-content-gate by=adjudication note=Test.PlayThroughFault_8_faults_plus_fail-fast_pin

### DW-99: ci/content-gate.sh's DW-97 capture reads Ens_Util.Log by SQL in an iris session, outside OcuRush.Product.*; AD-1's Rule does not say whether ci/ diagnostics are bound
- source: spec-2-7-the-play-through-and-the-content-gate.md | severity: med | fix-risk: high | footprint: in-story
- evidence: content-gate.sh capture(): SELECT TOP 40 ... FROM Ens_Util.Log, as the spec's AC 8 requires; read-only, printed to the CI log; no other ci/ script reads an Ens table. A fix needs a new AD-1 letter or dropping AC 8's event-log capture.
- 2026-12-05T08:17:26Z status=escalated owner=burndown by=cr note=owner call: confirm AD-1 binds OcuRush classes only (ci/ diagnostics exempt) or drop the event-log capture; measured: no secret in the capture
- 2026-12-05T08:23:50Z status=resolved-by:2-7-the-play-through-and-the-content-gate by=unattended note=decision_sheet_veto_U-36;AD-1_clause_ci_diagnostics

### DW-100: When OCR_CONTENT_GATE_TIMEOUT expires, killing the docker client leaves PlayThrough.Run playing inside IRIS; a rerun on the same stack overlaps it
- source: spec-2-7-the-play-through-and-the-content-gate.md | severity: low | fix-risk: med | footprint: in-story
- evidence: run_bounded kills the host process tree only; the iris session in the container finishes Run before it reads EOF. Stacks are throwaway and a rerun fails loudly (busy or fingerprint faults).
- 2026-12-05T08:17:30Z status=wontfix-accepted owner=2-7-the-play-through-and-the-content-gate by=cr note=reopen_if=a content-gate rerun after a timeout fails with busy or fingerprint faults on the same stack

### DW-101: ci/gate.sh content checks the working-tree playthrough.json, not the committed one, so a commit that leaves out a fresh report passes the local gate
- source: spec-2-7-the-play-through-and-the-content-gate.md | severity: low | fix-risk: med | footprint: in-story
- evidence: suite_content reads content/<season>/playthrough.json from disk; content-gate.sh writes the same file. Requiring the committed blob would break running the gate before a commit; a clean clone's gate fails on the stale report.
- 2026-12-05T08:17:34Z status=wontfix-accepted owner=2-7-the-play-through-and-the-content-gate by=cr note=reopen_if=a pushed commit's ci/gate.sh content fails on a clean clone while it passed in the working tree

### DW-102: The content gate's capture prints at most 20 entries of the day's ^ERRORS (newest first)
- source: spec-2-7-the-play-through-and-the-content-gate.md | severity: low | fix-risk: low | footprint: in-story
- evidence: capture(): For ... Quit:(n="")!(c>=20); the spec says the day's ^ERRORS. The cap keeps a CI log readable; the newest errors are the ones a failed first call made.
- 2026-12-05T08:17:37Z status=wontfix-accepted owner=2-7-the-play-through-and-the-content-gate by=cr note=reopen_if=a DW-97 capture lists 20 ^ERRORS entries and the failing call's error is not among them

### DW-103: PlayThrough.Run hashes the season folder on disk but plays the activated copy; content changed in a running instance without reactivation would get a report for content it never played
- source: spec-2-7-the-play-through-and-the-content-gate.md | severity: low | fix-risk: med | footprint: in-story
- evidence: Run: Loader.Hash(contentDir) after the games, which play Season.Active.Copy. Today the stack is built from the hashed files and activated from them, so the two cannot differ; AD-6's ReloadSeason (Story 5.1) changes content in a running instance.
- 2026-12-05T08:17:39Z status=wontfix-accepted owner=2-7-the-play-through-and-the-content-gate by=cr note=reopen_if=Story 5.1's reload lets a season folder change in a running instance without ActivateSeason before PlayThrough.Run

### DW-104: Reset runs outside the turn lock: Installer.StepNewGame and EnsureSnapshot call Reset directly (latent at docker build; real once a season reloads into a running instance)
- source: epic-2-retro-2026-12-05.md | severity: med | fix-risk: med | footprint: in-epic
- evidence: retro R4: Engine/Turn.cls:72 is the only turn-lock taker; Install/Installer.cls:276,467
- 2026-12-05T08:47:01Z status=routed owner=5-1-reload-a-season-into-a-running-instance by=retro note=retro action item 8
- 2026-12-05T18:42:08Z occurrence=3-0c-stale-completions-and-the-repair-hardened-and-pinned
- 2026-12-07T16:10:26Z occurrence=3-4b-the-day-s-board-and-the-season-s-result note=cr: Board.Close keeps a board for a run an out-of-turn Reset(1) clears mid-make (stale board shown later)
- 2026-12-10T05:35:22Z status=resolved-by:5-1-reload-a-season-into-a-running-instance owner=5-1-reload-a-season-into-a-running-instance by=lead note=5.1:ReloadSeason/StepActivateSeason_turn_hold/refuse_after_played_day;tests_SeasonReload,ReloadGuards,Reset_lock_scan;cr_verified

### DW-105: The turn lock's 5 s wait is shorter than work done under it: a new game during a choice's completion waits 5-10 s, and Repair's report can block 25 s
- source: epic-2-retro-2026-12-05.md | severity: med | fix-risk: med | footprint: in-epic
- evidence: retro R5: Engine/TurnLock.cls:9-10; docs/api.md l.10
- 2026-12-05T08:47:01Z status=routed owner=4-2-one-seat-a-queue-and-a-reset-between-players by=retro note=retro action item 8; also measure a quiet-only reset timing
- 2026-12-06T16:59:45Z occurrence=3-3-humidity-readings-from-the-weather-service-task-3 note=3.3: the advance waits for OcuRush Weather under the turn (+3 s live, 6 s unanswered); state reads may answer busy
- 2026-12-07T16:10:26Z occurrence=3-4b-the-day-s-board-and-the-season-s-result note=cr: a first board's SyncCubes retries a cube lock under the turn (5x2 s twice, ~16 s worst); requests answer busy
- 2026-12-08T19:44:03Z occurrence=4-1-the-page-plays-the-season note=cr: contract and season specs expect advance 200 right after a day's last choice; a busy there turns them red (not seen)
- 2026-12-09T01:48:55Z status=resolved-by:4-2-one-seat-a-queue-and-a-reset-between-players by=adjudication note=busy handover skipped and retried on next poll (SeatHandover TestAHandoverWhileTheTurnIsHeldIsSkippedAndTheNextPollDoesIt, mutation red in QA and CR); live advances retry busy (contract/season specs); 5 s wait unchanged as ruled (R-4); quiet handover 176 ms

### DW-106: Reset reads every product issue in one 1000-row page; a long-running instance with 1000+ issues makes every reset fail and leaves the game resetting
- source: epic-2-retro-2026-12-05.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: retro R9: Engine/Reset.cls:239; Product/Dataset.cls:76-77
- 2026-12-05T08:47:01Z status=routed owner=8-2-the-demo-profile-runs-unattended by=retro note=retro action item 8: page or filter ClearIssues and measure the product's issue count on a long-running instance
- 2026-12-10T08:50:49Z occurrence=5-1b-the-content-guide-and-the-reset-s-settle-wait
- 2026-12-13T15:41:11Z status=resolved-by:8-2-the-demo-profile-runs-unattended owner=8-2-the-demo-profile-runs-unattended by=lead note=Reset pages product issues (ListAllRecords); paged-read mutation red (QA)

### DW-107: No cube sync for issues: AD-1 (a) lists SynchIssueCube and AD-5 step 4 asks reset to sync every cube the board reads, but no OcuRush class calls it
- source: epic-2-retro-2026-12-05.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: retro R10; nothing in Epic 2 reads an issue cube
- 2026-12-05T08:47:01Z status=routed owner=3-4b-the-day-s-board-and-the-season-s-result by=retro note=retro action item 8
- 2026-12-07T16:13:29Z status=resolved-by:3-4b-the-day-s-board-and-the-season-s-result owner=3-4b-the-day-s-board-and-the-season-s-result by=lead note=adjudicated: Reset.SyncIssueCube step after the issues are deleted (AD-1 (a) SynchIssueCube); pinned Reset:TestAResetSyncsTheIssueCube, Scene:TestAResetClearsTheWorkAfterTheMarkAndAgainAfterTheIssues, BoardRoles:TestANewGameOverHttpSyncsTheIssueCubeAndLeavesNoBoard, ProductMemberMap

### DW-108: The season score rule is recorded nowhere: which RushLedger accounts, which constants, how they combine
- source: epic-2-retro-2026-12-05.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: Epic 3 readiness 2026-12-05: fixture-3day rules hold only maxScenesPerDay
- 2026-12-05T08:47:01Z status=routed owner=3-4b-the-day-s-board-and-the-season-s-result by=readiness note=decide in 3.4b's plan within AD-6/AD-16; public text is a veto item
- 2026-12-07T16:13:29Z status=resolved-by:3-4b-the-day-s-board-and-the-season-s-result owner=3-4b-the-day-s-board-and-the-season-s-result by=lead note=adjudicated: score = rules.score.start + sum of every RushLedger line (Content.Score, KPI OcuRushLedger); pinned BoardRule:TestTheScoreIsTheStartPlusEveryLedgerLine (25,000 start), ContentLoader:TestAScoreRuleIsChecked/TestAMalformedScoreRuleIsRefused, BoardScene, BoardContract, PlayThroughRun

### DW-109: How an effect verb schedules a later-day consequence is recorded nowhere: where it is stored, its AD-6 vocabulary term, and the reset registry covering it
- source: epic-2-retro-2026-12-05.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: Epic 3 readiness 2026-12-05
- 2026-12-05T08:47:01Z status=routed owner=3-4-choices-come-back-on-later-days by=readiness note=decide in 3.4's plan; stored-data format is a veto item
- 2026-12-07T05:22:40Z status=resolved-by:3-4-choices-come-back-on-later-days by=adjudication note=stored in OcuRush_Store.Consequence (LaterRule, LaterScene, LaterNotCarried); AD-6 term 'later effect', vocabulary later entry (ContentVocabulary:TestEveryLaterVerbWritesNoProductRow, ContentLoader:TestALaterEffectIsChecked); reset covers it via the store reset, registry unchanged (LaterScene:TestAResetRemovesEveryScheduledConsequence + mutation, GameCase.Unclean); ruled U-61

### DW-110: Nothing at write time keeps the service password out of an engine-log row's Text: Log.Record writes whatever error text it is given (U-41 condition: no logged Text ever holds the password)
- source: spec-3-0-epic-2-deferred-cleanup.md | severity: med | fix-risk: low | footprint: in-story
- evidence: deferred by 3.0 implement; the password search only finds it after the fact
- 2026-12-05T10:13:56Z status=open owner=3-0-epic-2-deferred-cleanup by=harvest note=code review patches a write-time guard (redact via Gateway.SecretIn before the row is saved) with a test
- 2026-12-05T11:20:44Z status=resolved-by:3-0-epic-2-deferred-cleanup by=cr note=Gateway.Rest withholds the password in every error it returns; EngineLog gateway-error test; mutation red

### DW-111: The content gate's withheld branches are pinned by the shape of the generated lines, not by a run whose SecretIn answers 1 or -1
- source: spec-3-0-epic-2-deferred-cleanup.md | severity: low | fix-risk: low | footprint: in-story
- evidence: deferred by 3.0 implement
- 2026-12-05T10:13:56Z status=open owner=3-0-epic-2-deferred-cleanup by=harvest note=QA pins with a shimmed SecretIn answering 1 and -1
- 2026-12-05T10:31:19Z status=resolved-by:3-0-epic-2-deferred-cleanup by=adjudication note=QA_session_shim_pins_SecretIn_1,-1,0;4_mutations_red

### DW-112: Test.Boundary's literal rule misses SQL on Ens/SC tables held in a class parameter, split over concatenated literals or with a delimited schema name
- source: spec-3-0-epic-2-deferred-cleanup.md | severity: low | fix-risk: med | footprint: in-story
- evidence: The rule reads each ObjectScript literal on its own and no parameter value; no such form is in src/OcuRush (review search)
- 2026-12-05T11:20:47Z status=wontfix-accepted owner=3-0-epic-2-deferred-cleanup by=cr note=reopen_if=a review or rg of src/OcuRush/Test finds Ens/SC SQL in a parameter or a split literal

### DW-113: A production host that stops after a GameCase test's cleanup writes an engine-log row the cleanup misses; a later test's exact row count could see it
- source: spec-3-0-epic-2-deferred-cleanup.md | severity: low | fix-risk: med | footprint: in-story
- evidence: OnAfterOneTest resets, then deletes rows above the mark; ChoiceOperation polls every 0.5 s and logs its stop after a reset. Seen in no run (gate 384/384)
- 2026-12-05T11:20:52Z status=wontfix-accepted owner=3-0-epic-2-deferred-cleanup by=cr note=reopen_if=a test fails an engine-log row count with an extra row that names an earlier test's work

### DW-114: The content gate's four capture sessions (their SQL and row format) run only on a real stack whose gate failed; the shell test shims their text
- source: spec-3-0-epic-2-deferred-cleanup.md | severity: low | fix-risk: med | footprint: out-of-footprint
- evidence: tests/ci/content-gate.test.sh runs only the guard lines; the 3.0 review ran them once on ocr-3-0-cg: four captures, the failure row, no withheld, no SQLCODE
- 2026-12-05T11:20:52Z status=wontfix-accepted owner=3-0-epic-2-deferred-cleanup by=cr note=reopen_if=a content-gate failure prints an SQLCODE or a terminal error in place of a capture

### DW-115: The IPM package would install OcuRush.Test (the probe dispatch class with its echo and credential routes, the unscrubbed gateway double) on a judge's instance: Installer.Run loads every class under src/OcuRush
- source: spec-3-0-epic-2-deferred-cleanup.md | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: Installer.ClassFiles leaves out only BI/Late and itself; Story 8.1's module.xml calls the same Run; the images are DW-46 (8.2). Seen in the 3.0 rework re-review (probe echo route)
- 2026-12-05T12:38:43Z status=routed owner=8-1-the-ipm-package by=cr note=8.1 leaves src/OcuRush/Test out of the package, or the installer loads it only for the test profile
- 2026-12-05T13:03:57Z note=Planner_condition:a_check_fails_if_OcuRush.Test_or_the_probe_app_gets_back_into_the_package
- 2026-12-13T07:00:09Z status=resolved-by:8-1-the-ipm-package owner=8-1-the-ipm-package by=lead note=module.xml FileCopy skips Test/ (TESTONLY); ipm-test.sh asserts 0 OcuRush.Test classes, no Test folder, no /ocurush-test-probe; package.test.sh mutation red

### DW-116: The engine log has no row cap or rate limit: a burst of failing public requests through Turn.Failed can grow OcuRush_Engine.Log without bound (U-41 condition b, half met: Text and Subject are capped)
- source: spec-3-0-epic-2-deferred-cleanup.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: Planner check of 8d668fc 2026-12-05: Log.cls caps TEXTMAX 4000 and SUBJECTMAX 200 only; EngineLog.cls has no burst test
- 2026-12-05T13:04:37Z status=routed owner=3-0c-stale-completions-and-the-repair-hardened-and-pinned by=lead note=row cap or rate limit on the Turn.Failed write plus a burst test; lands no later than Story 8.2 and before the demo's 24-hour unattended run (release gate)
- 2026-12-05T19:20:42Z status=resolved-by:3-0c-stale-completions-and-the-repair-hardened-and-pinned by=adjudication note=10000-row_cap_plus_one_log-full_marker_by_id_span;Routes:TestABurstOfFailingRequestsStopsAtTheLogsRowCap;U-41(b)_met;8.2_purge_oldest_first_and_clears_marker(U-46_c2)

### DW-117: A late completion with the same letter as the current decision counts as an Apply error against the new decision (ApplyErrors), so a stale completion can help fail a scene
- source: spec-3-0b-every-scene-reaches-a-final-state.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: deferred by 3.0b implement; the stale-completion guard (ChosenAt on ChoiceRequest) is 3.0c's R2
- 2026-12-05T14:34:10Z status=routed owner=3-0c-stale-completions-and-the-repair-hardened-and-pinned by=harvest note=3.0c's ChosenAt guard refuses the stale completion before Apply counts it; add the test
- 2026-12-05T19:20:42Z status=resolved-by:3-0c-stale-completions-and-the-repair-hardened-and-pinned by=adjudication note=ChosenAt+Completing_ownership;ChoiceStale:TestALateCompletionWithTheSameLetterIsRefusedAndNotCounted;ChoiceApplied:TestALateCompletionWithTheDecisionsLetterIsRefusedBeforeItCounts

### DW-118: RepairOne's branches that stage a failing report or leave a non-final product status have no test; a mutation marking repaired after a failed report passes every ChoiceRepaired test
- source: spec-3-0c-stale-completions-and-the-repair-hardened-and-pinned.md | severity: med | fix-risk: low | footprint: in-story
- evidence: deferred by 3.0c implement (src/OcuRush/Engine/Advance.cls RepairOne); needs a ReportAction double or an issue at workflow action error
- 2026-12-05T17:53:58Z status=routed owner=3-0c-stale-completions-and-the-repair-hardened-and-pinned by=harvest note=3.0c QA adds the pinning test with a demonstrated mutation
- 2026-12-05T19:20:42Z status=resolved-by:3-0c-stale-completions-and-the-repair-hardened-and-pinned by=adjudication note=AdvanceRepair(4_tests)+ChoiceRepaired:TestAnIssueInWorkflowActionErrorIsLeftAsItIsByTheAdvance;mutations_red

### DW-119: Two intermittent first-run failures in the 3.0c review gate: Issues:TestAStrayIssueOfAGameKpiIsDeletedByTheReset (one assertion) and Scene:TestARequestForASettledSceneOrAnotherIssueWritesNothing (helper could not hold the product's analysis queue); both batches passed whole on rerun
- source: spec-3-0c-stale-completions-and-the-repair-hardened-and-pinned.md | severity: low | fix-risk: med | footprint: in-epic
- evidence: 3.0c code review unit gate, fresh stack; both green on rerun; not caused by 3.0c (inference)
- 2026-12-05T19:20:42Z status=wontfix-accepted owner=3-0c-stale-completions-and-the-repair-hardened-and-pinned by=adjudication note=reopen_if=either test fails again in any gate or the amd64 proof; then route to the epic-3 burn-down with a capture

### DW-120: An in-place code upgrade that changes the reset registry, activating a season after a game on the new code landed trucks, makes Reset(1) skip the shipment table, so the new snapshot keeps those trucks Delivered
- source: spec-3-1-the-supplier-on-time-kpi-task-1.md | severity: med | fix-risk: med | footprint: out-of-epic
- evidence: 3.1 code review (Rejected list): every install is fresh today, so unreachable until a season is reloaded into a running instance
- 2026-12-05T21:47:20Z status=routed owner=5-1-reload-a-season-into-a-running-instance by=adjudication note=5.1 resets with the current registry before retaking the snapshot, or refuses a reload over a game that landed trucks; test it
- 2026-12-06T00:20:25Z occurrence=3-1b-trucks-from-late-suppliers-slip note=updatedEta_now_a_registry_column:Reset(1)_over_an_older-registry_snapshot_leaves_a_slip_in_the_new_snapshot
- 2026-12-10T05:35:22Z status=resolved-by:5-1-reload-a-season-into-a-running-instance owner=5-1-reload-a-season-into-a-running-instance by=lead note=5.1:ReloadSeason/StepActivateSeason_turn_hold/refuse_after_played_day;tests_SeasonReload,ReloadGuards,Reset_lock_scan;cr_verified

### DW-121: NFR1's 1 s reset has not been measured on the demo host or the amd64 runner; a 2-CPU-limited container stands in (0.672-0.711 s with 4 restore workers)
- source: spec-3-1-the-supplier-on-time-kpi-task-1.md | severity: low | fix-risk: low | footprint: in-epic
- evidence: 3.1 code review; content gate reset.max 0.642 s on this Mac
- 2026-12-05T21:47:20Z status=wontfix-accepted owner=3-1-the-supplier-on-time-kpi-task-1 by=adjudication note=reopen_if=the amd64 CI or demo-host play-through report shows reset.max above 1 s
- 2026-12-05T22:10:11Z note=Planner_measures_reset_after_a_full_game_on_the_2vCPU_demo_host_at_first_deployment_beside_the_amd64_check(U-47)
- 2026-12-07T01:11:21Z occurrence=3-3b-damp-weather-is-a-humidity-scene note=fresh ocr-3-3b-cg gate reset.max run1=0.802s run2=0.704s: first fresh reset under 1s (implement run1 was 1.35s)
- 2026-12-07T05:21:29Z occurrence=3-4-choices-come-back-on-later-days note=cr gates fresh ocr-3-4-cg 0.774/0.715 s, ocr-3-4-cg2 0.801/0.811 s (reset max, 3 samples; limit 2 s)
- 2026-12-07T16:10:27Z occurrence=3-4b-the-day-s-board-and-the-season-s-result note=cr final gates fresh ocr-3-4b-cg3 0.794 s, ocr-3-4b-cg4 0.815 s (reset max, 3 samples; limit 2 s)
- 2026-12-07T16:27:06Z occurrence=epic-3-amd64-proof note=amd64 CI run 47865473391 (ci-check/epic3-amd64, 864d5c0, 2-vCPU GitHub runner): reset.max 1.768 s (3 samples; target 1 s, limit 2 s), above 1 s: reopen_if met; Epic 2's amd64 run was 0.649 s; rerun pending (Planner rule: repeats on a second fresh run -> route to a story before 8.2)
- 2026-12-07T16:34:44Z status=routed owner=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus by=lead note=reopened: reopen_if met twice on amd64 (1.768 s, 2.333 s); fix-forward Story 3.5 (inbox=U-64); Planner rule: repeats on a second fresh run -> a story before 8.2
- 2026-12-07T21:51:11Z occurrence=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus note=cr fresh 0.75-CPU gates, final tree: cr1 0.818 s, cr2 0.752 s (reset max, 3 samples; target 1 s, limit 2 s)
- 2026-12-07T22:07:32Z occurrence=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus note=amd64 run 47928822231 attempts 1+2 on 214a3a4 (2-vCPU runner): reset.max 0.667 s, 0.663 s; local 0.75-CPU cr gates 0.818, 0.752 s
- 2026-12-07T22:07:32Z status=resolved-by:3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus by=adjudication note=reset back under the 1 s target on the amd64 runner twice (0.667/0.663 s) after the SQL restore; demo-host reading stays with the Planner at first deployment (U-47)

### DW-122: A failed task-1 KPI or supplier read inside World.Plan has no test (Plan names its REST reader classes directly; its four sibling reads share the gap)
- source: spec-3-1b-trucks-from-late-suppliers-slip.md | severity: med | fix-risk: med | footprint: in-story
- evidence: deferred by 3.1b implement (src/OcuRush/Engine/World.cls Plan): same $$$ThrowOnError shape as the sibling reads
- 2026-12-05T23:09:08Z status=open owner=3-1b-trucks-from-late-suppliers-slip by=harvest note=3.1b code review: add a seam test for the advance answering an error with nothing written, or dispose with a reopen_if
- 2026-12-06T00:22:38Z status=resolved-by:3-1b-trucks-from-late-suppliers-slip by=adjudication note=KPI_read_failure:Slip:TestAFailedKpiReadFailsTheDayAndWritesNothing(stored-KPI_seam);supplier_read:empty_list_refused_by_KeyByUid(SupplierOnTime:TestTheSharesByIdNameEverySupplier,mutation_red)

### DW-123: CustomCubes writes OCRTEST- humidity rows; once a humidity issue-raising KPI exists, the product's minute task may raise a non-game issue the reset does not remove, breaking the next test's start check
- source: spec-3-1c-a-late-truck-is-a-supplier-scene.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: 3.1c plan found the same hazard for supplier rows and moved them to an unraised kind
- 2026-12-06T00:45:11Z status=routed owner=3-3b-damp-weather-is-a-humidity-scene by=adjudication note=move CustomCubes' humidity test rows to a kind no KPI raises, as 3.1c did for supplier rows
- 2026-12-07T01:12:45Z status=resolved-by:3-3b-damp-weather-is-a-humidity-scene by=adjudication note=CustomCubes readings peak 64 and 76 below Content.Humidity threshold MINVAL 77 (CustomCubes:TestCubesReadTheirRows reads the floor from the dictionary)

### DW-124: The fixture's advanceToReady max is 2.347 s against the 2 s target (NFR1) since days 2 and 3 carry a second scene; clickToApplied max 0.505 s against 0.5 s
- source: spec-3-1c-a-late-truck-is-a-supplier-scene.md | severity: med | fix-risk: med | footprint: in-epic
- evidence: deferred by 3.1c implement: content gate on a fresh stack, pool 6: reset 0.695 s, advanceToReady 2.347 s (9 samples, 3.1b was 1.543 s), clickToApplied 0.505 s (15 samples); the supplier compose adds a KPI read, a truck read and one purchase-order-line read per part to each advance
- 2026-12-06T03:32:26Z status=open owner=3-1c-a-late-truck-is-a-supplier-scene by=harvest note=3.1c code review: measure where the advance's added time goes and fix in story, or route with evidence (clicks are DW-85's)
- 2026-12-06T05:02:17Z status=routed owner=6-2-a-first-draft-of-rush-week-monday-to-wednesday by=cr note=cr: a day's 2nd scene waits +1.0s as the product starts 1 analysis per 1s CallInterval (AD-15); compose<=80ms; spec Verification
- 2026-12-06T05:12:37Z note=Planner 2026-12-06: 6.2 bullet written (measure Rush Week's busiest day first; a fix to the 1 s poll or the queuing comes to the Planner as a veto item before AD-15 changes; 2 s target stays)
- 2026-12-06T07:58:00Z occurrence=3-2-the-next-expiring-lot-api-task-2 note=cr 3.2 content gate, fresh ocr-3-2-cg: advanceToReady max 2.282 s (9 samples); reset max 0.703 s
- 2026-12-06T10:43:16Z occurrence=3-2b-the-expiry-scene-names-the-next-good-lot note=cr content gate fresh ocr-3-2b-cg: advanceToReady max 2.353 s (9 samples, limit 4 s); reset max 0.681 s; 3.2b adds one next-lot read per expiry compose
- 2026-12-06T16:59:45Z occurrence=3-3-humidity-readings-from-the-weather-service-task-3 note=cr content gate fresh ocr-3-3-cg: advanceToReady max 2.255 s (9 samples, limit 4 s); recorded weather call about 0.1 s
- 2026-12-06T20:09:32Z occurrence=3-3c-the-live-forecast-is-fetched-ahead-of-the-advance note=cr content gate fresh ocr-3-3c-cg: advanceToReady max 2.365 s (9 samples, limit 4 s); reset max 0.694 s
- 2026-12-07T01:11:21Z occurrence=3-3b-damp-weather-is-a-humidity-scene note=fresh ocr-3-3b-cg gate advanceToReady.max run1=2.484s run2=2.361s (target 2s, limit 4s); day 1 has two scenes
- 2026-12-07T05:21:29Z occurrence=3-4-choices-come-back-on-later-days note=cr gates fresh ocr-3-4-cg 2.501/2.339 s, ocr-3-4-cg2 2.385/2.175 s (advanceToReady max, 9 samples; limit 4 s)
- 2026-12-07T14:23:11Z occurrence=3-4b-the-day-s-board-and-the-season-s-result note=implement content gate fresh ocr-3-4b-cg: advanceToReady max 2.614 s (limit 4 s); reset max 0.787 s; busiest-day scene ready 1.48-1.72 s (3 s figure)
- 2026-12-07T16:10:26Z occurrence=3-4b-the-day-s-board-and-the-season-s-result note=cr final gates fresh ocr-3-4b-cg3 1.887 s, ocr-3-4b-cg4 2.214 s (advanceToReady max; 2 s target, 4 s limit)
- 2026-12-07T16:10:27Z occurrence=3-4b-the-day-s-board-and-the-season-s-result note=cr PlayThroughRun 1st run fresh f1: one advance 10.543 s (limit 4); rerun passed; product analysis queue waited 4.4 s
- 2026-12-07T16:27:07Z occurrence=epic-3-amd64-proof note=amd64 CI run 47865473391: advanceToReady.max 2.658 s (9 samples; limit 4 s); Epic 2 amd64 1.259 s
- 2026-12-07T21:51:11Z occurrence=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus note=cr fresh 0.75-CPU gates, final tree: cr1 2.718 s, cr2 2.514 s (advanceToReady max, 9 samples; target 2 s, limit 4 s)
- 2026-12-07T22:07:32Z occurrence=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus note=amd64 run 47928822231: advanceToReady.max 2.592 s, 2.540 s (target 2 s; P-1 with 6.2)
- 2026-12-08T05:51:51Z occurrence=4-0-epic-3-deferred-cleanup note=cr fresh 0.75-CPU gate ocr-4-0-cr2: advanceToReady max 2.690 s (9 samples; target 2 s, limit 4 s); host load 7.9
- 2026-12-09T20:33:23Z occurrence=5-0-epic-4-deferred-cleanup
- 2026-12-10T05:50:23Z occurrence=epic5-amd64_48480677902@59f617c:adv2.648,click0.601,reset1.081(all_over_target,inside_limits;reset_was_0.632_at_epic4_head) by=lead
- 2026-12-10T21:27:33Z owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=load note=retitle_repair(6.2+6.3 merged, U-78)
- 2026-12-11T00:36:30Z occurrence=6-1-the-generator-designs-the-week note=Rush Week advanceToReady max 3.44 s (limit 4 s; three scenes a day; copied fixture scenes); two first-attempt gate runs failed on timing on a loaded host and passed on the next
- 2026-12-11T01:33:43Z occurrence=6-1-the-generator-designs-the-week by=cr note=cr 2CPU: 1 analysis per 1s poll; CallInterval<1 acts as 1; pool 3 double-dispatch; 3 scenes 3.1-3.5s, 2 scenes 1.6-1.9s
- 2026-12-11T04:17:45Z occurrence=6-1-the-generator-designs-the-week by=cr note=rework 1, two scenes a day (U-135): advanceToReady max rush-week 2.254 s, fixture 2.308 s; 2 CPUs 2.04-2.51 s; replaces 6.1's 3.44 s; amd64 rerun owed
- 2026-12-11T05:32:36Z note=6.1_rework2_harvest:frontmatter_item1(3.5s_advance_margin)_stale:rework1_measured_advanceToReady_max_2.25-2.32s by=harvest
- 2026-12-11T06:24:05Z status=routed owner=6-2b-rush-week-meets-its-timing-targets by=lead note=split_from_6.2_at_plan(U-137)
- 2026-12-11T09:18:22Z status=routed owner=6-2b-rush-week-meets-its-timing-targets by=lead note=6.2 rework 1 lets humidity-thursday match days 1-4, so in LIVE weather a damp Monday to Wednesday raises all three kinds (U-135's 4.118 s amd64 case); the recorded week is unchanged. 6.2b's timing work must cover a live three-kind day or say why it cannot occur on the demo host.
- 2026-12-11T12:18:17Z status=routed owner=6-2c-the-advance-and-the-reset-meet-their-timing-targets by=lead note=moved with its epics bullet at 6.2b's plan (split, decide); plan input: 6.2b spec M2/M6 advance numbers, 1.0 s analysis spacing, 5.9 s lock wait
- 2026-12-11T16:57:41Z occurrence=6-2b-rush-week-meets-its-timing-targets by=lead note=hosted amd64 run 48829607263 (1a7631f): advanceToReady max 3.003 s, reset max 1.481 s (both over target, inside limits)
- 2026-12-11T22:22:31Z status=wontfix-accepted owner=6-2c-the-advance-and-the-reset-meet-their-timing-targets by=lead note=U-139 veto (B): AD-17, NFR1 and the gate unchanged; 6.2c reports the product-queue wait beside each advance (probe.queue: 2-scene days wait 1.40-1.95 s of 1.88-2.47 s; without it 0.37-0.57 s); the 2 s target miss is recorded as measured; click 0.5 s target misses stay tracked under DW-212 (8-2) and DW-205 (burndown); reopen_if=owner reverses U-139 (option A: AD-17+NFR1 amendment)

### DW-125: SeasonActivation failed 6 of 15 methods once on a fresh stack (TestReloadsTheSeasonRowWhenTheRecordIsKeptAndTheRowIsGone first) and left a second season active; passed 6 times after
- source: spec-3-1c-a-late-truck-is-a-supplier-scene.md | severity: med | fix-risk: med | footprint: in-epic
- evidence: deferred by 3.1c implement: batch Production ResetRegistry SeasonActivation ServiceUser on the first fresh gate stack of pass 2; unverified; nothing in 3.1c touches activation
- 2026-12-06T03:32:26Z status=open owner=3-1c-a-late-truck-is-a-supplier-scene by=harvest note=3.1c code review: rerun the batch on fresh stacks and read the engine log of a failing run; a second active season is a correctness defect if real
- 2026-12-06T05:02:17Z status=wontfix-accepted owner=3-1c-a-late-truck-is-a-supplier-scene by=cr note=reopen_if=a second SeasonActivation failure; 4 fresh-stack first-batch reruns 46/46 in cr, 6 passes in implement
- 2026-12-06T05:05:29Z by=adjudication note=lead_accepts_wontfix-accepted:4_fresh_first-batch_reruns_46/46;reopen_if=second_failure

### DW-126: The supplier-late-truck stakes text equates the KPI's rounded-up share with the counts beside it (255 of 293 shown as 88 percent; 87.0)
- source: spec-3-1c-a-late-truck-is-a-supplier-scene.md (code review) | severity: med | fix-risk: low | footprint: in-story
- evidence: The stakes text fills {share} with the task-1 KPI value, which the product rounds up (platform-facts: 89.49 gives 90): fixture day 2 shows 255 of 293 (87.0%) as 88, day 3 170 of 282 (60.3%) as 61; the text is ruled word for word (U-49)
- 2026-12-06T05:02:21Z status=decision-pending owner=burndown by=cr note=public text call; e.g. stakes ends '...{onTime} arrived on time; the product's on-time KPI gives {supplier} {share} percent.'
- 2026-12-06T05:05:29Z status=routed owner=3-2b-the-expiry-scene-names-the-next-good-lot by=adjudication note=lead ruling U-51: stakes becomes 'Its parts are worth {worth} at cost. {supplier} has delivered {delivered} trucks, {onTime} of them on time, and its on-time score stands at {share}.' (no ratio claimed; share stays the task-1 KPI value); 3.2b applies it with its scene text work, updates pinning tests and playthrough.json
- 2026-12-06T10:44:16Z status=resolved-by:3-2b-the-expiry-scene-names-the-next-good-lot by=adjudication note=supplier-late-truck.json carries U-51 sentence; pinned by SupplierScene:TestTheLateTruck... (mutation red) and ExpiryScene stakes assertions

### DW-127: The public GET /lots/next/<itemId> has no rate limit: each answered request writes one call-log row (cleared only by a reset or new game) and reads the whole stock; a flood grows the call log and fills the seated player's 'what is real here' view
- source: spec-3-2-the-next-expiring-lot-api-task-2.md (plan) | severity: med | fix-risk: low | footprint: out-of-epic
- evidence: plan 3.2 Design Notes 3 'Residual': one product stock read (11-14 ms) and one CallLog row per answered request; refusals write nothing; unauthenticated by design (task 2)
- 2026-12-06T05:27:06Z status=routed owner=8-2-the-demo-profile-runs-unattended by=plan note=lead ruling U-52: 8.2 owns a rate limit at the proxy or a call-log cap for the public read, with a test; Planner asked before an 8.2 bullet is written
- 2026-12-06T07:58:00Z occurrence=3-2-the-next-expiring-lot-api-task-2 note=cr 3.2: no cap on parallel reads either; view part fixed here (reads log run only); CallLog has no Run/Day index
- 2026-12-06T08:00:14Z note=3.2 code review: public reads now log with the run only (out of the seated player's day-call lists; the Planner's 'keep public reads out of the view' is met); residuals for 8.2: State.Calls scans the call log (no Run/Day index; an index is a stored-data change), no cap on parallel public reads
- 2026-12-08T20:14:57Z occurrence=4-2-one-seat-a-queue-and-a-reset-between-players note=4.2 R-3: a cross-site simple POST /seat can fill queue places (each expires after queueIdleSeconds 120 s); 8.2 proxy per-address limits cover /seat too
- 2026-12-13T15:41:11Z status=resolved-by:8-2-the-demo-profile-runs-unattended owner=8-2-the-demo-profile-runs-unattended by=lead note=app cap via ^OcuRush.PublicCalls (1000 per run, no call-log row past it) plus nginx 5 r/s burst 10 in any letter case; probes in ci/demo-test.sh

### DW-128: An expiry scene whose lead part has no good lot left cannot be composed and fails after 10 s (no next lot to name); unreachable on fixture-3day, reachable in a season with designed shortages
- source: spec-3-2b-the-expiry-scene-names-the-next-good-lot.md (plan) | severity: med | fix-risk: low | footprint: out-of-epic
- evidence: plan 3.2b Design Notes 7: the event carries no next, the composer refuses, final-state rules fail the scene; every fixture part has a good lot on days 1-3
- 2026-12-06T08:18:14Z status=routed owner=6-1-the-generator-designs-the-week by=plan note=lead ruling U-53: 6.1's design keeps a good lot of every part whose lot crosses the expiry line, and its content gate shows it; Planner asked before a 6.1 bullet is written
- 2026-12-11T01:33:43Z status=resolved-by:6-1-the-generator-designs-the-week owner=6-1-the-generator-designs-the-week by=cr note=RushWeek.TestTheWeekBites: every crossing part keeps a good lot; GoodLotFaults fails the gate otherwise; report pass

### DW-129: Engine.Weather.Take's branch for an insert that failed while the product already holds the row has no test
- source: spec-3-3-humidity-readings-from-the-weather-service-task-3.md | severity: low | fix-risk: low | footprint: in-story
- evidence: deferred by 3.3 implement: deleting the branch keeps every test green (Weather.cls:Take)
- 2026-12-06T15:47:44Z status=open owner=3-3-humidity-readings-from-the-weather-service-task-3 by=harvest note=3.3 code review: pin it with a test now if mechanical (LOW, two-way)
- 2026-12-06T16:59:45Z status=resolved-by:3-3-humidity-readings-from-the-weather-service-task-3 by=cr note=QA Weather:TestATakeOfADayWhoseReadingIsAlreadyHeldIsWritten pins it; mutation recorded; green on fresh ocr-3-3-f2
- 2026-12-06T17:02:21Z by=adjudication note=lead_accepts_resolved:QA_test_Weather:TestATakeOfADayWhoseReadingIsAlreadyHeldIsWritten+mutation

### DW-130: No test checks that a refused advance leaves no WeatherCall or HumidityReading row
- source: spec-3-3-humidity-readings-from-the-weather-service-task-3.md | severity: low | fix-risk: low | footprint: in-story
- evidence: deferred by 3.3 implement: refusal tests assert codes and no lot/event/scene only (Test/Advance.cls)
- 2026-12-06T15:47:44Z status=open owner=3-3-humidity-readings-from-the-weather-service-task-3 by=harvest note=3.3 code review: add the weather-row assertion to the refusal tests if mechanical
- 2026-12-06T16:59:45Z status=resolved-by:3-3-humidity-readings-from-the-weather-service-task-3 by=cr note=QA Advance:TestARefusedAdvanceMakesNoWeatherCall pins it; mutation recorded; green on fresh ocr-3-3-f2
- 2026-12-06T17:02:21Z by=adjudication note=lead_accepts_resolved:QA_test_Advance:TestARefusedAdvanceMakesNoWeatherCall+mutation

### DW-131: DecisionAdapter.OnTask skips the weather loop of a pass whose decision loop failed
- source: spec-3-3-humidity-readings-from-the-weather-service-task-3.md | severity: low | fix-risk: low | footprint: in-story
- evidence: deferred by 3.3 implement: a persistent choice-send error stops weather calls each pass; each advance then waits 6 s and fails with the existing server-error (DecisionAdapter.cls:OnTask)
- 2026-12-06T15:47:44Z status=open owner=3-3-humidity-readings-from-the-weather-service-task-3 by=harvest note=3.3 code review: decide whether the loops are independent; patch if low fix-risk
- 2026-12-06T16:59:45Z status=wontfix-theoretical by=cr note=a claim is never undone, so a failed choice send never recurs; real only if Decision.Claim/Unsent throws every pass
- 2026-12-06T17:02:21Z by=adjudication note=lead_accepts_wontfix-theoretical:claims_never_undone;reopen_if=Decision.Claim/Unsent_throws_every_pass

### DW-132: The installer's Weather: line can state an untrue reason: a failed read of the locations prints 'the product holds 0 warehouses, not one'
- source: spec-3-3-humidity-readings-from-the-weather-service-task-3.md | severity: low | fix-risk: low | footprint: in-story
- evidence: Engine.Weather.Warehouse counts a failed Dataset.ListRecords as 0 rows, and Check's Catch reports any runtime error as 'not-reached' (its point may be empty); StepWeather prints either in the install log a judge reads. Exact texts: 'Weather: recorded (the product holds 0 warehouses, not one)' and 'Weather: recorded (the forecast service did not resolve the warehouse at <point or empty>: not-reached)'
- 2026-12-06T16:59:50Z status=decision-pending owner=burndown by=cr note=public text beyond U-54 for the lead: rule the wording of a failed locations read and of a check that threw
- 2026-12-06T17:02:26Z by=adjudication note=lead_ruling_U-55(a)_filed;route_to_3.3c_once_its_key_exists_(story_boundary)
- 2026-12-06T17:07:59Z status=routed owner=3-3c-the-live-forecast-is-fetched-ahead-of-the-advance by=lead note=U-55(a):3.3c_AC_bullet_carries_the_ruled_texts
- 2026-12-06T20:12:00Z status=resolved-by:3-3c-the-live-forecast-is-fetched-ahead-of-the-advance by=adjudication note=U-55 texts word for word in the final tree; pinned by Installer:TestTheWeatherLineStatesOnlyTrueReasons (WeatherListDouble, WeatherThrowDouble); CR verified

### DW-133: Weather.Prefetch and Weather.Ahead error paths have no test of their own (the second Stale check under the world lock, the WorldLock.Take error branch, the Catch that frees both locks, Ahead's Catch that must not fail the advance)
- source: spec-3-3c-the-live-forecast-is-fetched-ahead-of-the-advance.md | severity: medium | fix-risk: low | footprint: in-story
- evidence: deferred by 3.3c implement: the recorded mutation skips both Stale checks together and goes red through the first only (Weather.cls:Prefetch,Ahead)
- 2026-12-06T18:57:24Z status=open owner=3-3c-the-live-forecast-is-fetched-ahead-of-the-advance by=harvest note=3.3c QA/code review: pin each guard with a test now (a throwing double or a game marked resetting after the fetch); the declared count may grow past 504
- 2026-12-06T20:12:00Z status=resolved-by:3-3c-the-live-forecast-is-fetched-ahead-of-the-advance by=adjudication note=QA WeatherGuard (5 guard tests) + CR Checks/ThrewLate assertions; each red through its own guard; mutations recorded in the spec

### DW-134: Installer.ActivateSeason's last-day clamp (no forecast fetch armed when the game's next day is not a season day) is pinned only on the Advance side
- source: spec-3-3c-the-live-forecast-is-fetched-ahead-of-the-advance.md | severity: low | fix-risk: low | footprint: in-story
- evidence: deferred by 3.3c implement: no test activates a season while the game is on its last day; dropping the clamp arms one wasted live request per re-activation (Installer.cls:ActivateSeason)
- 2026-12-06T18:57:24Z status=open owner=3-3c-the-live-forecast-is-fetched-ahead-of-the-advance by=harvest note=3.3c QA/code review: pin it with a test now if mechanical (LOW, two-way)
- 2026-12-06T20:12:00Z status=resolved-by:3-3c-the-live-forecast-is-fetched-ahead-of-the-advance by=adjudication note=WeatherGuard:TestActivatingASeasonOnTheLastDayArmsNoFetch (day 2 arms one, day 3 none); clamp mutation red

### DW-135: U-57 condition: a new game reuses the newest kept forecast fetched less than 60 minutes ago, so the install makes at most about one forecast request an hour however many games start (demo resets between players)
- source: inbox U-57 (owner delegation via Contest Planner) | severity: medium | fix-risk: low | footprint: in-epic
- evidence: U-57 answer 2026-12-06T18:59:05Z#176: 3.3c arms one GET per live new game (Reset.NewGame -> Weather.Ahead); a busy single-seat demo would call the service per player
- 2026-12-06T20:16:53Z status=routed owner=3-3b-damp-weather-is-a-humidity-scene by=lead note=3.3b plan: add as a task with a test showing two new games inside the window make one request (no network; stub/doubles); reuse must copy or point at the kept series for the new run without breaking the earlier-run refusal
- 2026-12-07T01:12:45Z status=resolved-by:3-3b-damp-weather-is-a-humidity-scene by=adjudication note=Reset.Finish copies a kept forecast under 60 min old into the new run; WeatherAhead:TestTwoNewGamesInsideTheHourMakeOneRequest, TestAnOldForecastIsNotReused (made deterministic by CR), WeatherRule:TestAKeptForecastIsReusedOnlyWithinTheHour

### DW-136: A season that lists rules.humidity but no humidity scene makes every damp advance fail ('matches no scene'); the loader checks only the opposite direction
- source: spec-3-3b-damp-weather-is-a-humidity-scene.md | severity: medium | fix-risk: low | footprint: in-story
- evidence: deferred by 3.3b implement: Content.Loader faults a humidity scene with no rule but not a rule with no scene; Advance.Events refuses the candidate (Loader.cls CheckSeason; Advance.cls Events); unreachable on the fixture
- 2026-12-06T23:47:00Z status=open owner=3-3b-damp-weather-is-a-humidity-scene by=harvest note=3.3b code review: patch now with the lead-ruled loader text (U-59): 'A damp-air rule in $.rules.humidity needs at least one humidity scene.' plus a ContentLoader test and a mutation
- 2026-12-07T01:12:45Z status=resolved-by:3-3b-damp-weather-is-a-humidity-scene by=adjudication note=U-59 text word for word; ContentLoader:TestADampAirRuleNeedsAHumidityScene + mutation

### DW-137: When maxScenesPerDay drops the humidity candidate, the reading has no scene while the humidity KPI may still raise an issue on it at a later raise (unverified)
- source: spec-3-3b-damp-weather-is-a-humidity-scene.md | severity: medium | fix-risk: med | footprint: in-story
- evidence: deferred by 3.3b implement: humidity ranks last among candidates so the cap drops it first; whether a later phase 2 raises the dropped day's issue was not measured (Advance.cls Events, Raise)
- 2026-12-06T23:47:00Z status=open owner=3-3b-damp-weather-is-a-humidity-scene by=harvest note=3.3b QA/code review: measure it (a damp day with a cap of 1, then a second damp day; stub/recorded only); if real, patch in-story if fix-risk <= med, else route to 3-4-choices-come-back-on-later-days with figures
- 2026-12-07T01:12:45Z status=wontfix-theoretical by=adjudication note=the loader refuses any season whose day can produce more scene kinds than maxScenesPerDay (ContentLoader:TestAHumiditySceneCountsTowardTheDailyLimit), so an accepted season never drops the humidity event; reached only by writing the season record past the loader; a reset removes the stray issue (Unclean empty). Becomes real if a story relaxes that loader check or lets a detector propose two events of one kind a day (pinned by HumidityCap)

### DW-138: The humidity scene's two figure-source rule texts in real.figures (threshold, forecast) are public text that U-58 did not rule
- source: spec-3-3b-damp-weather-is-a-humidity-scene.md | severity: med | fix-risk: low | footprint: in-story
- evidence: Humidity.Figures writes the source rules 'the season's damp-air line: the peak humidity at which a day is damp' and 'which forecast the reading came from, by the reading's mode and fallback'; Story 3.2b ruled its figure-source texts as public text (its Design Notes 4); 3.3b's Design Notes 4 lists neither
- 2026-12-07T00:26:56Z status=escalated owner=burndown by=cr note=veto_window: public text beyond the ruled texts; kept as built (plain US English, digit-free, claims only what the code does)
- 2026-12-07T01:12:45Z status=resolved-by:3-3b-damp-weather-is-a-humidity-scene by=unattended note=veto U-60: texts kept as built (ruled public text); category=veto reversal=reword in 3.4

### DW-139: Test class SupplierOnTimeGame runs 151 s, over the 140 s per-class budget (gate calls near the 180 s harness limit)
- source: spec-3-4-choices-come-back-on-later-days.md | severity: low | fix-risk: low | footprint: in-epic
- evidence: 3.4 code review gate run on fresh ocr-3-4-f1: SupplierOnTimeGame 151 s (passed); 3.3b gate 125-135 s
- 2026-12-07T05:22:40Z status=routed owner=burndown by=lead note=Epic 3 burn-down: split the class by method or batch it per method in the gate commands
- 2026-12-07T16:21:00Z status=routed owner=4-1-the-page-plays-the-season by=burndown note=Epic 3 burn-down overflow: 4 small entries under ledger_cap 8, none with 2+ occurrences, so no burn-down story; for Epic 4's retro review to place in Story 4.0 (X.0), else 4.1
- 2026-12-07T22:12:05Z owner=4-0b-product-guards-the-handoff-facts-and-repo-relative-paths by=x0 note=Story 4.0b (Epic 4 X.0 split); was placeholder owner 4-1
- 2026-12-08T16:54:20Z status=resolved-by:4-0b-product-guards-the-handoff-facts-and-repo-relative-paths owner=4-0b-product-guards-the-handoff-facts-and-repo-relative-paths by=lead note=cr_evidence(c0bdad8+uncommitted_qa_cr)

### DW-140: No test asserts every issue KPI names an existing cube with a listing; a bad issue KPI silently stops SC_MasterTask for every later KPI (public tracker #39)
- source: planner-brief: sco-bug-reports #39 | severity: low | fix-risk: low | footprint: in-epic
- evidence: triage 2026-12-07: our three issue KPIs sit on OcuRushEventCube/OcuRushHumidityCube, both declare a Records listing (BI/Late/EventCube.cls:33, HumidityCube.cls:40); no assertion ties Install/KpiDefinitions issue KPIs to a cube with a listing
- 2026-12-07T15:27:10Z status=routed owner=burndown by=lead note=add one assertion (KpiDefinitions issue KPIs -> cube exists + listing opens) where the next KPI/cube story lands, or the Epic 3 burn-down
- 2026-12-07T16:21:00Z status=routed owner=4-1-the-page-plays-the-season by=burndown note=Epic 3 burn-down overflow: 4 small entries under ledger_cap 8, none with 2+ occurrences, so no burn-down story; for Epic 4's retro review to place in Story 4.0 (X.0), else 4.1
- 2026-12-07T22:12:05Z owner=4-0b-product-guards-the-handoff-facts-and-repo-relative-paths by=x0 note=Story 4.0b (Epic 4 X.0 split); was placeholder owner 4-1
- 2026-12-08T16:54:20Z status=resolved-by:4-0b-product-guards-the-handoff-facts-and-repo-relative-paths owner=4-0b-product-guards-the-handoff-facts-and-repo-relative-paths by=lead note=cr_evidence(c0bdad8+uncommitted_qa_cr)

### DW-141: No test refuses a custom object name that equals a built-in object; BillOfMaterial or ManufacturingOrder would take over the built-in endpoints (public tracker #47)
- source: planner-brief: sco-bug-reports #47 | severity: low | fix-risk: low | footprint: in-epic
- evidence: triage 2026-12-07: our names are RushEvent, RushLedger, HumidityReading (Install/CustomObjects.cls); no collision today, no guard
- 2026-12-07T15:27:10Z status=routed owner=burndown by=lead note=one-line test: no CustomObjects name equals a built-in scmodel object
- 2026-12-07T16:21:00Z status=routed owner=4-1-the-page-plays-the-season by=burndown note=Epic 3 burn-down overflow: 4 small entries under ledger_cap 8, none with 2+ occurrences, so no burn-down story; for Epic 4's retro review to place in Story 4.0 (X.0), else 4.1
- 2026-12-07T22:12:05Z owner=4-0b-product-guards-the-handoff-facts-and-repo-relative-paths by=x0 note=Story 4.0b (Epic 4 X.0 split); was placeholder owner 4-1
- 2026-12-08T16:54:20Z status=resolved-by:4-0b-product-guards-the-handoff-facts-and-repo-relative-paths owner=4-0b-product-guards-the-handoff-facts-and-repo-relative-paths by=lead note=cr_evidence(c0bdad8+uncommitted_qa_cr)

### DW-142: platform-facts lacks five public tracker facts: Inactive issue KPIs still run (#49; pause with issueKpi:false), a bad issue KPI stops the minute task (#39), SupplyShipmentCube freezes in-transit OnTime until sync (#46), kpiFilter cuts commas/parentheses (#48; never use), import iris only in-process, never bin/irispython on arm64 (#41)
- source: planner-brief: sco-bug-reports #39 #41 #46 #48 #49 | severity: low | fix-risk: low | footprint: in-epic
- evidence: triage 2026-12-07: no code touched by any; OcuRush reads delivered shipments only for on-time, never kpiFilter, Python in-process only (WeatherStub irispython script is stdlib only)
- 2026-12-07T15:27:10Z status=routed owner=burndown by=lead note=docs-only: add the five facts to docs/handoff/platform-facts.md
- 2026-12-07T16:21:00Z status=routed owner=4-1-the-page-plays-the-season by=burndown note=Epic 3 burn-down overflow: 4 small entries under ledger_cap 8, none with 2+ occurrences, so no burn-down story; for Epic 4's retro review to place in Story 4.0 (X.0), else 4.1
- 2026-12-07T22:12:05Z owner=4-0b-product-guards-the-handoff-facts-and-repo-relative-paths by=x0 note=Story 4.0b (Epic 4 X.0 split); was placeholder owner 4-1
- 2026-12-08T16:54:20Z status=resolved-by:4-0b-product-guards-the-handoff-facts-and-repo-relative-paths owner=4-0b-product-guards-the-handoff-facts-and-repo-relative-paths by=lead note=cr_evidence(c0bdad8+uncommitted_qa_cr)

### DW-143: docs/api.md's ruled result bullet calls the result's figures the board's ledger figures plus four, but the result has no today figure
- source: spec-3-4b-the-day-s-board-and-the-season-s-result.md (code review) | severity: low | fix-risk: low | footprint: in-story
- evidence: Board.Result lists days, first, last, start, score, sales, stock, fees, purchases, share, onTime, delivered (no today); the api.md board bullet counts today as a ledger figure. U-62 item 4 rules the text word for word.
- 2026-12-07T16:10:31Z status=decision-pending owner=burndown by=cr note=ruled public text: reword to the board's account, score and supplier figures, or add today to the result (owner)
- 2026-12-07T16:34:44Z status=routed owner=4-1-the-page-plays-the-season by=unattended note=decision sheet veto (U-65): reword the docs/api.md result bullet to the result's account, score and supplier figures; shape unchanged; Story 4.0 docs fix
- 2026-12-07T22:12:05Z owner=4-0b-product-guards-the-handoff-facts-and-repo-relative-paths by=x0 note=Story 4.0b (Epic 4 X.0 split); was placeholder owner 4-1
- 2026-12-08T16:54:20Z status=resolved-by:4-0b-product-guards-the-handoff-facts-and-repo-relative-paths owner=4-0b-product-guards-the-handoff-facts-and-repo-relative-paths by=lead note=cr_evidence(c0bdad8+uncommitted_qa_cr)

### DW-144: 29 committed BMAD artifacts (specs under implementation-artifacts) carry the owner's local username inside absolute /Users/<name>/ repo paths; the repository is private today, every committed file will be public at release
- source: lead secret scan 3.4b | severity: med | fix-risk: low | footprint: in-epic
- evidence: git grep -cI on HEAD: 29 files, all under _bmad-output (specs written with absolute working-directory paths); no credential, no email; found 2026-12-07 by a context-line scan
- 2026-12-07T16:14:24Z status=decision-pending owner=burndown by=lead note=owner/release call: rewrite the paths to repo-relative in a docs-only story before the repository goes public, or exclude _bmad-output from the public release; never rewrite pushed history unattended
- 2026-12-07T16:34:44Z status=decision-pending owner=burndown by=unattended note=inbox=U-66
- 2026-12-07T16:36:17Z status=routed owner=4-1-the-page-plays-the-season by=owner note=U-66 (relay): forward fix in Story 4.0 or the next docs commit: repo-relative paths in the committed BMAD artifacts plus a check that fails on any /Users/ path in committed files; no history rewrite (owner at release)
- 2026-12-07T22:12:05Z owner=4-0b-product-guards-the-handoff-facts-and-repo-relative-paths by=x0 note=Story 4.0b (Epic 4 X.0 split); was placeholder owner 4-1
- 2026-12-08T16:54:20Z status=resolved-by:4-0b-product-guards-the-handoff-facts-and-repo-relative-paths owner=4-0b-product-guards-the-handoff-facts-and-repo-relative-paths by=lead note=cr_evidence(c0bdad8+uncommitted_qa_cr)

### DW-145: A later effect chosen on the season's last day is never applied (due after the season) and the result leaves it out, so keeping a lot or skipping a cost on the last day is free
- source: epic-3 retro R3 (bmad-review) | severity: med | fix-risk: low | footprint: in-epic
- evidence: Choice.cls:548 Consequence.Schedule has no due-day limit; season-over rows are never applied; Board.cls:194 result omits them; ruled in-story by 3.4 (spec line 55), not revisited by 3.4b's score rule
- 2026-12-07T16:34:44Z status=routed owner=6-2-a-first-draft-of-rush-week-monday-to-wednesday by=unattended note=veto ruling: season content gives no later effect among the last day's options (a loader check where 6.2 writes Rush Week); the score rule (U-62) stays
- 2026-12-07T16:34:44Z note=inbox=U-67
- 2026-12-10T21:27:33Z owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=load note=retitle_repair(6.2+6.3 merged, U-78)
- 2026-12-11T11:18:39Z status=resolved-by:6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=lead note=Loader.CheckLaterInSeason refuses a later effect due after the last day (ContentLoader.TestALaterEffectMustFallDueInTheSeason, mutations shown); fixture bounded day-at-most 2; ci/gate.sh content fails a later row applied in no game; rush-week later rows applied 1/1/2

### DW-146: The warm-up's recorded-weather guard (Weather.Recorded(1) in Installer.StepWarm) has no test that can fail
- source: spec-3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus.md | severity: med | fix-risk: low | footprint: in-story
- evidence: deferred by 3.5 implement review: WarmUp compares Weather.Mode() before and after, which reads recorded either way in a GameCase test; a red needs a stored live mode, which would reach the real forecast service (forbidden in tests)
- 2026-12-07T20:10:08Z status=open owner=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus by=harvest note=unverified; location Installer.cls:StepWarm
- 2026-12-07T21:54:22Z status=resolved-by:3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus by=adjudication note=WarmUp:TestTheWarmUpPlaysRecordedWhateverModeIsStored (closed address 127.0.0.1:1; mutation Recorded(1) removed -> red, QA + CR re-run)

### DW-147: Engine.Log.RemoveAfter resets the log's id counter and no assertion pins it (next row id = mark + 1)
- source: spec-3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus.md | severity: low | fix-risk: low | footprint: in-story
- evidence: deferred by 3.5 implement review: WarmUp compares Log.LastId() (MAX(ID)) before and after, which holds with or without the counter reset
- 2026-12-07T20:10:08Z status=open owner=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus by=harvest note=location Engine/Log.cls:RemoveAfter
- 2026-12-07T21:54:22Z status=resolved-by:3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus by=adjudication note=EngineLog:TestRemoveAfterGivesTheIdsBack (mutation counter reset removed -> red, QA + CR)

### DW-148: ci/stack.sh's removal of a stack whose docker update --cpus fails has no test
- source: spec-3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus.md | severity: low | fix-risk: low | footprint: in-story
- evidence: deferred by 3.5 implement review: the failed-update path is || return 1 with STARTED set, the same clean-up as other failed ups; a test needs a second full stack (suite already 90-150 s)
- 2026-12-07T20:10:08Z status=open owner=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus by=harvest note=location ci/stack.sh:cmd_up
- 2026-12-07T21:54:22Z status=resolved-by:3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus by=adjudication note=tests/ci/stack-cap.test.sh (docker stand-in; STARTED cleared -> 4 checks red, QA + CR)

### DW-149: At 0.75 CPU one local content gate of eight failed on one click (clickToApplied 2.485 s on 1 of 18 samples; advance 2.614 s, reset 0.747 s same run); cause not isolated
- source: spec-3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus.md | severity: med | fix-risk: med | footprint: in-epic
- evidence: deferred by 3.5 implement review: after the review patches fail 2.614/2.485/0.747 then passes 2.570/0.399/0.664, 2.577/0.386/0.807, 2.576/0.486/0.816; implement pass 3 of 3 passed; plan saw one 0.75-CPU game in three about 1 s slower (product minute task, inference)
- 2026-12-07T20:10:08Z status=open owner=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus by=harvest note=unverified; judged against the amd64 runs (U-64 budget 2)
- 2026-12-07T21:51:11Z occurrence=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus note=cr OCR_STACK_CPUS=0.75 fresh gates both pass: cr1 2.718/0.440/0.818, cr2 2.514/0.400/0.752 s (adv/click/reset)
- 2026-12-07T22:07:32Z occurrence=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus note=not reproduced: cr gates 0.75 CPU click max 0.440/0.400 s; amd64 0.442/0.478 s
- 2026-12-07T22:07:32Z status=wontfix-accepted owner=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus by=adjudication note=reopen_if=any content gate's clickToApplied max passes 1 s (amd64, demo host or a 0.75-CPU local gate); single local spike, cause inferred as the product's minute task under 0.75 CPU
- 2026-12-11T05:56:22Z occurrence=6-1-the-generator-designs-the-week by=cr note=cr3: 6.1 R2 uncapped local gate click 2.316 s, no job queue, cause unknown (also DW-85); outside reopen_if list

### DW-150: ci/stack.sh refuses an OCR_STACK_CPUS outside Docker's range (0.01 to the host's CPUs) only after the image build and the healthy up, then removes the stack
- source: spec-3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus.md (code review) | severity: low | fix-risk: low | footprint: in-story
- evidence: cr 3.5 edge layer: the regex accepts 0.001 or 64; docker update refuses after build_bounded and the up; the stack is removed with one line naming the cap
- 2026-12-07T21:45:47Z status=wontfix-accepted owner=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus by=cr note=reopen_if=a developer reports an image build lost to an out-of-range OCR_STACK_CPUS

### DW-151: Since the reset's truck PATCH count left (renamed test), no test pins that the reset restores only the rows the game changed (the Differs gate)
- source: spec-3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus.md (code review) | severity: low | fix-risk: low | footprint: in-story
- evidence: cr 3.5 edge layer: dropping Differs makes every snapshot row a SQL restore; the state stays right and no test goes red
- 2026-12-07T21:45:47Z status=wontfix-accepted owner=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus by=cr note=reopen_if=gate reset.max rises with no new registry table, or SQL restores after day 1 exceed 89 trucks + lowered lots

### DW-152: ci/install-test.sh checks that nothing of the warm-up is left only after the first install, not after the second Run or the resumed one
- source: spec-3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus.md (code review) | severity: low | fix-risk: low | footprint: in-story
- evidence: cr 3.5 blind layer: the second and third runs check only the Warm line; the left= session's expectations are those of run 1
- 2026-12-07T21:45:47Z status=wontfix-accepted owner=3-5-epic-3-fix-forward-the-content-gate-passes-on-two-cpus by=cr note=reopen_if=a second Installer.Run leaves an engine log row or a store row (the left= session run after it)

### DW-153: The stale-run/resetting guard is written five times (Choice.cls:640, Weather.cls:209, ChoiceOperation.cls:53,60, Advance.cls:590); the 'was stopped' text twice
- source: epic-3-retro-2026-12-07.md (A4, item 32) | severity: low | fix-risk: med | footprint: in-epic
- evidence: retro aggregate view A4
- 2026-12-07T22:11:35Z status=wontfix-accepted owner=burndown by=x0 note=reopen_if=a sixth copy of the guard is added or two copies disagree on a run or resetting check

### DW-154: Engine/Weather.cls (661 lines, 28 methods) holds five jobs (HTTP client, cache policy, reading writer, prefetch worker, install probe); Choice.cls mixes four
- source: epic-3-retro-2026-12-07.md (A9, item 32) | severity: low | fix-risk: med | footprint: in-epic
- evidence: retro aggregate view A9
- 2026-12-07T22:11:36Z status=wontfix-accepted owner=burndown by=x0 note=reopen_if=a story must change Weather.cls's HTTP client or prefetch worker (split it in that story)

### DW-155: SupplierSceneCase is the base of 12 scene-game test classes; tests call helpers on other concrete tests (ChoiceApplied.Text x41, SupplierOnTimeGame.Settle x12)
- source: epic-3-retro-2026-12-07.md (A12, item 32) | severity: low | fix-risk: med | footprint: in-epic
- evidence: retro aggregate view A12
- 2026-12-07T22:11:36Z status=wontfix-accepted owner=burndown by=x0 note=reopen_if=a new scene test class has to call a helper on another concrete test class

### DW-156: Product reads made by a later effect are logged with the original scene's eventUid on the due day (Later.cls:118,123), so the state's dayCalls miss them (AD-8)
- source: epic-3-retro-2026-12-07.md (R10, item 32) | severity: low | fix-risk: low | footprint: in-epic
- evidence: retro diff review R10
- 2026-12-07T22:11:36Z status=routed owner=7-2-the-what-is-real-here-panel by=x0 note=the panel shows dayCalls; it must count the later effect's reads on their day
- 2026-12-12T22:44:22Z status=resolved-by:7-2-the-what-is-real-here-panel owner=7-2-the-what-is-real-here-panel by=lead note=the state's dayCalls take a later effect's reads on their day (D4); State test checks the new rule after review

### DW-157: A forecast fetch claimed but never finished stops refetching for the run (Weather.cls:252); live play falls back to recorded weather quietly
- source: epic-3-retro-2026-12-07.md (R11, item 32) | severity: low | fix-risk: med | footprint: in-epic
- evidence: retro diff review R11
- 2026-12-07T22:11:36Z status=routed owner=8-2-the-demo-profile-runs-unattended by=x0 note=the demo runs live weather unattended; a stuck claim must expire or be visible
- 2026-12-13T15:41:11Z status=resolved-by:8-2-the-demo-profile-runs-unattended owner=8-2-the-demo-profile-runs-unattended by=lead note=WeatherCall.ArmedAt; a claim with no outcome within 60 s is armed again (unit pin TestAClaimWithNoOutcomeExpiresAndIsArmedAgain)

### DW-158: Store.WeatherCall.Unsent/Claim copy Store.Decision.Unsent/Claim line for line (Rule 2)
- source: epic-3-retro-2026-12-07.md (A5, item 32) | severity: low | fix-risk: low | footprint: in-epic
- evidence: retro aggregate view A5
- 2026-12-07T22:12:05Z status=routed owner=4-0-epic-3-deferred-cleanup by=x0 note=default-include: small, low fix-risk
- 2026-12-08T07:06:26Z status=resolved-by:4-0-epic-3-deferred-cleanup by=adjudication note=Store.Queue holds Unsent/Claim once (cda680e); ChoiceHosts asserts both queues use it

### DW-159: Engine texts hold literal figures: Advance.NOISSUETEXT/FAILEDTEXT hold a literal 10 that repeats SCENESECONDS; the no-digit rule is enforced three ways
- source: epic-3-retro-2026-12-07.md (A11, item 32) | severity: low | fix-risk: low | footprint: in-epic
- evidence: retro aggregate view A11; Advance.cls:46,49,52; BoardRule.cls:174
- 2026-12-07T22:12:05Z status=routed owner=4-0-epic-3-deferred-cleanup by=x0 note=default-include: small, low fix-risk
- 2026-12-08T07:06:26Z status=resolved-by:4-0-epic-3-deferred-cleanup by=adjudication note=Advance.Words fills {seconds} from SCENESECONDS; AdvanceRule:TestTheFailedScenesWordsAreTheRuledOnes pins the words; one digit check via Loader.HoldsDigit

### DW-160: Board.Close does not re-check the run between its read (Board.cls:82) and Keep (line 90)
- source: epic-3-retro-2026-12-07.md (R8, item 32) | severity: low | fix-risk: low | footprint: in-epic
- evidence: retro diff review R8 (the EnsureSnapshot part is DW-104 at 5.1)
- 2026-12-07T22:12:05Z status=routed owner=4-0-epic-3-deferred-cleanup by=x0 note=default-include: next to action item 23's Board.Close work
- 2026-12-08T07:06:26Z status=resolved-by:4-0-epic-3-deferred-cleanup by=adjudication note=Board.Close re-checks the run before Keep; BoardClose:TestACloseKeepsNothingWhenTheRunChangedBeforeItsKeep

### DW-161: The committed content/fixture-3day/playthrough.json predates the engine patches in ccfff11; the gate hashes only the content folder
- source: epic-3-retro-2026-12-07.md (R9, item 32) | severity: low | fix-risk: low | footprint: in-epic
- evidence: retro diff review R9
- 2026-12-07T22:12:05Z status=routed owner=4-0-epic-3-deferred-cleanup by=x0 note=default-include: trivial
- 2026-12-08T07:06:26Z status=resolved-by:4-0-epic-3-deferred-cleanup by=adjudication note=engineHash in playthrough.json; ci/gate.sh and ci/content-gate.sh fail on stale or missing (content-gate.test.sh 49/49); report regenerated on final tree, hash bde66707 equals source

### DW-162: Board.Close's resetting refusal and the BoardFailure.Add error branch have no test
- source: _bmad-output/implementation-artifacts/spec-4-0-epic-3-deferred-cleanup.md | severity: low | fix-risk: low | footprint: src/OcuRush/Engine/Board.cls (Close, Stale)
- evidence: BoardRunDouble reaches only stale-run; dropping the InProgress check in Board.Stale or swallowing an Add error passes the suite
- 2026-12-08T05:30:55Z status=open owner=4-0-epic-3-deferred-cleanup by=harvest note=in-story; QA asked to pin
- 2026-12-08T07:06:26Z status=resolved-by:4-0-epic-3-deferred-cleanup by=adjudication note=BoardClose:TestACloseKeepsNothingWhenAResetBeganBeforeItsKeep and TestACloseReturnsTheErrorOfCountingAFailure (QA, mutations shown)

### DW-163: A new game about 1 s after a cold stack's first advance left 2 issue analyses at 0.75 CPU (content gate fingerprint fault before play)
- source: spec-4-0-epic-3-deferred-cleanup.md (code review, capped content gate) | severity: med | fix-risk: med | footprint: in-epic
- evidence: cr gate on fresh ocr-4-0-cr1 (0.75 CPU, host load 6.3): PlayThrough's first new game after the gate's step-2 advance read analyses 2, not 0; fresh cr2 passed; 3 warm repeats on cr2 left 0 (a queued analysis ran after Reset deleted its issue: inference; cf. DW-73)
- 2026-12-08T05:55:00Z status=routed owner=4-2-one-seat-a-queue-and-a-reset-between-players by=cr note=4.2 owns the reset between players: probe a new game within 1 s of a cold first advance; the reset must leave 0 analyses
- 2026-12-09T01:48:55Z status=resolved-by:4-2-one-seat-a-queue-and-a-reset-between-players by=adjudication note=AC7 outcome pinned by SeatLate (0 analyses 15 s after a new game following an advance; settle-wait mutation red); second sweep kept as a guard, untestable without a src seam; original 0.75-CPU fault never reproduced. reopen_if=a content-gate or fresh-stack fingerprint fault before play recurs

### DW-164: CustomCubes.IssueKpiProblems' listing branches (no listing; listing does not open) have no negative fixture: a mutation removing either check keeps TestEveryIssueKpiNamesACubeWithAListing green
- source: spec-4-0b-product-guards-the-handoff-facts-and-repo-relative-paths.md (build-auto review) | severity: med | fix-risk: med | footprint: in-epic
- evidence: All 8 product cubes have a listing; a negative fixture needs a scratch cube compiled in the test and removed in cleanup (shared instance state); src/OcuRush/Test/CustomCubes.cls IssueKpiProblems
- 2026-12-08T15:19:52Z status=routed owner=burndown by=build note=Epic 4 burn-down: add a scratch-cube negative fixture or record why not
- 2026-12-08T16:54:20Z status=resolved-by:4-0b-product-guards-the-handoff-facts-and-repo-relative-paths owner=4-0b-product-guards-the-handoff-facts-and-repo-relative-paths by=lead note=cr_evidence(c0bdad8+uncommitted_qa_cr)

### DW-165: SeasonActivation failed once (6 tests, 0 season rows where the generator wrote 1) in its fresh-stack gate batch 3 on a new stack's first run; reruns passed 46/46
- source: spec-4-0b-product-guards-the-handoff-facts-and-repo-relative-paths.md (build-auto verification) | severity: med | fix-risk: med | footprint: in-epic
- evidence: Fresh ocr-4-0b-f1 batch 3 (Production ResetRegistry SeasonActivation ServiceUser); stack removed before isolation; alone and after each earlier batch it passed; no file it reads changed in 4.0b; cause unverified (inference: timing-sensitive first-run step, cf. DW-163)
- 2026-12-08T15:19:52Z status=routed owner=burndown by=build note=occurrence=1; watch every fresh-stack gate; on a second occurrence keep the stack and isolate
- 2026-12-08T18:56:43Z status=routed owner=burndown by=harvest note=occurrence=2 (4.1 implement: first fresh-stack batch 3 run failed SeasonActivation once; two later fresh stacks passed; same signature)
- 2026-12-09T15:26:37Z status=routed owner=4-6-epic-4-burn-down by=burndown note=chartered_into_Story_4.6(Epic_4_burn-down)
- 2026-12-09T17:36:09Z status=resolved-by:4-6-epic-4-burn-down by=adjudication note=SeasonActivation_no-wait_class_lock+per-test_precondition(counts-only_refusals);AC1/AC2_pins;batch3_48/48_fresh;cause_inference(overlap)_named_on_next_occurrence

### DW-166: The static page /ocurush is served with no Content-Security-Policy header
- source: spec-4-1-the-page-plays-the-season.md (plan R-3, lead ruling U-83) | severity: low | fix-risk: low | footprint: out-of-footprint
- evidence: 4.1 adds no CSP (adding it changes Api/Page.cls, non-test source, forcing a content-gate rerun); the page has no inline script or style and loads only same-origin files, so default-src 'self' fits without page changes (inference)
- 2026-12-08T17:13:53Z status=routed owner=8-2-the-demo-profile-runs-unattended by=lead note=8.2 demo hardening: add a default-src 'self' CSP on /ocurush and a test that the page still plays
- 2026-12-08T19:44:03Z occurrence=4-1-the-page-plays-the-season note=cr: index.html's data: favicon (Task 2) is not 'self'; the policy needs img-src 'self' data: or a same-origin icon (inference)
- 2026-12-09T03:14:50Z status=routed owner=8-2-the-demo-profile-runs-unattended by=owner note=mandatory before the public demo (U-83): 8.2 lands the default-src 'self' CSP; not optional
- 2026-12-13T15:41:11Z status=resolved-by:8-2-the-demo-profile-runs-unattended owner=8-2-the-demo-profile-runs-unattended by=lead note=CSP default-src 'self'; img-src 'self' data: on every /ocurush answer (the epics bullet's data: option covers the favicon); browser suite sees a violation (QA mutation)

### DW-167: docs/api.md says the page reads every 30 s while visible, but the Part A page sends no heartbeat: a seated reader loses the seat after 3 min while someone waits
- source: spec-4-2-one-seat-a-queue-and-a-reset-between-players.md (deferred, build review) | severity: med | fix-risk: low | footprint: in-epic
- evidence: web/js/main.js has no heartbeat; R-2 text ruled as written; Part B (T22-27) split to 4.2b; three review layers raised it
- 2026-12-08T23:41:04Z status=routed owner=4-2b-the-page-s-seat-queue-and-heartbeat by=harvest note=4.2b Part B heartbeat closes it; its tests must show a reading seated player keeps the seat past 180 s
- 2026-12-09T07:04:45Z status=resolved-by:4-2b-the-page-s-seat-queue-and-heartbeat by=adjudication note=heartbeat_in_delayFor_visible_only;phases_quiet_rows_29.9s/30s;heartbeat.spec_live_limit40s_keeps_seat_75s(red_without_heartbeat);api-docs_ties_30/5_to_HEARTBEAT/SLOW

### DW-168: web/js/api.js leave(keepalive) has no caller or test in Part A; the stale-token path (a tab whose seat ended never rejoins) is Part B's
- source: spec-4-2-one-seat-a-queue-and-a-reset-between-players.md (deferred, build review) | severity: low | fix-risk: low | footprint: in-epic
- evidence: grep finds leave only in api.js and the fixture route list
- 2026-12-08T23:41:05Z status=routed owner=4-2b-the-page-s-seat-queue-and-heartbeat by=harvest note=4.2b: test the DELETE, keepalive flag, cleared sessionStorage key, and that leave() keeps the token when the request fails
- 2026-12-09T07:04:45Z status=resolved-by:4-2b-the-page-s-seat-queue-and-heartbeat by=adjudication note=leave_forgets_token_only_on_ok(failed_leave_tests);pagehide_keepalive_DELETE_at_seasonEnd(phases+season.spec_live);stale_token_joins_once(test)

### DW-169: Content-gate reset time after a played game now includes the DW-163 settle wait: reset max 1.159 s vs target 1 s (limit 2 s); four earlier runs on a loaded host failed a limit
- source: spec-4-2-one-seat-a-queue-and-a-reset-between-players.md (deferred, build review) | severity: med | fix-risk: med | footprint: in-footprint
- evidence: report before 4.2: 2.314/0.344/0.308 s; after: 2.958/0.672/1.159 s; failing runs at load avg 10-12; Reset.SettleAnalyses ceiling 3 s
- 2026-12-08T23:41:05Z status=routed owner=burndown by=harvest note=close or charter at Epic 4 burn-down on the hosted amd64 quiet-host reset max; if over 1 s, shorten the settle ceiling or measure per-analysis
- 2026-12-09T00:25:21Z occurrence=4-2-one-seat-a-queue-and-a-reset-between-players note=cr: unit Advance:TestAResetAfterAnAdvanceGivesTheStartingFingerprint asserts 2 s; SettleAnalyses may wait 3 s
- 2026-12-09T15:26:37Z status=routed owner=4-6-epic-4-burn-down by=burndown note=chartered_into_Story_4.6(Epic_4_burn-down)
- 2026-12-09T17:36:09Z status=resolved-by:4-6-epic-4-burn-down by=adjudication note=Advance/Reset_time_settled_reset_vs_limit_from_PlayThrough;SeatLate_upper_bound_limit+ANALYSISWAIT;residual_DW-178

### DW-170: docs/api.md's ruled seat text over-claims: a queued GET /state that finds a handover due waits for the turn; lots, health and a 400 choice are not activity
- source: spec-4-2-one-seat-a-queue-and-a-reset-between-players.md (code review) | severity: low | fix-risk: low | footprint: in-epic
- evidence: Turn.Gated runs HandOver (TurnLock's 5 s wait, then Reset.NewGame) before the queue view; docs/api.md The seat says the read does not wait its turn and that every request with a token is activity (R-2 ruled text)
- 2026-12-09T00:25:21Z status=decision-pending owner=4-2b-the-page-s-seat-queue-and-heartbeat by=cr note=public text (veto): lead rules a qualifier for both sentences at 4.2b validation; code unchanged (spec Task 3: the usual wait)
- 2026-12-09T03:27:32Z status=routed owner=4-2b-the-page-s-seat-queue-and-heartbeat by=spec_gate note=decided: D-1 corrected docs/api.md sentences (veto U-90); closed at 4.2b adjudication against the delivered text
- 2026-12-09T07:02:32Z occurrence=4-2b-the-page-s-seat-queue-and-heartbeat
- 2026-12-09T07:04:45Z status=resolved-by:4-2b-the-page-s-seat-queue-and-heartbeat by=adjudication note=D-1_text_delivered_byte_for_byte(U-90);residual_busy_sentence_qualified_in_docs/api.md(veto_U-93)

### DW-171: flake: PlayThroughBoardFault:TestASeasonWithNoResultIsAFault red once in the unit gate (batch 6 after BoardRoles), green on an unchanged rerun of the class and of the batch
- source: 4.2 fresh check (lead) | severity: med | fix-risk: med | footprint: out-of-footprint
- evidence: fresh ocr-4-2-f1 2026-12-09: AssertEquals no-result report-says-fail red 1 of 3 runs, same tree; host load1m ~4
- 2026-12-09T03:14:16Z status=routed owner=burndown by=lead note=flake: priority for the Epic 4 burn-down; find the race in the no-result fault path
- 2026-12-09T15:26:37Z status=routed owner=4-6-epic-4-burn-down by=burndown note=chartered_into_Story_4.6(Epic_4_burn-down)
- 2026-12-09T17:36:09Z status=resolved-by:4-6-epic-4-burn-down by=adjudication note=board_double_bounded_reads_no_sleep+UPDATE_guard;4_modes_pinned;PlayThroughBoardFault_5/5

### DW-172: art direction: a new scene's picture fades in over 250 ms (motion.css under data-motion, --motion-scene); none under reduced motion
- source: spec-4-3-the-holiday-frame-tokens-palette-snow-and-motion.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: docs/art-direction.md Motion 'a new scene's picture fades in over 250 ms'; 4.3 has no pictures yet (R-4 e)
- 2026-12-09T07:23:38Z status=routed owner=4-4-the-art-catalog-and-the-key-illustrations by=spec_gate note=veto U-96; 4.3 supplies --motion-scene and the data-motion switch
- 2026-12-09T12:22:40Z status=resolved-by:4-4-the-art-catalog-and-the-key-illustrations by=adjudication note=motion.css_scene-in_over_--motion-scene_under_data-motion=on;art.spec_fade/placeholder-no-fade/reduced-no-animation+motion.spec(a);AC6_mutation_red

### DW-173: No control on the page pauses the snow and the string-light twinkle (WCAG 2.2.2, level A); only the system's reduced-motion preference stops them
- source: spec-4-3-the-holiday-frame-tokens-palette-snow-and-motion.md (code review) | severity: med | fix-risk: med | footprint: in-epic
- evidence: web/js/motion.js starts the snow and web/theme/motion.css the twinkle at load; both loop without end beside the text panels, and the page offers no pause, stop or hide control. prefers-reduced-motion is the technique for 2.3.3, not 2.2.2
- 2026-12-09T09:13:21Z status=decision-pending owner=burndown by=cr note=public text (veto): a labeled pause control needs new WORDS; AD-11 names prefers-reduced-motion; the owner decides
- 2026-12-09T17:57:00Z status=routed owner=8-2-the-demo-profile-runs-unattended by=unattended note=decided(veto):a_pause_control_for_snow_and_twinkle_in_8.2;its_words_ruled_there
- 2026-12-13T08:24:41Z status=routed owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=lead note=re-owned with its epics.md bullet when 8.2 was split before its plan (veto)
- 2026-12-13T17:40:13Z status=routed owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=lead note=8.2b split after its plan (veto U-159): the pause control moves to 8.2c, planned after 8.3; 8.2b spec Part B is the starting point
- 2026-12-14T13:32:40Z status=resolved-by:8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=adjudication note=#motion_button+paused_in_apply();motion.spec_pause_test(mutation_AC1)

### DW-174: The art placeholder text is outside frame.spec's contrast check: no contrast state shows a placeholder p and TEXT_KINDS does not list it
- source: spec-4-4-the-art-catalog-and-the-key-illustrations.md (code review) | severity: med | fix-risk: low | footprint: in-epic
- evidence: art.js shows an undrawn id's alt in a p (frame.css: --color-text-soft-on-navy on --color-deep, about 11:1 today); frame.spec.js CONTRAST_STATES never show one, since every 4.4 catalog id is drawn; 4.5 ships the first undrawn ids
- 2026-12-09T12:10:47Z status=routed owner=4-5-illustrations-for-every-scene-kind-and-item by=cr note=4.5: add a contrast state with an undrawn id and list the placeholder kind in frame.spec TEXT_KINDS
- 2026-12-09T14:09:49Z status=resolved-by:4-5-illustrations-for-every-scene-kind-and-item by=adjudication note=frame.spec_contrast_state_undrawn_art_id(placeholder);p[]_in_TEXT_KINDS;QA_mutations_red(TEXT_KINDS,CONTRAST_STATES)

### DW-175: scene text prints a lot's raw UUID (for example 'in lot 6742eed0-...'), hard to read for a player
- source: lead smoke 4.4 (fixture-3day short-dated scene) | severity: med | fix-risk: med | footprint: out-of-footprint
- evidence: fresh ocr-4-4-fc stack, day 1 short-dated-shelf scene body shows two 36-character lot ids; screenshot in session only
- 2026-12-09T12:23:19Z status=routed owner=6-2-a-first-draft-of-rush-week-monday-to-wednesday by=lead note=the release text should name a lot by something a person can read (its expiry date, or a short label), or omit it; check the slot that fills it
- 2026-12-10T21:27:34Z owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=load note=retitle_repair(6.2+6.3 merged, U-78)
- 2026-12-11T11:18:39Z status=resolved-by:6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=lead note=no {lot}/{nextLot} in any Rush Week text; RushWeekContent.TestNoLotIsNamedByItsId with mutation (expiry-monday stakes) red

### DW-176: Epic 6 scene files must each name an art id from web/art/catalog.json (4.5's strict Playwright content check fails otherwise)
- source: spec-4-5-illustrations-for-every-scene-kind-and-item.md (code review) | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: tests/e2e/art.spec.js content check reads every scene file under content/; content/rush-week/ is empty today; ruled U-103
- 2026-12-09T14:09:49Z status=routed owner=6-2-a-first-draft-of-rush-week-monday-to-wednesday by=lead note=6.2 and 6.3 scene files: art set to a catalog id (or add the drawing first); run art.spec.js
- 2026-12-10T08:50:49Z occurrence=5-1b-the-content-guide-and-the-reset-s-settle-wait
- 2026-12-10T21:27:34Z owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=load note=retitle_repair(6.2+6.3 merged, U-78)
- 2026-12-11T11:18:39Z status=resolved-by:6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=lead note=all 12 scenes name late-truck-bay, short-dated-shelf or damp-dock-door, each in web/art/catalog.json; art.spec.js 38 pass on rework 1's tree

### DW-177: flake: Production:TestADriftedItemIsReconciled red once in batch 3 (after ten single-class runs on the same stack), green on two batch reruns and alone
- source: 4.6 QA (lead harvest) | severity: med | fix-risk: med | footprint: in-epic
- evidence: fresh ocr-4-6-q1-unit 2026-12-09: batch 3 47/48 once, then 48/48 twice, Production alone 10/10; no failure text read (output rule)
- 2026-12-09T17:06:29Z status=routed owner=4-6-epic-4-burn-down by=harvest note=inference: production still settling after SeasonActivation; CR judges: fix, guard, or re-own to an Epic 5 story with evidence
- 2026-12-09T17:33:55Z status=routed owner=5-1-reload-a-season-into-a-running-instance by=cr note=cause not found: QA red at Production.cls:159 (change list), drift and repair green; counts-only probe added; cr b3 48/48
- 2026-12-09T21:21:49Z status=routed owner=5-1b-the-content-guide-and-the-reset-s-settle-wait by=lead note=split_from_5.1(R-b)
- 2026-12-10T09:25:02Z status=resolved-by:5-1b-the-content-guide-and-the-reset-s-settle-wait owner=5-1b-the-content-guide-and-the-reset-s-settle-wait by=lead note=EnsureProductionItems reads the reliable state, errors on any reason, bounded RunningSettled wait; Production 12/12 fwd+rev fresh ocr-5-1b-fd

### DW-178: No unit test times a reset whose wait for the product ends partway (an analysis that settles during SettleAnalyses); since 4.6 Advance and Reset time a settled reset
- source: spec-4-6-epic-4-burn-down.md (code review) | severity: med | fix-risk: high | footprint: in-story
- evidence: Before 4.6 Advance timed a reset right after an advance (1.07-1.51 s), which pinned SettleAnalyses' early exit; R-2 moved it after the settle and SeatLate's one-second case has no time bound, so a regression that always waits the full ANALYSISWAIT passes every unit test (verification-gap layer).
- 2026-12-09T17:23:42Z status=escalated owner=burndown by=cr note=decide: accept, or charter a pin that releases the held analysis queue while POST /game waits
- 2026-12-09T17:57:00Z status=routed owner=5-1-reload-a-season-into-a-running-instance by=unattended note=decided(veto):log_an_expired_settle_wait,test_the_late-analysis_window,propose_AD-17_settle_ceiling_wording(retro_R6,S2)
- 2026-12-09T21:21:49Z status=routed owner=5-1b-the-content-guide-and-the-reset-s-settle-wait by=lead note=split_from_5.1(R-b)
- 2026-12-10T09:25:02Z status=resolved-by:5-1b-the-content-guide-and-the-reset-s-settle-wait owner=5-1b-the-content-guide-and-the-reset-s-settle-wait by=lead note=settle-wait-expired row once per expired wait, quiet reset none (smoke: 0 rows after a reload, run 6), partway loop and late window pinned; SeatLate 6/6 fwd+rev; AD-17 sentence parked U-121

### DW-179: World:TestAResetAfterThreeDaysGivesTheStartingFingerprint and SeatHandover.QUIETLIMIT bound a reset with the literal 2, not the limit read from PlayThrough
- source: spec-4-6-epic-4-burn-down.md (code review) | severity: low | fix-risk: low | footprint: out-of-footprint
- evidence: World.cls:366 asserts a reset <= 2 s and SeatHandover.cls:13 sets QUIETLIMIT = 2 as the gate's reset limit; both equal AD-17's owner-fixed limit today (blind, verification-gap and auditor layers).
- 2026-12-09T17:23:45Z status=wontfix-accepted owner=4-6-epic-4-burn-down by=cr note=reopen_if=PlayThrough RESETTARGET*LIMITFACTOR differs from 2

### DW-180: A visible tab holds the seat with no maximum time while others wait: the heartbeat stamps activity, admittedAt is stored but never read
- source: epic-4-retro-2026-12-09.md (R1) | severity: high | fix-risk: med | footprint: in-epic
- evidence: Engine/Seat.cls:103-116 (token request stamps lastActive); web/js/main.js heartbeat 30 s; AD-10 heartbeat keeps the seat
- 2026-12-09T17:57:00Z status=decision-pending owner=burndown by=retro note=owner: a maximum seat time is a product number; if chosen, Story 8.2 builds it
- 2026-12-09T17:57:00Z status=decision-pending owner=burndown by=unattended note=inbox=U-107
- 2026-12-09T17:59:07Z status=routed owner=8-2-the-demo-profile-runs-unattended by=owner note=U-107(b):idle_limit_while_someone_waits:5min_no_game_action->notice;seat_passes_60s_later;heartbeats_do_not_count;no_limit_alone;words_ruled_in_8.2
- 2026-12-13T15:41:11Z status=resolved-by:8-2-the-demo-profile-runs-unattended owner=8-2-the-demo-profile-runs-unattended by=lead note=idle rule: 5-minute notice while someone waits, then a 60 s pass; the clock restarts when the queue empties (review patch)

### DW-181: A failed handover's retry stamp is not written when the world lock cannot be taken right after the failed reset; that request answers 500 and the next one retries at once
- source: spec-5-0-epic-4-deferred-cleanup.md (code review) | severity: low | fix-risk: low | footprint: in-story
- evidence: Seat.Handover takes the world lock with ThrowOnError before it writes the retry stamp; a timeout returns an error and Turn.HandOver writes its row and throws. Reset.Execute turns runtime errors into a status, so a throwing NewGame is not reachable (build deferred row 1; blind, edge, auditor).
- 2026-12-09T20:33:23Z status=wontfix-theoretical owner=5-0-epic-4-deferred-cleanup by=cr note=real only if the world lock is held over 10 s right after a failed reset, when Gate already fails every gated request

### DW-182: Contract specs keep their own request-level 409-busy retry loops, so AC7's no-busy-loop clause holds only for the page helpers
- source: spec-5-0-epic-4-deferred-cleanup.md (code review) | severity: low | fix-risk: low | footprint: in-story
- evidence: tests/contract/contract.spec.js:109 and :139 and tests/contract/seat.spec.js:21 retry GET /state and POST /day/advance over the request API; they pre-date the story and fail loudly, and board-null.spec.js keeps the same retry by the spec's own exclusion (build deferred row 2; auditor).
- 2026-12-09T20:33:23Z status=wontfix-accepted owner=5-0-epic-4-deferred-cleanup by=cr note=reopen_if=a contract or page spec adds another request-level busy retry, or one of these three loops is changed

### DW-183: Seat.Age's doc comment says the page specs call it; only tests/contract/seat.spec.js does (the page specs reach Seat.Clear only)
- source: spec-5-0-epic-4-deferred-cleanup.md (code review) | severity: low | fix-risk: low | footprint: in-story
- evidence: src/OcuRush/Engine/Seat.cls Age doc; Age( is called only by OcuRush.Test classes and tests/contract/seat.spec.js. A doc-only fix in a non-test class changes engineHash, which this review was told not to do (auditor).
- 2026-12-09T20:33:23Z status=wontfix-accepted owner=5-0-epic-4-deferred-cleanup by=cr note=reopen_if=Seat.cls is edited again (Story 8.2 restart clearing): correct the Age doc in that change

### DW-184: Flake: Advance:TestACounterThatWasRestartedFailsAnOpenScene went red once (the scene had left raised at the first settle) and green on the rerun, on a fresh unit stack right after PlayThroughBoardFault
- source: spec-5-0-epic-4-deferred-cleanup.md (code review, unit runs) | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: ocr-5-0-cr-unit: Advance 34 of 35, then 35 of 35; the failed checks are Advance.cls:532 (stays raised), :536 and the settle row, after AdvancedDayOne saw raised|1. Inference, not measured: the first Settle found the scene past its 10 s window after a slow advance.
- 2026-12-09T20:47:04Z status=routed owner=burndown by=cr note=flake in a class this story did not touch; seen once in two runs, the run after PlayThroughBoardFault on the same stack
- 2026-12-10T21:16:03Z status=wontfix-accepted by=burndown note=one red in many runs (green on rerun; not seen in 5.1-5.2b fresh checks incl. PlayThroughBoardFault->Advance orders); Planner: no new scope before Epic 8; reopen_if=a second red of Advance:TestACounterThatWasRestartedFailsAnOpenScene on any stack or CI run (keep its output file)

### DW-185: The product data API answers at most 1000 rows a page; ListRecords with a larger page size returns a cut list and no error; OcuRush.Test.World asks for 2000 Delivered shipments three times
- source: spec-5-1 plan (measured on ocr-5-1-p1) | severity: med | fix-risk: low | footprint: in-epic
- evidence: src/OcuRush/Product/Dataset.cls ListRecords; src/OcuRush/Test/World.cls:411,435,478; pageSize 20000 returned exactly 1000 rows, status OK, for 8 kit tables
- 2026-12-09T21:21:49Z status=routed owner=5-1b-the-content-guide-and-the-reset-s-settle-wait by=lead note=page through, or guard ListRecords against a page size above 1000 (a product limit, not ours)
- 2026-12-10T09:25:02Z status=resolved-by:5-1b-the-content-guide-and-the-reset-s-settle-wait owner=5-1b-the-content-guide-and-the-reset-s-settle-wait by=lead note=ListRecords refuses above 1000, ListAllRecords pages; DatasetPaging 6/6, World 18/18 fwd+rev; Reset's own issue page stays on DW-106

### DW-186: SeasonReload can leave the fixture broken for the rest of the class: on a fresh stack after a CLI reload (and a refused one), its first test failed and left FX DemandPlan at 0 of 1 rows, so the next ten refused their precondition (not intact); not reproduced on a second fresh stack after the same steps
- source: Story 5.1 lead fresh check (ocr-5-1-fc-e2e) | severity: med | fix-risk: low | footprint: in-epic
- evidence: f-SeasonReload: unit 1 passed 11 failed; 10 x 'holds 0 rows of FX, the generator wrote 1'; busy and seat words twice; rerun on ocr-5-1-fd-e2e: 12/12 forward, reverse, after a plain reload and after a refused reload
- 2026-12-10T05:35:09Z status=routed owner=5-1b-the-content-guide-and-the-reset-s-settle-wait by=lead note=make a failed test's cleanup restore the fixture (OnAfterOneTest) whatever failed; find what was busy (inference: the reload's play-through or its analyses still settling)
- 2026-12-10T09:25:02Z status=resolved-by:5-1b-the-content-guide-and-the-reset-s-settle-wait owner=5-1b-the-content-guide-and-the-reset-s-settle-wait by=lead note=repair in both hooks, before-hook repair logged; SeasonReload 14/14 fwd+rev on fresh ocr-5-1b-fd after the reload smoke on a separate stack

### DW-187: docs/content-guide.md leaves out what a season writer needs beyond R1's sections: each slot's meaning, an example season.json and the JSON types, the weather sample's format, which scene an event becomes and what fails a play-through, how to start the gate's stack, the reload paths in full
- source: spec-5-1b-the-content-guide-and-the-reset-s-settle-wait.md (cr) | severity: med | fix-risk: high | footprint: in-story
- evidence: Blind Hunter, cr 5.1b: the slot tables give names only; no season.json example or JSON types; the Weather* sample classes are undocumented; Engine.Scenes' first-match order and PlayThrough's failure causes are absent; content-gate.sh's stack naming is absent. R1 ruled the sections, so more text is public text beyond the ruled texts.
- 2026-12-10T08:50:39Z status=escalated owner=burndown by=cr note=owner rules the guide's scope (public text beyond R1); the candidates are in the evidence
- 2026-12-10T21:16:19Z status=routed owner=9-1-a-second-season by=unattended note=decision sheet Epic 5 (veto, public text): the guide's fuller writer reference is built where a second season is written, after Epic 8 (Planner: no new scope before Epic 8); DW-187 bullet under Story 9.1
- 2026-12-11T04:17:47Z occurrence=6-1-the-generator-designs-the-week by=cr note=the guide exempts a season with no slip range from the three-kind rule and never says a three-scene day waits 2 s or more in the product's queue
- 2026-12-14T08:32:31Z occurrence=8-3-the-readme
- 2026-12-14T15:37:18Z owner=11-1-a-second-season by=owner note=U-171: the second season moved from Story 9.1 to Epic 11, Story 11.1; its epics.md bullet moved with it
- 2026-12-15T00:33:46Z owner=11-1d-the-season-writer-s-guide by=spec_gate note=moved with Story 11.1's split (lead ruling, decide); Declined DW-187 in spec-11-1
- 2026-12-15T02:41:00Z occurrence=11-1-a-second-season by=cr note=the slipsPerDayMin row (guide season.json table, Design.cls doc) does not say a slip range plus a damp-air rule needs a day-only humidity scene every day
- 2026-12-15T09:02:38Z occurrence=11-1c-a-second-season by=cr note=guide :92-93 asks a dry sample on a crossing day; Gingerbread Week's damp Monday crossing is legal (no truck due); qualify it
- 2026-12-15T11:41:06Z status=resolved-by:11-1d-the-season-writer-s-guide by=adjudication note=docs/content-guide.md adds slot labels, JSON types, example season, weather tables, event-to-scene, play-through faults, stack and reload paths; content-guide.test.sh 242 checks

### DW-188: The content gate's season hash covers the season folder only: an edit to a sample in content/weather/ or to content/art-ids.json leaves every playthrough.json current, so a season passes ci/gate.sh content on weather or art ids it was never played with
- source: spec-5-1b-the-content-guide-and-the-reset-s-settle-wait.md (cr) | severity: med | fix-risk: med | footprint: out-of-footprint
- evidence: Loader's class doc: the samples live in weather/, outside the season folder, and so outside Hash; AD-7 hashes the season folder and src/OcuRush without Test, and ci/gate.sh content compares only those (Blind Hunter, cr 5.1b).
- 2026-12-10T08:50:45Z status=escalated owner=burndown by=cr note=AD-7 scope is the owner's: hash the samples a season names and art-ids.json into its report, or rule a manual re-gate
- 2026-12-10T09:25:02Z status=routed owner=5-2-full-coverage-and-a-hard-gate by=lead note=gate scope belongs with 5.2's hard gate; 5.2's plan proposes the hash scope and the lead rules any AD-7 change at spec validation (veto window)
- 2026-12-10T09:43:48Z status=routed owner=5-2b-the-hard-gate by=lead note=moved with the gate AC by 5.2 ruling R6; 5.2's spec proposes inputsHash and an AD-7 wording, ruled at 5.2b validation
- 2026-12-10T20:50:21Z status=resolved-by:5-2b-the-hard-gate owner=5-2b-the-hard-gate by=cr note=inputsHash via Loader.Inputs/FilesHash+season-hash --inputs, gated; ContentLoader 21/21 fresh c2, content-gate.test 75/75

### DW-189: EnsureProductionItems saves a changed item and neither updates nor reports it when the production is Suspended or Troubled; only a Running production is updated
- source: spec-5-1b-the-content-guide-and-the-reset-s-settle-wait.md (cr) | severity: low | fix-risk: low | footprint: in-story
- evidence: Pre-existing: the old code also updated only a running production (the build's deferred row; Edge Case Hunter, cr 5.1b). A Running production is updated or the call errors; its doc now limits 'never skipped without a word' to a running production.
- 2026-12-10T08:50:45Z status=wontfix-accepted owner=5-1b-the-content-guide-and-the-reset-s-settle-wait by=cr note=reopen_if=an install or reload prints its Production: line while the production is not Running and a host keeps its old pool or setting

### DW-190: Flake: Scene:TestAStaleOrResettingRequestWritesNothing went red once (7 scene-process log rows, not 6) at host load 9.7 and green on the rerun alone, on a fresh unit stack in 5.1b's implement
- source: spec-5-1b-the-content-guide-and-the-reset-s-settle-wait.md (implement run; cr verdict) | severity: med | fix-risk: med | footprint: out-of-footprint
- evidence: Not caused by 5.1b: the test counts only rows of source SceneProcess:OnRequest, and the new settle-wait-expired row's source is Reset:SettleAnalyses; DeleteIssues makes the same calls in the same order; RunStale's EnsureProductionItems saves a changed item and updates before and after the story. A third scene request in one mode, source unknown.
- 2026-12-10T08:50:49Z status=routed owner=burndown by=cr note=the next red needs its row codes and subjects (kind:code) kept to name where the 7th request came from
- 2026-12-10T21:16:03Z status=wontfix-accepted by=burndown note=one red at host load 9.7, green alone; not seen since across 5.2/5.2b fresh checks and CI; reopen_if=a second red of Scene:TestAStaleOrResettingRequestWritesNothing (keep row codes and sources, kind:code, to name the 7th request)
- 2026-12-12T03:24:54Z occurrence=6-3-epic-6-burn-down by=qa note=QA 6.3 full suite on a fresh ocr-6-3-qa stack: red once in the Scene SceneFinal SceneResponse call after RushWeek RushWeekCut, engine log held 2 extra scene-process refusal rows; Scene alone 12/12 on rerun; row codes not kept
- 2026-12-12T03:24:54Z status=open owner=6-3-epic-6-burn-down by=lead note=reopen_if met (second red); lead adjudicates at 6.3 (re-own with residual: keep row codes and sources on the next red)
- 2026-12-12T03:46:09Z status=routed owner=7-1-the-warehouse-dashboard-task-4 by=lead note=second red (6.3 QA), not caused by 6.3 (CR, inference); residual: make Scene.TestAStaleOrResettingRequestWritesNothing report each extra scene-process row's code and source when it fails, so the next red names the extra request; a third red with that output is fixed in the owning story
- 2026-12-12T14:12:14Z status=wontfix-accepted owner=7-1-the-warehouse-dashboard-task-4 by=lead note=residual delivered: the assertion now lists every extra row's kind:code, source, run, day, subject and time (pinned by Scene.TestRowCodesDetailListsEveryRow); cause still unknown, no red in 7 Scene runs in 7.1 (QA 3, CR 1, lead 3); reopen_if=a third red of Scene:TestAStaleOrResettingRequestWritesNothing, whose message then names the request

### DW-191: Flake: SeasonReload went red once (4 of 14: OnBeforeOneTest fixture restore x3, OnAfterOneTest x1) right after PlayThrough on a fresh unit stack in 5.2's evidence verification; green on a rerun in the same order and alone on a fresh stack
- source: spec-5-2-full-coverage-and-a-hard-gate.md (lead verification of U-125 evidence) | severity: med | fix-risk: med | footprint: in-story
- evidence: ocr-5-2-v1 2026-12-10T15:07Z, load avg ~5.5; same symptom class as DW-186 (resolved-by 5.1b); 5.2 moved RestoreFixture from SeasonReload to GameCase
- 2026-12-10T15:13:55Z status=open owner=5-2-full-coverage-and-a-hard-gate by=harvest note=QA and CR to probe PlayThrough->SeasonReload order; keep the failing run's codes (not text) on the next red
- 2026-12-10T17:02:29Z status=escalated owner=burndown by=cr note=pre-existing: %Java Server port 53274 is in the ephemeral range; PT TIME_WAIT holds it, LOAD DATA spawn fails
- 2026-12-10T17:05:24Z status=open owner=5-2-full-coverage-and-a-hard-gate by=lead note=rework_iteration_1:reserve_53274_in_docker-compose(veto_U-128)
- 2026-12-10T17:39:52Z status=resolved-by:5-2-full-coverage-and-a-hard-gate by=adjudication note=a7e0b31_reserves_53274_in_docker-compose;re-review_fresh_ocr-5-2-d1:PlayThrough5/5_then_SeasonReload14/14;implement_r1-r3_x3_green;residual_DW-192(5.2b)+DW-193(burndown)

### DW-192: No repository check asserts the port 53274 reservation is present in docker-compose.yml: a dropped sysctls line or a changed port brings the DW-191 flake back silently
- source: spec-5-2-full-coverage-and-a-hard-gate.md (rework 1 implement; deferred) | severity: med | fix-risk: low | footprint: in-epic
- evidence: Only docker-compose.yml names 53274; the red does not reproduce on demand; a deterministic read of /proc/sys/net/ipv4/ip_local_reserved_ports (e.g. in ci/stack.sh up) or a gate check would pin it
- 2026-12-10T17:26:14Z status=routed owner=5-2b-the-hard-gate by=harvest note=5.2b owns ci/gate.sh: add a check that the compose reservation exists (and a stack reads it)
- 2026-12-10T17:38:50Z status=routed owner=5-2b-the-hard-gate by=cr note=pin: reserved port = image's %Java Server port (Config.Gateways), in config and a running container; a held-port test cannot
- 2026-12-10T20:50:21Z status=resolved-by:5-2b-the-hard-gate owner=5-2b-the-hard-gate by=cr note=ReservedPort 2/2 on fresh ocr-5-2b-c2; red with the sysctls line absent (QA mutation, fresh q2)

### DW-193: The docker-compose.yml sysctls net.ipv4.ip_local_reserved_ports=53274 is unverified on the CI runner and the demo host; a runtime that refuses it fails the container start
- source: spec-5-2-full-coverage-and-a-hard-gate.md (rework 1 implement; deferred) | severity: med | fix-risk: low | footprint: in-epic
- evidence: Verified on the build host only (container reads 53274). amd64-install.yml runs docker compose up --build --wait on ubuntu, so Epic 5's close proof settles the runner; the 8.2 deploy settles the demo host
- 2026-12-10T17:26:14Z status=open owner=burndown by=harvest note=resolve at Epic 5's burn-down with the amd64 proof run id; tell the Planner in the 8.2 deploy note
- 2026-12-10T17:59:07Z status=open owner=burndown by=lead note=runner_verified:amd64_run_48608620007_compose_up_with_sysctl_green;demo_host_remains(8.2_deploy)
- 2026-12-10T21:16:03Z owner=8-2-the-demo-profile-runs-unattended by=burndown note=runner part verified twice (amd64 runs 48608620007, 48648391010 green with the sysctl); demo host remains: the 8.2 deploy verifies it (docker compose up accepts the sysctl and ReservedPort passes or /proc/sys/net/ipv4/ip_local_reserved_ports lists 53274); named in the Planner's 8.2 deploy note; ledger-only (8.2 holds 8 DW bullets > routed_story_max 6)
- 2026-12-10T21:16:07Z status=routed owner=8-2-the-demo-profile-runs-unattended by=burndown note=status set with the re-own above
- 2026-12-13T15:41:12Z status=resolved-by:8-2-the-demo-profile-runs-unattended owner=8-2-the-demo-profile-runs-unattended by=lead note=ci/demo-test.sh asserts the reserved port inside the container; the host check is in docs/handoff/demo-deploy.md for the Planner's first deployment
- 2026-12-13T17:41:19Z occurrence=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold note=host check done by the Contest Planner on the demo host (x86_64) running 2560b8e: ip_local_reserved_ports lists 53274

### DW-194: PlayThrough.Run's 'inputs could not be hashed' fault has no unit test (its two sibling hash faults have none either)
- source: spec-5-2b-the-hard-gate.md (implement review; deferred) | severity: low | fix-risk: low | footprint: in-epic
- evidence: src/OcuRush/Engine/PlayThrough.cls (Run); the content gate's inputs comparison catches the same case after the report is written
- 2026-12-10T19:49:34Z status=open owner=burndown by=harvest note=candidate for Epic 5 burn-down with its two siblings
- 2026-12-10T21:16:03Z status=wontfix-accepted by=burndown note=LOW test gap, no burn-down story chartered (remainder 5 < cap 8, no repeat occurrences); the content gate's inputs comparison catches the case after the report is written; reopen_if=the inputs-hash fault text changes or FilesHash gains a new error path

### DW-195: The ReservedPort platform facts (Config.Gateways.Get in %SYS gives the %Java Server port; %File reads /proc/sys files that %Stream.FileCharacter reads as empty) are not in docs/handoff/platform-facts.md
- source: spec-5-2b-the-hard-gate.md (code review) | severity: low | fix-risk: low | footprint: out-of-footprint
- evidence: Measured on ocr-5-2b-p1 and recorded only in the spec's Code Map and OcuRush.Test.ReservedPort's class doc; CLAUDE.md sends builders to docs/handoff for what was tested about deployed classes
- 2026-12-10T20:50:17Z status=wontfix-accepted owner=5-2b-the-hard-gate by=cr note=reopen_if=a later story calls Config.Gateways or reads a /proc file from ObjectScript

### DW-196: Committed spec files under _bmad-output/implementation-artifacts carry absolute scratchpad paths (/private/tmp/claude-501/...) in their Verification sections, against the repo-relative-paths rule; ci/local-paths.sh only catches home-directory paths
- source: spec-5-2b-the-hard-gate.md (code review; Issues Encountered) | severity: low | fix-risk: low | footprint: out-of-epic
- evidence: git grep -l /private/tmp/claude lists 19 tracked files (no user name in them); 5.2b's own spec was fixed by the lead
- 2026-12-10T20:53:40Z status=open owner=burndown by=lead note=release cleanup candidate: replace with <scratch>/ and widen local-paths.sh to /private/tmp, before the repo goes public
- 2026-12-10T21:16:03Z status=wontfix-accepted by=burndown note=content fixed by the lead at Epic 5 burn-down: every /private/tmp/claude-501/s/<n>/scratchpad/ in tracked specs replaced with <scratch>/ (git grep finds only this ledger's own two mentions); ci/local-paths.sh not widened (no new scope); reopen_if=git grep -n /private/tmp/claude-501/s/ finds a tracked file before the repo goes public

### DW-197: Reload robustness on throwaway stacks (Epic 5 retro R5, R6, R7, R9, R10, R13): a timed-out reload keeps running in the container and the next run's staging rm can pull files from under it; a reload failing partway leaves the game on changed content; no test holds the turn for the whole reload; 'did not succeed' after a good reload whose play-through refused; no guard on the target container; a content folder without weather/ cannot be reloaded
- source: epic-5-retro-2026-12-10.md (code lenses R5-R10, R13) | severity: med | fix-risk: med | footprint: in-epic
- evidence: ci/bounded.sh kills only docker exec; Installer.cls ReloadSeason order (Keep before EnsureKpis; no StepNewGame on error); content-reload.sh staging, tar of weather/; SeasonReload.cls calls ReloadSeason only on refusal paths
- 2026-12-10T21:28:12Z status=wontfix-accepted owner=burndown by=x0 note=reload is a content-session tool on throwaway stacks, not in the release path; Planner: no new scope before Epic 8; reopen_if=a reload leaves a stack unusable, or the owner's content sessions hit any of these

### DW-198: content-reload.sh and content-gate.sh duplicate season/timeout/report handling and differ on a bad timeout; a reload pass never compares engineHash/inputsHash with the host; ci/gate.sh content trusts result: pass without checking faults/stopped (Epic 5 retro R8, R11, R14)
- source: epic-5-retro-2026-12-10.md (code lenses R8, R11, R14) | severity: low | fix-risk: low | footprint: in-epic
- evidence: ci/content-gate.sh:80-83 vs ci/content-reload.sh; content-reload.sh:99-111; ci/gate.sh:67-72
- 2026-12-10T21:28:12Z status=wontfix-accepted owner=burndown by=x0 note=reopen_if=a committed report with result pass carries faults or stopped other than covered, or a reload pass is taken for a gate pass in a content session

### DW-199: PlayThrough.DayFault's good-lot fault (DW-128) is pinned only by the passing Rush Week report and the pure GoodLotFaults table; no test shows DayFault returning it
- source: spec-6-1-the-generator-designs-the-week.md (implement review; deferred) | severity: low | fix-risk: low | footprint: in-epic
- evidence: src/OcuRush/Engine/PlayThrough.cls DayFault; no season in reach has a crossing part with no good lot
- 2026-12-11T00:36:30Z status=open owner=burndown by=harvest note=Epic 6 burn-down candidate
- 2026-12-11T22:58:22Z status=routed owner=6-3-epic-6-burn-down by=burndown note=chartered into Epic 6 burn-down (Story 6.3)
- 2026-12-12T03:46:14Z status=resolved-by:6-3-epic-6-burn-down by=lead note=PlayThroughFault.TestADayWhosePartHasNoGoodLotIsAFault (PlayThroughGameDouble mode no-good-lot) drives DayFault on the play-through's real path; DayFault guard mutation red (implement, QA); CR: pins what it claims

### DW-200: Installer.ReloadHeld's new dayZero comparison has no test: deleting the conjunct leaves every test green
- source: spec-6-1-the-generator-designs-the-week.md (implement review; deferred) | severity: low | fix-risk: low | footprint: in-epic
- evidence: src/OcuRush/Install/Installer.cls ReloadHeld; no test reloads a season whose dayZero alone changed
- 2026-12-11T00:36:30Z status=open owner=burndown by=harvest note=Epic 6 burn-down candidate
- 2026-12-11T22:58:22Z status=routed owner=6-3-epic-6-burn-down by=burndown note=chartered into Epic 6 burn-down (Story 6.3)
- 2026-12-12T03:46:14Z status=resolved-by:6-3-epic-6-burn-down by=lead note=SeasonReload.TestAChangedDayZeroActivatesTheSeasonAgain (EditedCopy dayZero arg); ReloadHeld dayZero conjunct deleted -> red (implement, QA)

### DW-201: Story 6.1's AC8 is not re-proved on its final tree: after rework 1 changed PlayThrough.DayFault and Loader.CheckSeason, the whole-suite unit batches were not rerun
- source: spec-6-1-the-generator-designs-the-week.md (cr rework re-review) | severity: med | fix-risk: low | footprint: in-story
- evidence: Rework 1 Results: 'the whole-suite batches were not rerun'; about 22 of about 150 classes ran on the final tree, every DayFault consumer among them (PlayThroughBoardFault 5/5 rerun by cr on fresh ocr-6-1cr2-u1); 716 declared, never run as one suite
- 2026-12-11T04:17:32Z status=routed owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=cr note=6.2 changes PlayThrough and the season again; its full unit gate on its own final tree supersedes 6.1's AC8 run
- 2026-12-11T11:18:39Z status=resolved-by:6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=lead note=whole unit suite 723/723 on fresh ocr-6-2-f1 (covers 6.1's final code) and again 723/723 on fresh ocr-6-2r-f1 on rework 1's tree

### DW-202: Story 6.2's planning inputs predate U-135: epic-6-context.md says every problem bites every day with lots crossing each day, and 6.1's 'What 6.2 inherits' omits the three-kind rule
- source: spec-6-1-the-generator-designs-the-week.md (cr rework re-review) | severity: med | fix-risk: low | footprint: in-epic
- evidence: epic-6-context.md line 17 last changed at 6b582e1, before the U-135 amendment of epics.md Story 6.1; PlayThrough.ThreeKindFault now fails a day of a design with a slip range that raises supplier, expiry and humidity scenes; Rush Week's crossings are all kit lots, Mon-Wed
- 2026-12-11T04:17:36Z status=routed owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=cr note=6.2 plans to the amended AC (no day with all three kinds, ThreeKindFault); the lead re-runs the epic-context pre-warm (Rule 5)
- 2026-12-11T11:18:39Z status=resolved-by:6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=lead note=6.2 planned on the recompiled epic-6 context (U-135 shape); recorded week keeps Mon-Wed supplier+expiry, Thu-Fri supplier+damp air; live-weather damp Mon-Wed covered by humidity-thursday days 1-4 (CR-1 HIGH fixed, CR-2 confirmed)

### DW-203: PlayThrough.TestADayWithAllThreeKindsFailsTheRun repeats most of TestADayOutsideTheSlipRangeFailsTheRun (Rule 2 copy, weak reason)
- source: spec-6-1-the-generator-designs-the-week.md (cr rework re-review) | severity: low | fix-risk: low | footprint: in-story
- evidence: src/OcuRush/Test/PlayThrough.cls:133-164 and :170-200 differ only in the design edits and the expected fault text; the spec names the sibling as the pattern
- 2026-12-11T04:17:40Z status=wontfix-accepted owner=6-1-the-generator-designs-the-week by=cr note=reopen_if=a third fixture-copy DayFault test is added to OcuRush.Test.PlayThrough (then extract one helper for all)

### DW-204: AD-15 sizes the OcuRush Scene and Choice pools from one day (2 x maxScenesPerDay) while a machine has about five days of choices in flight; Rush Week raises its maxScenesPerDay to 6 only to get 12 jobs
- source: spec-6-1-the-generator-designs-the-week.md (rework 2 deferred) | severity: med | fix-risk: low | footprint: in-epic
- evidence: measured rework 2: a choice holds its job 5.0-10.1 s, a day cycle about 2 s; 6 jobs -> 4 of 12 Rush Week gate runs failed clickToApplied, 12 jobs -> 26 of 27 passed; an AD-15 rule such as 'the scenes of up to six days' would state it honestly (amendment not made)
- 2026-12-11T05:32:36Z status=routed owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=harvest note=6.2 settles it with DW-85/U-50 (why the hold lasts 5-10 s); any AD-15 amendment goes to the Planner as a veto item with numbers; until then season caps must not be raised for pool size alone
- 2026-12-11T05:56:22Z occurrence=6-1-the-generator-designs-the-week by=cr note=cr3: cap>3 inert (1 event per kind, 3 kinds; loader count<=3), sole effect pools=12; U-50 (3.1c) rejected this lever
- 2026-12-11T05:56:22Z status=routed owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=cr note=cr3: veto item via lead; ProductionItems doc keeps AD-15's 1-day reason; guide row says 2x cap, min 3; 6.2 updates both
- 2026-12-11T05:59:19Z note=owner_veto_item_U-136(keep_cap_6_interim_or_amend_AD-15) by=lead
- 2026-12-11T06:12:11Z note=U-136_answered_keep_interim:6.2_brings_an_AD-15_pool-sizing_amendment_to_the_Planner_as_a_veto_item_with_measured_numbers_and_returns_Rush_Week's_cap_to_3_before_8.2_ships_the_demo_profile(a_reason_to_keep_6_goes_into_the_AD_and_to_the_Planner);a_one-line_note_at_the_cap_says_it_sizes_the_AD-15_pools_until_DW-204_lands by=owner
- 2026-12-11T06:24:05Z status=routed owner=6-2b-rush-week-meets-its-timing-targets by=lead note=split_from_6.2_at_plan(U-137)
- 2026-12-11T16:50:10Z status=resolved-by:6-2b-rush-week-meets-its-timing-targets owner=6-2b-rush-week-meets-its-timing-targets by=lead note=owner U-138 (1): keep 6; AD-15's pool reason rewritten in the spine at 6.2b's commit with the measured basis (completion waits ~5.0 s, a choice holds its Scene job 5-10 s, a machine plays a day in ~2 s, so 12 jobs; at 12, peak 6 scene and 8 choice jobs busy) and the cap stated as set for pool size with no player-visible effect; same reason in docs/season-dataset.md and ProductionItems (season-dataset.test.sh pins it)

### DW-205: One Rush Week gate run after 6.1's pool fix read clickToApplied 2.316 s (game 2, day 4) with no OcuRush Choice job queue; cause unknown
- source: spec-6-1-the-generator-designs-the-week.md (rework 2 deferred; U-136 condition 3) | severity: med | fix-risk: med | footprint: in-epic
- evidence: 1 of 27 runs, probe off; headers show the day's choices created 0.09 s after the scenes and both tasks done within 0.2 s; day 5's advance came 1.9 s late
- 2026-12-11T06:12:01Z status=routed owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=harvest note=U-136(3): investigate in 6.2 (probe on every gate run); on a hosted run it is a defect, never rerun to green
- 2026-12-11T06:24:05Z status=routed owner=6-2b-rush-week-meets-its-timing-targets by=lead note=split_from_6.2_at_plan(U-137)
- 2026-12-11T16:34:02Z occurrence=6-2b-rush-week-meets-its-timing-targets by=cr note=cr reload play, test profile: 1.193s g4 d4 supplier-thursday wait; probe sent .032 facts 0 read 1.14 (State read)
- 2026-12-11T16:50:10Z status=routed owner=6-2c-the-advance-and-the-reset-meet-their-timing-targets by=lead note=stays open under its probe (owner U-138 (3); a hosted occurrence is a defect). 6.2b's probe placed the CR occurrence (1.193 s, local test profile, uncapped) in the Turn.State read that shows the click applied (read 1.14 s: Advance.Settle, Board.Close, State.Read), not the choice path (sent 0.032 s); the advance/settle path is 6.2c's (Epic 5 R1, DW-124). Lead smoke 3/3 and fixture 1/1 green after it
- 2026-12-11T22:20:49Z occurrence=6-2c-the-advance-and-the-reset-meet-their-timing-targets by=cr note=mechanism measured in CR (DW-215): Board.Close's SyncCubes took 2.069 s with the minute task 0.012 s in; 2.316 s fits
- 2026-12-11T22:22:31Z status=routed owner=burndown by=lead note=re-owned with DW-215: CR measured the same 2 s RetryOnLock in the board's SyncCubes when the minute task starts beside a click (2.069 s); stays open under its probe per U-138 (3); the cube-sync fix closes both
- 2026-12-11T22:58:22Z status=routed owner=6-3-epic-6-burn-down by=burndown note=chartered into Epic 6 burn-down (Story 6.3)
- 2026-12-12T04:01:13Z status=resolved-by:6-3-epic-6-burn-down by=lead note=U-138 (3) click-path evidence: the 2 s RetryOnLock in Board.Close's SyncCubes (measured 2.069 s in 6.2c CR) is removed by the CheckEventRows rule; board sync after the fix 0.042-0.062 s at 11 minute-task offsets; clickToApplied.max 0.233-0.306 s over 14 local Rush Week runs with the click probe on every run; the probe stays on every gate run; reopen_if=any click over 1 s, or a hosted click whose probe puts the time in Board.Close (a hosted occurrence is a defect, U-138 (3)); hosted proof follows in this story's amd64 run
- 2026-12-12T04:01:18Z status=resolved-by:6-3-epic-6-burn-down by=lead note=correction to the line above: 13 local Rush Week runs after the fix (implement 7, QA 3, lead smoke 3), not 14
- 2026-12-12T04:08:22Z status=resolved-by:6-3-epic-6-burn-down by=lead note=hosted proof: run 48928460913 amd64 rush-week clickToApplied.max 0.496 s, reset.max 0.996 s
- 2026-12-14T01:50:26Z occurrence=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=lead note=lead smoke ocr-8-2b-smk1-smoke (local, 2 CPU, host load ~12 with two other stacks up), first rush-week gate run of a fresh stack: clickToApplied 2.59 s (g3 d3 supplier-wednesday wednesday-truck-reorder; probe sent .037 facts .071 read 2.429 = settle 0 + close 2.399 + state .029; at 00:26:02.437Z, second 2 of the minute); runs 2 and 3 passed (click max under .4 s); reopen_if fired (a click over 1 s with its time in Board.Close)
- 2026-12-14T01:50:26Z status=routed owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=lead note=reopened: smoke red, rework iteration 1 of 8.2b ([Smoke] item); inference: the 2 s RetryOnLock pause in Board.Compute's SyncCubes (SynchProductCubes or BuildOwnCubes, 5 attempts 2 s apart) after a real lock loss to the product's minute task
- 2026-12-14T03:27:10Z occurrence=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=cr note=cr r1: fix not shown on the trigger; sync waits 30 s for its lock, no at-once 20005 found; 2.4 s fits a lock wait
- 2026-12-14T03:27:10Z status=routed owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=cr note=rework 1 did not identify or fix the trigger; with DW-258 (8.2c measures and fixes a Board.Close click over 1 s)
- 2026-12-14T13:32:40Z status=wontfix-accepted owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=adjudication note=the_probe_now_classifies_a_slow_click;the_2.316s_click_was_not_reproduced;every_demo-host_slow_click_reads_sync_1/1,lock_rows_0(M2,M3) reopen_if=a_gate_or_host_click_over_1s_whose_probe_reads_attempts>1_or_lock_rows>0

### DW-206: The amd64 'Install with the README command' step took 205 s on run 48725567649 against AD-17's 180 s install figure; 5 of the last 12 amd64 runs were over (142-248 s since Epic 2)
- source: cycle-log-epic-6 ci_resolved 6.1 (U-136 condition 4) | severity: med | fix-risk: med | footprint: out-of-epic
- evidence: amd64 runs 47498968939..48725567649 install-step durations 142,187,164,172,227,205,174,170,248,159,219,205 s (step = image build + compose up --wait on a 2-CPU runner)
- 2026-12-11T06:12:01Z status=routed owner=8-2-the-demo-profile-runs-unattended by=harvest note=U-136(4): measure before 8.2 ships the demo profile, then fix or set a budget from the measured data with its basis, and bring it to the Planner; a bare limit raise is not a fix
- 2026-12-11T11:36:20Z occurrence=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=lead note=amd64 run 48773544856 on e29800b: install step 213 s (11:29:38Z-11:33:11Z) against AD-17's 180 s; run green
- 2026-12-11T16:57:41Z occurrence=6-2b-rush-week-meets-its-timing-targets by=lead note=run 48829607263: install step 182 s (16:51:09-16:54:11Z) against 180 s
- 2026-12-11T22:57:22Z occurrence=6-2c-the-advance-and-the-reset-meet-their-timing-targets by=lead note=run 48892684919: install step 192 s (22:50:51-22:54:03Z) against 180 s
- 2026-12-12T04:08:22Z occurrence=6-3-epic-6-burn-down by=lead note=run 48928460913: install step 213 s (04:02:22-04:05:55Z) against 180 s
- 2026-12-13T08:24:40Z status=routed owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=lead note=re-owned with its epics.md bullet when 8.2 was split before its plan (veto)
- 2026-12-13T17:19:10Z occurrence=8-2-the-demo-profile-runs-unattended note=run 49139064925 (2560b8e): install step 183 s against 180 s; warm-up 25.4 s
- 2026-12-14T00:20:08Z status=routed owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=adjudication note=pull_step_built(amd64-install.yml;workflow.test.sh);residual:record_the_demo_host's_and_next_hosted_install_numbers_vs_180s(Planner_run_of_ci/host-timings.sh)
- 2026-12-14T13:32:40Z status=resolved-by:8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=adjudication note=residual_recorded:demo_host_runs_M2,M3_in_platform-facts(ce61f01,2+4vCPU,verbatim_logs);the_over-limit_numbers_are_carried_by_DW-270(Planner,decision-pending)

### DW-207: The loader has no per-day check that a kind an event can raise on a day has a scene that day: with rules.humidity and live weather, a damp day outside the humidity scenes' day bounds stalls the advance ('matches no scene'); guide check 10 says no event can match no scene
- source: spec-6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result.md | severity: med | fix-risk: high | footprint: in-story
- evidence: Loader check 10 (CheckDays) covers only kinds with a scene on the day and DW-136's check only the whole season; probe on ocr-6-2cr-probe: fixture-3day day 3 damp -> Advance.Events 'matches no scene' (the fixture runs only on the recorded test profile, so its exposure is theoretical); docs/content-guide.md:450
- 2026-12-11T09:15:35Z status=escalated owner=burndown by=cr note=for the user at the decision sheet: a per-day guard refuses fixture-3day (day-3 sample, humidity bounded to day 2); AD-7 recorded reachability vs AD-14 live
- 2026-12-11T11:16:09Z occurrence=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result
- 2026-12-12T04:21:45Z status=wontfix-accepted owner=burndown by=unattended note=decision sheet (decide): no shipped exposure - Rush Week's humidity scenes cover every day (humidity-thursday day-at-most 4, humidity-friday day-at-least 5), and fixture-3day runs only on the recorded test profile; a per-day loader guard would refuse fixture-3day (fix-risk high) for a theoretical case; the guide's check-10 wording is corrected with the Epic 6 retro's doc items (epic-6-retro item 3); reopen_if=a season installed by the local or demo profile leaves a day with no scene for a kind its rules can raise live, or any 'matches no scene' on the demo host

### DW-208: Rush Week's ten-minute estimate reads 13.3 minutes for a live-weather game with damp air on Monday to Wednesday, over AC4's 13
- source: spec-6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result.md | severity: low | fix-risk: med | footprint: in-story
- evidence: TestOneGamePlaysInAboutTenMinutes counts the designed week (WeekKinds): 10.5 min after cr2; counting humidity-thursday on days 1-3 (live damp, rework 1 ruling) reads 13.3 min, about 0.9 a damp early day
- 2026-12-11T11:16:09Z status=wontfix-accepted owner=6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result by=cr note=reopen_if=the AC4 smoke or a hand-played live-weather Rush Week game takes over 13 minutes

### DW-209: An image build's install failed once in its warm-up game: the scene OCR-1-D1-expiry-1 was not raised within 10 s (StepWarm), so the build stopped
- source: code-review 6-2 rework 1 | severity: med | fix-risk: med | footprint: in-epic
- evidence: ci/stack.sh up 6-2cr2 cg, test profile, fixture-3day warm-up unchanged by the diff: StepWarm stopped 83 s into the install step; the immediate second up was green; 9 containers on the host, load about 2.5
- 2026-12-11T11:17:04Z status=routed owner=6-2b-rush-week-meets-its-timing-targets by=cr note=seen 1 of 2 builds; cause unknown; same 10 s issue-raise path as the product's 1 s poll (DW-124)
- 2026-12-11T12:18:17Z status=routed owner=6-2c-the-advance-and-the-reset-meet-their-timing-targets by=lead note=moved with its epics bullet at 6.2b's plan (split, decide)
- 2026-12-11T22:22:31Z status=resolved-by:6-2c-the-advance-and-the-reset-meet-their-timing-targets by=lead note=PlayThrough.Ready advances again (once per RERAISESECONDS, within 15 s) while a scene reads raising, for the warm-up game; pinned by Advance.TestThePlayThroughAdvancesAgainWhileASceneIsRaising (mutation red); install-test rc 0 in 74 s; a content gate still fails on any reraised (PlayThroughFault)

### DW-210: Choice.Warm's effect on a player's first click is unmeasured: it runs in the resetting process, not the REST or production jobs, and AC3 changed the warm and the poll together
- source: spec-6-2b-rush-week-meets-its-timing-targets.md | severity: low | fix-risk: med | footprint: in-story
- evidence: Warm exercises Look/Seen/StatusOf/Unsent/Copy/one list read in the caller's process; Apply runs in OcuRush Scene; AC3's 0.188->0.092 s also includes the 0.1->0.02 s poll cut
- 2026-12-11T16:34:06Z status=wontfix-accepted owner=6-2b-rush-week-meets-its-timing-targets by=cr note=reopen_if=a restarted stack's or hosted run's clickToApplied.first[0] is over 0.5 s or over twice its other first clicks

### DW-211: V1 (post-contest backlog): move the action-status report from the scene process to OcuRush Choice so a choice no longer holds its OcuRush Scene job 5-10 s, letting Rush Week's maxScenesPerDay return to 3; amends AD-1 (f), AD-2 and AD-3
- source: spec-6-2b-rush-week-meets-its-timing-targets.md | severity: med | fix-risk: high | footprint: out-of-footprint
- evidence: 6.2b plan M1/M5/M6: the holds are the product's ~5.0 s completion wait; V1 prototype cut the Scene hold but hit one unexplained 30 s hold; proposed AD text in the 6.2b spec Design Notes
- 2026-12-11T16:51:45Z status=wontfix-accepted owner=6-2b-rush-week-meets-its-timing-targets by=lead note=owner U-138 (2): not for the contest release; recorded as a post-contest backlog item, not a story in Epics 6-8; reopen_if=post-contest work on the choice path, or a hosted click over 1 s traced to a Scene job wait

### DW-212: On the hosted amd64 runner Rush Week's clicks miss the 0.5 s target (0.677 s at 12 jobs, 6.2b's tree; 0.603 s before): the probe spreads the time over every step, sent ~0.12 s, facts ~0.23-0.28 s, read ~0.23-0.26 s
- source: spec-6-2b-rush-week-meets-its-timing-targets.md | severity: med | fix-risk: med | footprint: in-epic
- evidence: run 48829607263 (1a7631f): clickToApplied max 0.677/0.673/0.635 s, limit 1 s kept and passed; local 2-CPU stacks read sent 0.04, facts 0.07, read 0.11-0.14 s on the same tree
- 2026-12-11T16:57:41Z status=routed owner=8-2-the-demo-profile-runs-unattended by=lead note=AD-17 target, not limit; measure on the demo host before 8.2 ships and say whether the host meets 0.5 s (inference: the runner is about 3x slower on every step, so no single wait to remove); U-138 (4): hosted click gate stays at 1 s
- 2026-12-11T22:57:22Z occurrence=6-2c-the-advance-and-the-reset-meet-their-timing-targets by=lead note=run 48892684919 hosted amd64 rush-week: clickToApplied.max 0.689 s (target 0.5, limit 1 kept); advanceToReady.max 3.179 s; reset.max 1.372 s (target 1, limit 2)
- 2026-12-12T04:08:22Z occurrence=6-3-epic-6-burn-down by=lead note=run 48928460913 hosted amd64 rush-week after 6.3's cube-sync fix: clickToApplied.max 0.496 s (under the 0.5 s target; 0.689 s on 6.2c's run), advanceToReady.max 2.582 s, reset.max 0.996 s
- 2026-12-12T14:12:14Z occurrence=7-1-the-warehouse-dashboard-task-4 by=lead note=local stack at host load 14-24: click max 0.288-0.874 s over 7 gates (limit 1 s, all passed); reset max 0.41-1.02 s, the outliers measured step by step in Reset.RestoreTables (0.44-0.61 s against about 0.15 s), the product's data API calls; hosted 7.1 build 0.409 / 0.818 s
- 2026-12-13T08:24:40Z status=routed owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=lead note=re-owned with its epics.md bullet when 8.2 was split before its plan (veto)
- 2026-12-13T08:30:34Z occurrence=8-1-the-ipm-package by=lead note=hosted amd64 run 49086815188 (ba2769b): clickToApplied 1.018 s past the 1 s limit (g2 d3 supplier-wednesday; sent .196 facts .353 read .434 close .316 state .116), next 0.705 s; the whole run ~25 pct slower (install 210 s, warm 31.1 s); a hosted click past the limit is a defect (U-136), 8.2b measures and fixes it
- 2026-12-14T00:20:08Z status=routed owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=adjudication note=explained_in_platform-facts_M1-M3(D4);residual:record_the_demo_host's_click_maxima_from_the_Planner's_run
- 2026-12-14T13:32:40Z status=resolved-by:8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=adjudication note=residual_recorded:demo_host_runs_M2,M3_in_platform-facts(ce61f01,2+4vCPU,verbatim_logs);the_over-limit_numbers_are_carried_by_DW-270(Planner,decision-pending)

### DW-213: A live-weather day that raises all three problems (a damp Monday to Wednesday) advanced in 4.118 s on the hosted amd64 runner, past AD-17's 4 s limit; no gate plays it, and the demo host's speed is unmeasured
- source: spec-6-2c-the-advance-and-the-reset-meet-their-timing-targets.md | severity: med | fix-risk: med | footprint: out-of-footprint
- evidence: 6.1 hosted run 48683197354: 4.118 s; 6.2c plan M1 (2 CPU local): 2.79 s, the product's queue starts one analysis per second
- 2026-12-11T17:32:28Z status=routed owner=8-2-the-demo-profile-runs-unattended by=lead note=measure a live three-kind day's advance on the demo host before the demo profile ships, against the 4 s limit; veto item with DW-124's proposal
- 2026-12-12T04:02:40Z status=routed owner=8-2-the-demo-profile-runs-unattended by=owner note=U-139 kept (inbox #437), condition (1): the 4 s limit is hard; a hosted amd64 run or the demo-host measurement over 4 s on a live three-kind day is a defect, goes to the Contest Planner with the numbers, and gets no rerun-to-green
- 2026-12-12T04:23:31Z status=routed owner=8-2-the-demo-profile-runs-unattended by=retro note=Epic 6 retro F6 (U-140 item 5): the busiest day a player can meet, a live three-kind day, is gated nowhere; AD-17 names the busiest fixture day
- 2026-12-13T00:18:56Z occurrence=8-2-the-demo-profile-runs-unattended by=x0 note=Epic 7 retro R13: AwaitReport can hold a scene job up to 15 s plus the product's wait (SceneProcess.cls:23-26,109-116), past the 5-10 s the pool formula assumes (ProductionItems.cls:7-10); re-measure the pool with the busiest live day on the demo host
- 2026-12-13T08:24:41Z status=routed owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=lead note=re-owned with its epics.md bullet when 8.2 was split before its plan (veto)
- 2026-12-14T00:20:08Z status=routed owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=adjudication note=TimeAdvance+stub_three-kind_trials_built(11/11_raised_all_three_here);residual:record_the_demo_host's_live_advances_vs_4s
- 2026-12-14T13:32:40Z status=resolved-by:8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=adjudication note=residual_recorded:demo_host_runs_M2,M3_in_platform-facts(ce61f01,2+4vCPU,verbatim_logs);the_over-limit_numbers_are_carried_by_DW-270(Planner,decision-pending)

### DW-214: StepWarm's " Phase 2: " suffix is pinned only through RaiseWords, not at the step
- source: spec-6-2c-the-advance-and-the-reset-meet-their-timing-targets.md | severity: low | fix-risk: low | footprint: in-story
- evidence: deleting the StepWarm line that appends Phase 2 and the words leaves every test green; a pin needs a raise-error row written after the step's log mark while the warm-up game runs
- 2026-12-11T20:22:37Z status=open owner=6-2c-the-advance-and-the-reset-meet-their-timing-targets by=harvest note=two-way door: assigned to 6.2c's QA stage to pin at the step
- 2026-12-11T22:22:31Z status=resolved-by:6-2c-the-advance-and-the-reset-meet-their-timing-targets by=lead note=pinned at the step by WarmUp.TestAFaultInTheWarmUpFailsTheStepAndGivesTheModeBack (QA's phase-2 row during the game; CR added no-row and row-before-step checks); deleting the Phase 2 line in StepWarm turns it red

### DW-215: A play-through reset whose settle wait expires (3 s ANALYSISWAIT) then spends 2.5 s more, past the reset limit of 2 s
- source: spec-6-2c-the-advance-and-the-reset-meet-their-timing-targets.md (QA) | severity: medium | fix-risk: medium | footprint: in-story
- evidence: QA AC1 run 1 on fresh 2-CPU local ocr-6-2c-qa stack, rush-week: final reset after game 5 took 5.670 s whole, settle 3.147 s (wait expired), remainder 2.523 s against 0.42-0.45 s for every other reset; content gate FAIL 'timing reset reached 2.523 s, past its limit of 2 s'; run 2 same tree passed (reset.max 0.451 s, settle 0); engine log empty afterwards
- 2026-12-11T21:50:43Z status=open owner=6-2c-the-advance-and-the-reset-meet-their-timing-targets by=qa note=unexplained; CR to root-cause (does the remainder after an expired settle wait contend with the still-running analysis?); a hosted occurrence would be a defect per U-138 (3)
- 2026-12-11T22:20:49Z status=routed owner=burndown by=cr note=cause measured: minute task meets reset; Cubes.SynchProductCubes reads its unfinished sync row as lost lock, waits 2 s
- 2026-12-11T22:58:22Z status=routed owner=6-3-epic-6-burn-down by=burndown note=chartered into Epic 6 burn-down (Story 6.3)
- 2026-12-12T04:01:13Z status=resolved-by:6-3-epic-6-burn-down by=lead note=Cubes.CheckEventRows ignores another process's unfinished event row (own lost lock and finished 20005 still retried); CubeBuild board-sync test with the old branch back 8.1-8.2 s + error (implement, QA); QA saw 12/140 real other-process unfinished rows beside the minute task that the old rule would have retried; resets after the fix: reset.max 0.38-0.48 s over 14 local Rush Week runs (implement 7, QA 3, lead smoke 3) and fixture 0.33 s; reopen_if=a reset over 2 s whose probe shows SyncCubes over 1 s
- 2026-12-12T04:01:18Z status=resolved-by:6-3-epic-6-burn-down by=lead note=correction to the line above: 13 local Rush Week runs after the fix (implement 7, QA 3, lead smoke 3), not 14

### DW-216: AC1's results lack probe numbers for 1-scene days and a live-weather dispatch re-read
- source: spec-6-2c-the-advance-and-the-reset-meet-their-timing-targets.md | severity: low | fix-risk: med | footprint: in-story
- evidence: Results: 1 scene 'not produced by any run of this stage'; 'the dispatch spacing was not re-read'; both live games faulted at a three-kind day (PlayThrough.Game's own check). CR re-read the queue's spacing on a reset: 0.93 to 1.03 s
- 2026-12-11T22:20:49Z status=wontfix-accepted owner=6-2c-the-advance-and-the-reset-meet-their-timing-targets by=cr note=reopen_if=owner asks for 1-scene numbers before ruling U-139, or a gate report shows a 1-scene advance over 1 s

### DW-217: StepWarm's doc says only a game fault gains the Phase 2 words; the code adds them to the closing new game's fault too
- source: spec-6-2c-the-advance-and-the-reset-meet-their-timing-targets.md | severity: low | fix-risk: low | footprint: in-story
- evidence: Installer.StepWarm appends RaiseWords to any tFault (the new game's, a runtime error); WarmUp.CheckPhaseTwoWords pins the new-game path. A doc edit there changes engineHash, so both reports would need regenerating
- 2026-12-11T22:20:49Z status=wontfix-accepted owner=6-2c-the-advance-and-the-reset-meet-their-timing-targets by=cr note=reopen_if=the next change to src/OcuRush/Install/Installer.cls; fold in the one-line doc fix

### DW-218: The click probe's settle, close and state could be swapped in Turn or PlayScene with every test green
- source: spec-6-2c-the-advance-and-the-reset-meet-their-timing-targets.md | severity: low | fix-risk: med | footprint: in-story
- evidence: PlayThroughRun checks the three parts are numbers summing to at most read and state above 0; no seam makes one part slow on demand without a production change
- 2026-12-11T22:20:49Z status=wontfix-accepted owner=6-2c-the-advance-and-the-reset-meet-their-timing-targets by=cr note=reopen_if=a DW-205 probe attribution names a part whose seconds disagree with a rerun of that click

### DW-219: Ready's limit of one advance again per RERAISESECONDS is not pinned by a test
- source: spec-6-2c-the-advance-and-the-reset-meet-their-timing-targets.md | severity: low | fix-risk: med | footprint: in-story
- evidence: Advance.TestThePlayThroughAdvancesAgainWhileASceneIsRaising raises on the first advance again, so reraised is 1 with or without the limit; Turn.Advance is the engine's own and no double keeps phase 2 failing
- 2026-12-11T22:20:49Z status=wontfix-accepted owner=6-2c-the-advance-and-the-reset-meet-their-timing-targets by=cr note=reopen_if=a report shows a day whose reraised is above 10

### DW-220: A reset whose settle wait ran out is not named by the content gate; only its settle seconds and an engine-log row show it
- source: spec-6-2c-the-advance-and-the-reset-meet-their-timing-targets.md | severity: low | fix-risk: med | footprint: in-story
- evidence: PlayThrough.Run faults on no settle-wait-expired row; measured in CR (DW-215) an expiry recurs when the minute task meets a reset; the fingerprint check after every reset catches late work
- 2026-12-11T22:20:49Z status=wontfix-accepted owner=6-2c-the-advance-and-the-reset-meet-their-timing-targets by=cr note=reopen_if=a fingerprint difference follows a reset whose settle reached Reset.ANALYSISWAIT

### DW-221: flake: Advance.TestRerunningPhaseTwoChangesNothing reads the single issue after a fixed Hang 2; the product answers 500 <UNDEFINED> GetIssueById while the issue's analysis still runs (platform-facts item), so a cold fresh stack can go red
- source: lead fresh check after 6.2c review (ci/unit-test.sh reverse order, ocr-6-2c-v2-fresh, Advance first) | severity: medium | fix-risk: low | footprint: in-epic
- evidence: 1 of 3 fresh runs of the class red: 'the issue is read' HTTP 500 <UNDEFINED>GetIssueById+2^datamodelAPI.impl.1 *statusCode, then INVALID OREF at +24; rerun on the same stack 36/36; reverse on fresh ocr-6-2c-v3-fresh 74/74; forward 74/74; test unchanged since 2.4c (cf7382d)
- 2026-12-11T22:50:00Z status=routed owner=burndown by=lead note=fix: wait until the issue's analysis is no longer running (or read through the list for status) instead of Hang 2; not caused by 6.2c
- 2026-12-11T22:58:22Z status=routed owner=6-3-epic-6-burn-down by=burndown note=chartered into Epic 6 burn-down (Story 6.3)
- 2026-12-12T03:46:14Z status=resolved-by:6-3-epic-6-burn-down by=lead note=Advance.TestRerunningPhaseTwoChangesNothing waits with GameCase.AnalysesStarted and reads status via the list call; AnalysesStarted(1) mutation red; Advance first on fresh stacks 36/36 (implement, QA); CR: no false green; reopen_if=the test reds again on a 500 GetIssueById

### DW-222: A Rush Week gate run's first advance (game 1, day 1) took 6.013 s past AD-17's 4 s limit on a 2-CPU local stack, call 3.896 s and queue 1.938 s; the next six runs on the same stack passed
- source: spec-6-3-epic-6-burn-down.md (implement) | severity: medium | fix-risk: medium | footprint: in-story
- evidence: ocr-6-3-m1 (local, 2 CPU), first gate run after the fix: advanceToReady.max 6.013 s (probe call 3.896, queue 1.938, scenes 2, reraised 0), next slowest 2.217/2.127 s; runs 2-7 passed (adv.max 2.004-2.279 s); advance code not touched by 6.3; recorded in the spec's Verification, Results
- 2026-12-12T01:50:40Z status=open owner=6-3-epic-6-burn-down by=impl note=unexplained first-advance stall; QA to watch the first gate run of each fresh stack and probe; a second occurrence or a hosted one is a defect per U-138 (3)
- 2026-12-12T03:46:09Z status=routed owner=8-2-the-demo-profile-runs-unattended by=lead note=not reproduced: QA's first gate run straight after a fresh stack came up passed (adv.max 2.032 s, g1d1), 9 more local runs passed; CR: 6.3's diff cannot cause it (inference); re-owned with the hosted timing entries (DW-212, DW-213): a second occurrence, or any on the hosted runner or demo host, is a defect per U-138 (3) and is investigated with the advance probe (call vs queue) and that advance's engine log rows
- 2026-12-12T04:02:40Z status=routed owner=8-2-the-demo-profile-runs-unattended by=lead note=U-139 condition (1) applies: any advance over 4 s on the hosted runner or the demo host is a defect, goes to the Contest Planner with the numbers, no rerun-to-green
- 2026-12-13T08:24:41Z status=routed owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=lead note=re-owned with its epics.md bullet when 8.2 was split before its plan (veto)
- 2026-12-14T00:20:08Z status=routed owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=adjudication note=over-4s_advances_now_print_probe+rows;no_recurrence;residual:read_the_Planner's_run_for_an_over-limit_block
- 2026-12-14T13:32:40Z status=resolved-by:8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=adjudication note=residual_recorded:demo_host_runs_M2,M3_in_platform-facts(ce61f01,2+4vCPU,verbatim_logs);the_over-limit_numbers_are_carried_by_DW-270(Planner,decision-pending)

### DW-223: CubeTaskDouble.StartWriter/StopWriter repeat SynchDouble.Start/Stop's job shape (Job ::5, a 10 s wait on a state global, a stop flag) instead of sharing one helper
- source: spec-6-3-epic-6-burn-down.md | severity: low | fix-risk: low | footprint: in-story
- evidence: src/OcuRush/Test/CubeTaskDouble.cls StartWriter/StopWriter vs src/OcuRush/Test/SynchDouble.cls Start/Stop; the spec's Design Notes say the writer follows SynchDouble's job shape and give no reason not to share it (Rule 2)
- 2026-12-12T03:40:00Z status=wontfix-accepted owner=6-3-epic-6-burn-down by=cr note=reopen_if=a third test double copies the Job-and-wait-for-a-state shape, or a fix lands in one copy and not the other

### DW-224: A phase-2 miss on the season's last day fails the play-through: PlayThrough.Ready accepts only a day-in-play refusal of the re-advance, but Advance.Refusal answers season-over first on the last day, so Installer.StepWarm fails the install; and a warm-up that needed a re-advance leaves no trace (StepWarm never reads probe.reraised and removes the log rows on a pass)
- source: epic-6-retro-2026-12-12.md (F1, F2) | severity: high | fix-risk: med | footprint: out-of-footprint
- evidence: PlayThrough.cls Ready ~529 (only day-in-play tolerated); Advance.cls Refusal ~625 (season-over before day-in-play); Installer.cls StepWarm ~343-344 (RemoveAfter on pass); re-checked by lead at HEAD 053ec2e
- 2026-12-12T04:23:30Z status=routed owner=8-1-the-ipm-package by=retro note=owner U-140: fix in 8.1 (the IPM install judges run) with a test of a last-day miss, and print the re-advance count on the Warm: line
- 2026-12-12T22:44:22Z occurrence=7-2-the-what-is-real-here-panel by=lead note=DW-237: a warm-up still failed once on an unraised scene after DW-209's re-advance
- 2026-12-13T07:00:09Z status=resolved-by:8-1-the-ipm-package owner=8-1-the-ipm-package by=lead note=PlayThrough.Ready accepts season-over from the re-advance (Advance.Refusal gives it only at or past the last day); Warm: line counts re-advances

### DW-225: ci/content-gate.sh passes and copies a report with a later effect applied in no game (only gate.sh content checks it), and has no EXIT/INT/TERM trap, so a cancelled run keeps the seat
- source: epic-6-retro-2026-12-12.md (F3, F11) | severity: medium | fix-risk: low | footprint: out-of-footprint
- evidence: ci/content-gate.sh ~230-256 checks result and hashes only; release_seat ~263 runs only on normal ends
- 2026-12-12T04:23:30Z status=routed owner=8-2-the-demo-profile-runs-unattended by=retro note=U-140 item 2 accepted; not Epic 7 scope: the jq check gate.sh uses plus one content-gate.test.sh case, and a signal trap
- 2026-12-13T08:24:41Z status=routed owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=lead note=re-owned with its epics.md bullet when 8.2 was split before its plan (veto)
- 2026-12-14T00:20:08Z status=resolved-by:8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=adjudication note=unapplied_later_refusal+INT/TERM_trap(ci/content-gate.sh);content-gate.test.sh_later-effect_and_TERM_cases

### DW-226: Content guide and dataset doc wording: the one-problem-off-per-day rule holds in recorded weather only; reload-then-play after a staging reload is ambiguous; the re-advance fault and the later-effect gate line are undocumented; a dayZero-only change takes the slow reload path; guide check 10 claims no event can match no scene (DW-207)
- source: epic-6-retro-2026-12-12.md (F5, F15, F18, F20; DW-207) | severity: medium | fix-risk: low | footprint: out-of-footprint
- evidence: docs/content-guide.md ~95, 450, 478, 514-524; docs/season-dataset.md ~62
- 2026-12-12T04:23:30Z status=routed owner=8-3-the-readme by=retro note=U-140 item 3 accepted; docs only, with the README work
- 2026-12-14T08:35:26Z status=resolved-by:8-3-the-readme by=adjudication note=D1_(a)-(f),(a2)_applied:docs/content-guide.md:95,450,480,482,519,521,524;docs/season-dataset.md:62;pinned_by_content-guide.test.sh+season-dataset.test.sh(kinds_away_agree)

### DW-227: No contract or e2e suite plays the season the default local and demo installs ship (Rush Week): ci/stack.sh and the suites default to the test profile and fixture-3day
- source: epic-6-retro-2026-12-12.md (F7) | severity: medium | fix-risk: low | footprint: out-of-footprint
- evidence: Installer.cls SEASONS ~22; ci/stack.sh ~43/145; tests/e2e, tests/contract
- 2026-12-12T04:23:30Z status=routed owner=8-2-the-demo-profile-runs-unattended by=retro note=U-140 item 5: one smoke with OCR_STACK_PROFILE=local in 8.2's demo checks
- 2026-12-13T08:24:41Z status=routed owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=lead note=re-owned with its epics.md bullet when 8.2 was split before its plan (veto)
- 2026-12-14T00:20:08Z status=resolved-by:8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=adjudication note=dashboard.spec.js_asserts_rush-week,5_days,seasonEnd,state_shape_on_local

### DW-228: Cubes.CheckEventRows skips every unfinished event row on an inferred premise (a real product sync finishes its own rows before it returns); no committed test runs the real sync tasks to pin it
- source: epic-6-retro-2026-12-12.md (F8) | severity: medium | fix-risk: low | footprint: out-of-footprint
- evidence: Cubes.cls ~116-118; CubeTaskDouble writes its unfinished row inside OnTask; 6.3 QA scratch measurement 34 calls all finished
- 2026-12-12T04:23:30Z status=routed owner=8-2-the-demo-profile-runs-unattended by=retro note=U-140 item 5: a stack test asserting every row a real SynchCube/SynchIssueCube/BuildCubes call wrote has a FinishTime
- 2026-12-13T08:24:41Z status=routed owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=lead note=re-owned with its epics.md bullet when 8.2 was split before its plan (veto)
- 2026-12-14T00:20:08Z status=resolved-by:8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=adjudication note=Test.CubeBuild.TestTheRealSyncTasksFinishEveryEventRowTheyWrite(user-filtered)

### DW-229: Epic 6 retro lows F9, F10, F12-F14, F16, F17, F19, F21-F23 (pool test asserts 10 not the measured 12 jobs; timed-out gate releases the seat while the container play-through runs; slipsPerDayMin with nothing to slip; Active.Copy error masked; day checks only after advances; ShelfLife skips only OCR- lots; day-0 exceptions only season-tested; ClickAt any process's row; install-test literals; per-day slips unchecked; AD-7 omits the Source refusal and warm-error rows log as Choice:Apply)
- source: epic-6-retro-2026-12-12.md (lows) | severity: low | fix-risk: low | footprint: out-of-footprint
- evidence: epic-6-retro-2026-12-12.md Code lenses F9-F23 with file and line
- 2026-12-12T04:23:31Z status=wontfix-accepted owner=8-2-the-demo-profile-runs-unattended by=retro note=U-140 item 6 accepted; reopen_if=any of these is seen failing a gate, an install or a player's game (each named finding is its own probe)

### DW-230: A reset or new game that starts while scene processes still confirm earlier choices fails on their instance lock and leaves the game resetting (page: The last reset did not finish) until another new game succeeds
- source: spec-7-1-the-warehouse-dashboard-task-4.md | severity: med | fix-risk: med | footprint: in-epic
- evidence: QA 7.1: three times on one local stack (runs 72, 129/131, 139), through the new-game route and Seat:Handover, each right after a played game with unconfirmed choices; error 'Failed to acquire exclusive lock on instance of OcuRush.Production.SceneProcess'; src/OcuRush/Product/Analysis.cls ClearSceneWork deletes each process once, with no retry (cause: inference)
- 2026-12-12T11:08:37Z status=routed owner=7-2-the-what-is-real-here-panel by=qa note=pre-existing path, not in 7.1's diff; a player or the demo host's handover can reach it; dashboard.spec.js waits for confirmed choices so it does not hit it
- 2026-12-12T12:17:29Z occurrence=7-1-the-warehouse-dashboard-task-4 by=cr note=cause measured: scene processes held OnResponse 20 s past confirmed; the delete gives up at 10 s (3 of 8 runs)
- 2026-12-12T22:44:22Z status=resolved-by:7-2-the-what-is-real-here-panel owner=7-2-the-what-is-real-here-panel by=lead note=own wait on the issue cache's signal plus a delete retry backstop (build f19cd91); new game after an early close 200 in 0.21 s; the reviewed tests now prove the early close and the retry

### DW-231: The installer makes ocurushviewer, whose password is in the README, on every local-profile install; on a judge's own instance (the IPM package) the web port may be reachable from the network
- source: spec-7-1-the-warehouse-dashboard-task-4.md | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: Installer.StepViewer makes the account for the local profile and knows nothing of the port; Viewer.cls and the README rest the published password on 127.0.0.1, which only docker-compose.yml gives. Story 8.1 calls the same Installer.Run on an instance it did not start, and its criteria do not mention the account.
- 2026-12-12T11:48:57Z status=routed owner=8-1-the-ipm-package by=cr note=8.1 decides: no viewer on an IPM install, a password of its own, or a stated warning; the Docker install is as U-141 allows
- 2026-12-13T07:00:09Z status=resolved-by:8-1-the-ipm-package owner=8-1-the-ipm-package by=lead note=no viewer on a package install whatever the profile (AD-13 amended; owner kept U-151, its test condition met by the ipm-test grant checks and step 4b)

### DW-232: The BI classes read Engine, Store and Season (Board.Score, Clock.Today, Lots.MINDAYS, the game and scene rows, the active season); the spine's layer diagram gives BI one arrow, to the product gateway
- source: spec-7-1-the-warehouse-dashboard-task-4.md | severity: low | fix-risk: low | footprint: in-story
- evidence: The spec's Always section requires these reads so that the dashboard makes no second rule; the review removed the reverse arrow (Engine.Config no longer reads BI.Dashboard). Only the spine's diagram is behind.
- 2026-12-12T11:49:11Z status=by-design owner=7-1-the-warehouse-dashboard-task-4 by=cr note=spec-bound; the lead adds the arrow BI --> Engine to the spine's diagram with the next amendment

### DW-233: A library copy of the dashboard that somebody locked is not replaced by the installer's step, which still prints ready
- source: spec-7-1-the-warehouse-dashboard-task-4.md | severity: low | fix-risk: low | footprint: in-story
- evidence: The import replaces an unlocked copy only; our XData sets locked=false and the viewer holds no edit resource, so only an administrator can lock it.
- 2026-12-12T11:49:11Z status=wontfix-theoretical owner=7-1-the-warehouse-dashboard-task-4 by=cr note=real only when an administrator locks OcuRush/Warehouse.dashboard by hand and then installs again

### DW-234: The viewer's rerun does not compare or clear the account's EscalationRoles
- source: spec-7-1-the-warehouse-dashboard-task-4.md | severity: low | fix-risk: low | footprint: in-story
- evidence: Security.Users has the property; EnsureAccountInSys sets roles and flags only, and nothing of ours or of the product sets an escalation role.
- 2026-12-12T11:49:11Z status=wontfix-theoretical owner=7-1-the-warehouse-dashboard-task-4 by=cr note=real only when an administrator gives ocurushviewer an escalation role by hand

### DW-235: A new game or handover started within about 5 s of a choice waits for the product's completion to return (4.8 s measured 0.1 s after a choice), over AD-17's 2 s reset limit; it succeeds, and the content gate does not time that case
- source: spec-7-2-the-what-is-real-here-panel.md | severity: low | fix-risk: high | footprint: in-epic
- evidence: 7.2 plan M5: the product locks the issue's analysis until completeissueworkflow returns; 5.0 s before 7.2, 2.9 s instead of 8.2 s when the reset starts 2 s after the choices
- 2026-12-12T14:57:34Z status=wontfix-accepted owner=7-2-the-what-is-real-here-panel by=lead note=the product's own lock, no safe way around it; reopen_if=a new game after a choice fails, or takes over 10 s, on the demo host

### DW-236: The page shows no waiting line while a new game is being set up or a seat is handed over: the New game button is only marked disabled, for an ordinary reset, for the up to 5 s after a choice (DW-235) and for DW-230's fallback of up to 30 s
- source: spec-7-2-the-what-is-real-here-panel.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: web/js/main.js render() sets aria-disabled for the busy key new-game and no text (read at f19cd91); 7.2's long-reset check held POST /game and a give-up 19.5 s with no error line; Contest Planner, 2026-12-12: a page that looks frozen reads as a broken demo
- 2026-12-12T18:03:55Z status=open owner=7-2-the-what-is-real-here-panel by=lead note=fix in 7.2: QA records what the player and the next visitor see, the review patches one plain line (new public text, veto item)
- 2026-12-12T22:41:07Z status=resolved-by:7-2-the-what-is-real-here-panel owner=7-2-the-what-is-real-here-panel by=cr note=newGameWait and giveUpWait in #status; no read while Give up is on its way; 2 phases.spec pins, both mutations red

### DW-237: A fresh stack's install failed in its warm-up game: the product did not raise a scene's issue within 10 seconds; the second attempt passed
- source: spec-7-2-the-what-is-real-here-panel.md | severity: low | fix-risk: med | footprint: in-epic
- evidence: 7.2 implement's review pass, once, on a busy host (cause: host load, inference); a failed warm-up fails the whole install; compare DW-224 (StepWarm's re-advance)
- 2026-12-12T18:03:55Z status=open owner=7-2-the-what-is-real-here-panel by=harvest note=lead adjudicates at 7.2's close
- 2026-12-12T22:44:22Z status=routed owner=8-1-the-ipm-package by=lead note=same message as DW-209 (resolved in 6.2c by the warm-up's re-advance), so the re-advance did not save this warm-up; not seen in 3 later fresh builds; 8.1 owns StepWarm with DW-224: read both together
- 2026-12-13T07:00:09Z status=resolved-by:8-1-the-ipm-package owner=8-1-the-ipm-package by=lead note=one replay after a scene's own NOISSUETEXT miss, named on the Warm: line; a second miss fails naming both; gate patterns accept the replayed run

### DW-238: The asOf wiring through Composer.Figures and State.Kpi is pinned only by a source-text scan (Boundary), which a disabled or inverted condition passes
- source: spec-7-2-the-what-is-real-here-panel.md | severity: low | fix-risk: med | footprint: in-story
- evidence: Boundary.TestTheRealClockMarkIsAskedWhereAFigureAndAKpiAreBuilt regex-matches method text; If 0 && ClockMarked(...) stays green; no KPI is marked (D3), so a behavioral test needs a seam on Figures and Kpi (engine hash)
- 2026-12-12T22:41:13Z status=wontfix-accepted owner=7-2-the-what-is-real-here-panel by=cr note=reopen_if=a KpiDefinitions entry carries realClock (that story adds a test through Figures and Kpi)

### DW-239: A reset that meets a blocked scene process can hold POST /game or DELETE /seat about 40 s, past the 25 to 30 s the class docs give; the demo front end's request timeout is unmeasured
- source: spec-7-2-the-what-is-real-here-panel.md | severity: low | fix-risk: low | footprint: in-story
- evidence: Analysis.ClearSceneWork starts a new %DeleteId while under CLEARSECONDS (30) and each waits about 10 s on the lock; Analysis and Reset docs say 30 s and about 25 s; the spec left the hosted front end unmeasured
- 2026-12-12T22:41:13Z status=wontfix-accepted owner=7-2-the-what-is-real-here-panel by=cr note=reopen_if=a reset or handover answers after 30 s, or a request held 30 s through the demo host answers 502 or 504

### DW-240: Two spec-approved choices of 7.2 are not in the spine: ClearSceneWork's 30 s retry is a second wait outside AD-17's reset target, and the good-stock rule's days come from the engine (Lots.MINDAYS), not content (AD-8)
- source: spec-7-2-the-what-is-real-here-panel.md | severity: low | fix-risk: low | footprint: out-of-footprint
- evidence: Analysis.CLEARSECONDS=30 (spec Tasks, matrix row Process already blocked); AD-17 exempts only ANALYSISWAIT; Composer.RuleSlots fills good-stock from Lots.MINDAYS; AD-8 says the rules come from content
- 2026-12-12T22:41:18Z status=by-design owner=7-2-the-what-is-real-here-panel by=cr note=spec-bound; Rule 20 candidates for the lead: an AD-17 note like U-121's, and AD-8's rules from content or the engine's rule

### DW-241: Composer.Texts() repeats Board.Texts() line for line (read the class's own XData Texts as JSON); the spec names Board's as the pattern but gives no reason not to share one reader
- source: spec-7-2-the-what-is-real-here-panel.md | severity: low | fix-risk: low | footprint: out-of-footprint
- evidence: src/OcuRush/Engine/Composer.cls Texts() and src/OcuRush/Engine/Board.cls:67-72 Texts() are the same four lines (Rule 2); a shared reader would change Board, an Epic 3 file
- 2026-12-12T22:41:18Z status=wontfix-accepted owner=7-2-the-what-is-real-here-panel by=cr note=reopen_if=a third class adds a reader of its own XData Texts block

### DW-242: The result screen's dashboard link opens a new tab, and a hidden seated tab sends nothing, so the idle rule can end the seat and the season's result (local installs: 180 s with a queue, 1800 s alone)
- source: epic-7-retro-2026-12-13.md | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: web/js/view.js:344 target _blank; web/js/main.js:108,359-363 hidden tab clears its timer; Engine/Config.cls:25,28; Engine/Seat.cls:119
- 2026-12-13T00:18:56Z status=routed owner=8-3-the-readme by=x0 note=Epic 7 retro R1: the README's dashboard section says to come back to the game tab within the idle time (recommended), or the result screen keeps the seat while hidden; 8.3 decides
- 2026-12-14T08:35:26Z status=resolved-by:8-3-the-readme by=adjudication note=both_halves(U-150):README.md:75_come-back_line_with_Config_idle_minutes;web/js/main.js:89,183_keeps_the_seasonEnd_result_after_the_seat_ends;seat-fixtures.spec.js_new_test

### DW-243: Viewer.ViewerState swallows every error and returns its all-false defaults, which the demo and test installs' no-viewer checks assert, so a failed read passes as viewer removed
- source: epic-7-retro-2026-12-13.md | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: Product/Viewer.cls:163-165 Catch only restores the namespace; Test/Viewer.cls:51,63 assert the defaults
- 2026-12-13T00:18:56Z status=routed owner=8-1-the-ipm-package by=x0 note=Epic 7 retro R3: return a failure flag and assert the read succeeded; read with DW-231
- 2026-12-13T07:00:09Z status=resolved-by:8-1-the-ipm-package owner=8-1-the-ipm-package by=lead note=ViewerState returns its read error and the no-viewer checks assert it; residual Exists-reads-error-as-absent judged theoretical, reopen_if=a no-viewer check passes on a stack where the viewer exists

### DW-244: The dashboard's expiring figure writes its own good-stock window instead of reading Lots, and its title types 21 days; nothing ties the dashboard to Lots.Good
- source: epic-7-retro-2026-12-13.md | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: BI/Figures.cls:84-89; Engine/Lots.cls:1-5 the one rule for good stock; Test/Dashboard.cls:224; BI/Dashboard.cls:43 types 21 days
- 2026-12-13T00:18:56Z status=routed owner=9-1-a-second-season by=x0 note=Epic 7 retro R2+R5: a second season is when the window could change; the figure and title read Lots (MINDAYS and the window), or a test ties them
- 2026-12-14T15:37:18Z owner=11-1-a-second-season by=owner note=U-171: the second season moved from Story 9.1 to Epic 11, Story 11.1; its epics.md bullet moved with it
- 2026-12-15T03:53:57Z status=resolved-by:11-1-a-second-season by=adjudication note=Lots.IsGood is the one date test for Lots.Good and Figures.ExpiringUnits; LotsWindow edges; Dashboard ties the title to Lots.MINDAYS and the KPI (DeepSee) to Lots.Good

### DW-245: Epic 7 retro lows R8-R12, R14: empty cube name in dashboard-cube-not-built rows; ClearSceneWork's shared 30 s budget with no deadline test; open panels never pruned; a stale read notice outranks the waiting lines; no test of a failed give-up that resumes reading; duplicated watchState and Errors helpers
- source: epic-7-retro-2026-12-13.md | severity: low | fix-risk: low | footprint: in-epic
- evidence: Reset.cls:436-446; Product/Analysis.cls:123,136-140; web/js/main.js:20,51,90-93,296-298,345-349; tests/e2e/dashboard.spec.js:64 vs seat.spec.js:58; Test/SceneWork.cls:75 vs SceneResponse.cls:27
- 2026-12-13T00:18:56Z status=wontfix-accepted owner=7-2-the-what-is-real-here-panel by=x0 note=reopen_if=any of them shows in a played game, a gate or a red test

### DW-246: A package install serves /ocurush and /ocurush/api without sign-in on the instance's own web port, which may face the network, and neither its closing line nor the README's IPM section tells the judge
- source: spec-8-1-the-ipm-package.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: StepWebApps makes both applications unauthenticated (AutheEnabled 64, OcuRushPlayer) on the IPM path as on Docker, where ports bind to 127.0.0.1; AD-13 allows the routes; ClosingLines' package form and README ## Install with IPM say nothing of it
- 2026-12-13T06:58:09Z status=routed owner=8-3-the-readme by=cr note=the IPM paragraph says the game's routes answer without sign-in on the instance's web port (AD-13); veto-window words
- 2026-12-14T08:35:26Z status=resolved-by:8-3-the-readme by=adjudication note=README.md:107_Install_with_IPM_says_the_game_and_API_are_served_without_sign-in_on_the_instance's_web_port(AD-13);the_installer's_closing_line_is_unchanged(installer_output_out_of_8.3_scope;the_README_is_where_the_judge_reads_it)

### DW-247: The test-only folder is named in three places (Installer.TESTONLY, PlayThrough.SOURCESKIP for the engine hash, ci/content-gate.sh's host hash) though the spec defines it once
- source: spec-8-1-the-ipm-package.md | severity: low | fix-risk: med | footprint: in-story
- evidence: src/OcuRush/Engine/PlayThrough.cls:99 SOURCESKIP = Test and ci/content-gate.sh:198 season-hash.sh ... Test predate TESTONLY; Boundary forbids Engine reading Install, so one cannot read the other
- 2026-12-13T06:58:09Z status=wontfix-accepted owner=8-1-the-ipm-package by=cr note=reopen_if=the Test folder is renamed or a second test-only folder appears, so TESTONLY and SOURCESKIP or the gate's hash differ

### DW-248: Spine text lags Story 8.2's decisions: AD-1 (h)/(i) say 'at install' (the start duty rotates and reads at runtime), AD-8 'logs every call' (public reads past the per-run cap write no row), AD-14 'once per game day' (an expired claim is armed again), AD-15's step list (StepJournal, StepStart), AD-18 'resets the world' (an untouched day 0 is kept, D2), AD-19 'all gating tests recorded' (the demo suite plays live)
- source: spec-8-2-the-demo-profile-runs-unattended.md | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: Code follows the spec (D1, D2, D5, the StepJournal/StepStart Tasks, DW-157's matrix row) and the epic (DW-127's cap, AD-18's demo-profile suite); the lead's Rule 20 pass amended AD-13, AD-15 (image, source stage) and AD-18 only, so these six Rule texts now contradict the amended ADs or the epic
- 2026-12-13T15:37:40Z status=escalated owner=burndown by=cr note=lead: Rule 20 amendment of the six AD texts (veto window) or a ruling to change code; spine is lead-only
- 2026-12-13T15:41:12Z status=resolved-by:8-2-the-demo-profile-runs-unattended owner=8-2-the-demo-profile-runs-unattended by=lead note=Rule 20 amendment of AD-1 (h)(i), AD-8, AD-14, AD-15 steps, AD-18 restart, AD-19 demo suite; lint ok; veto U-158

### DW-249: A failed engine-log purge fails the whole start duty (Restart.Run throws on Log.Purge), so ready stays false and every 30 s retry rotates the password and clears the seat again, while Reset.Finish only logs log-purge-failed
- source: spec-8-2-the-demo-profile-runs-unattended.md | severity: low | fix-risk: med | footprint: in-story
- evidence: Restart.cls ThrowOnError(Log.Purge) against Reset.cls Finish's log-and-continue; a purge fails only when a %DeleteId of a log row fails, which nothing in the product or engine provokes today; making it non-fatal needs a purge double to pin it (over 15 lines)
- 2026-12-13T15:37:49Z status=wontfix-accepted owner=8-2-the-demo-profile-runs-unattended by=cr note=reopen_if=an engine-log restart-failed row whose text names the purge, or health ready false with logFull true on the demo host

### DW-250: Health's ready can read true for the moment between an instance start and the production's auto-start, because Restart.Ready compares the start record with ProductionStartedAt, which still holds the previous start until StartProduction runs
- source: spec-8-2-the-demo-profile-runs-unattended.md | severity: med | fix-risk: low | footprint: in-story
- evidence: Code-wise the window exists (Ens.Director sets started only in StartProduction). Measured on ocr-8-2cr-u1, 3 docker restarts polling health every 0.05-0.1 s inside the container: the first answer came 70-110 ms after the new ProductionStartedAt and after the duty's restart row, every time
- 2026-12-13T15:37:49Z status=wontfix-theoretical owner=8-2-the-demo-profile-runs-unattended by=cr note=real if /ocurush/api/health answers before the production's auto-start (a ready:true seen with ProductionStartedAt still the old start)

### DW-251: Seat.Status restates the end conditions of Seat.Gate and Seat.Expire (activity limit, notice pass, place expiry) as a pure read instead of sharing predicates with them
- source: spec-8-2-the-demo-profile-runs-unattended.md | severity: low | fix-risk: med | footprint: in-story
- evidence: Seat.cls Status against Gate and Expire: three one-line predicates, negated; Test.SeatRule.TestTheStatusFollowsTheIdleRulesAndWritesNothing ages the seat past each limit and pins their agreement; sharing them means a refactor of the gated hot path (about 18 lines) and a new engine hash
- 2026-12-13T15:37:49Z status=wontfix-accepted owner=8-2-the-demo-profile-runs-unattended by=cr note=reopen_if=a change to Gate's or Expire's end conditions lands without the same change in Status, or health's seat disagrees with the gate

### DW-252: Test.Advance.TestAnAdvanceRaisesTheDaysIssue failed once on a fresh stack (first class of a full run): CallsTo(runissueanalysis) was not 2 although the fingerprint showed 2 issues and 2 analyses; 3 reruns passed. A repost of the same uid (PlayThrough.cls:569 counts only a uid's first POST) or a late call-log row would explain it (inference)
- source: smoke-8-2 | severity: med | fix-risk: low | footprint: in-epic
- evidence: s82-full.log: Advance 36/37, assertion 'two analyses were started: each kind names the scene process'; reruns on fresh ocr-8-2-r1-adv 37/37 x3; Advance.cls untouched by 8.2
- 2026-12-13T17:13:24Z status=routed owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=lead note=8.2b (gates hold): count distinct uids, as PlayThrough does, or show why a repost happened, with the call-log rows; Rule 19
- 2026-12-14T00:20:08Z status=resolved-by:8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=adjudication note=Test.Advance_basis_D16(issues_hold_analyses;no_stray_or_foreign_start;rows_named);37/37_on_3_fresh_stacks;residual_by-design_DW-255

### DW-253: PlayThrough.TimeAdvance cannot withhold its own log through Gateway.SecretIn (test-support only under AD-1 exception (i)); the host script withholds the log in its instance session before printing (D11); the spec's task text still says TimeAdvance withholds
- source: spec-8-2b-the-demo-s-timings-are-measured-and-its-gates-hold.md | severity: med | fix-risk: low | footprint: in-story
- evidence: Test.Boundary TestRealTreeHasNoFindings red on a draft that called SecretIn from PlayThrough
- 2026-12-13T22:36:55Z status=routed owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=harvest note=lead ruling: keep the host-script withholding and AD-1 as it is; 8.2b's code review checks no path prints a log unwithheld and amends the task text
- 2026-12-14T00:20:08Z status=resolved-by:8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=adjudication note=task_text_amended(lead_ruling);host_script_withholds_in_session;CR_extended_to_gate-run_lines(secret_in)

### DW-254: ci/host-timings.sh prints the probe and rows of an over-limit gate advance only for the report's three slowest advances (PlayThrough SLOWEST 3); a fourth advance over 4 s prints none
- source: spec-8-2b-the-demo-s-timings-are-measured-and-its-gates-hold.md | severity: low | fix-risk: med | footprint: in-story
- evidence: PlayThrough Parameter SLOWEST = 3; gate_run selects from .timings.advanceToReady.slowest[] only
- 2026-12-14T00:17:12Z status=wontfix-accepted owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=cr note=reopen_if=a host run's gate report lists its three slowest advances all over 4 s (more may be hidden)

### DW-255: Test.Advance's AC8 check (D16) passes when OcuRush starts no analysis and the product's minute task starts both inside the test's few seconds
- source: spec-8-2b-the-demo-s-timings-are-measured-and-its-gates-hold.md | severity: low | fix-risk: med | footprint: in-story
- evidence: TestAnAdvanceRaisesTheDaysIssue: tHeld accepts an analysis whoever started it; the stray and foreign-run checks are subset checks
- 2026-12-14T00:17:12Z status=by-design owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=cr note=D16 spec-bound; a skipped start re-raises and faults the content gate; lead: AC8 wording predates D16

### DW-256: PlayThrough.TimeAdvance's skip of DayFault (TimeDay checks 0) is pinned by no unit test: the fixture's day 1 raises no fault, so checks 1 passes too
- source: spec-8-2b-the-demo-s-timings-are-measured-and-its-gates-hold.md | severity: low | fix-risk: med | footprint: in-story
- evidence: Test.PlayThroughRun uses the fixture's two-kind day 1; only the host run's three-kind trials exercise it
- 2026-12-14T00:17:12Z status=wontfix-accepted owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=cr note=reopen_if=a host run's live trial stops as could-not-be-measured on a three-kind day, or TimeDay's checks changes

### DW-257: ci/host-timings.sh repeats ci/content-gate.sh helpers (dc and session, the SecretIn capture tail, the TERM-poll-KILL loop) instead of sharing them (Rule 2)
- source: spec-8-2b-the-demo-s-timings-are-measured-and-its-gates-hold.md | severity: low | fix-risk: med | footprint: in-story
- evidence: engine_rows vs content-gate capture_session; stop_child vs stop_children; content-gate.sh runs main when sourced
- 2026-12-14T00:17:12Z status=wontfix-accepted owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=cr note=reopen_if=a third ci/ script copies one of these helpers, or a fix lands in one copy and not the other

### DW-258: Board.Close: a ledger-cube lock held past about 0.9 s still reads a click over 1 s (the product's build waits 1 s for its lock before it fails); the smoke's 2.4 s trigger was not reproduced live
- source: spec-8-2b-the-demo-s-timings-are-measured-and-its-gates-hold.md (rework 1 deferred) | severity: low | fix-risk: med | footprint: in-epic
- evidence: rework 1 on ocr-8-2b-rw1 (local, 2 CPU): held lock 1.05/1.5/2.5 s -> board sync 1.16/1.53/2.53 s with the new retry (3.06 s before); minute task at 31+300 offsets never overlapped a lost lock
- 2026-12-14T02:59:20Z status=routed owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=harvest note=reopen_if a hosted or smoke click over 1 s whose probe puts the time in Board.Close; 8.2c reads the Planner's host run for click maxima (with DW-212)
- 2026-12-14T03:27:10Z occurrence=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=cr note=cr r1: med per cr (AD-17 click path seen twice in play); holder unknown, OcuRush's own ledger builds not ruled out
- 2026-12-14T13:32:41Z status=wontfix-accepted owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=adjudication note=the_product's_1s_build-lock_wait_is_not_OcuRush's_to_change;the_probe_now_tells_it_apart reopen_if=a_gate_or_host_click_over_1s_whose_probe_reads_build_attempts>1_or_lock_rows>0

### DW-259: The click probe records no cube-retry attempts or lost locks for the board's sync, so a Board.Close over 1 s cannot be told apart as a lock wait or a retry pause
- source: spec-8-2b-the-demo-s-timings-are-measured-and-its-gates-hold.md | severity: med | fix-risk: med | footprint: in-story
- evidence: Reset.SyncCubes drops BuildOwnCubes' attempts and SynchProductCubes returns none; the smoke's 2.399 s close (DW-205) could not be attributed
- 2026-12-14T03:27:10Z status=routed owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=cr note=add the board sync's attempts and lost-lock rows to the click probe before the Planner's host run (DW-205, DW-258)
- 2026-12-14T13:32:40Z status=resolved-by:8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=adjudication note=probe_chain(synchAttempts,buildAttempts,lockRows)_built;CubeBuild+PlayThroughRun_pin_it;host-timings.sh_prints_it

### DW-260: Cube-lock retry defaults: no test pins LOCKATTEMPTS 9 and LOCKPAUSE 2, and the cost of a lock that never clears grew (about 18 s per own cube, 46 s per install rebuild) unmeasured against before
- source: spec-8-2b-the-demo-s-timings-are-measured-and-its-gates-hold.md | severity: low | fix-risk: med | footprint: in-story
- evidence: every default-retry test lets its lock go after one failure; cr r1 timed TestInstallStopsWhileACubeStaysLocked at 46.1 s with 9 attempts (ocr-8-2bcr-m2)
- 2026-12-14T03:27:10Z status=wontfix-accepted owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=cr note=reopen_if=a cube call fails 'locked on all N attempts' with N not 9, or after under 9 s of pauses

### DW-261: RetryOnLock's pauseSeconds became a cap: test callers passing 5,2 or 5,1 (Test.Reset, Test.CustomObjects, Test.CustomCubes) now pause 1.5 s in all, not 8 s or 4 s
- source: spec-8-2b-the-demo-s-timings-are-measured-and-its-gates-hold.md | severity: low | fix-risk: low | footprint: out-of-footprint
- evidence: pauses 0.1+0.2+0.4+0.8 s; each BuildOwnCube attempt still waits 1 s for a held lock, so 5 attempts span about 6.5 s against holds of 0.02-0.14 s measured
- 2026-12-14T03:27:10Z status=wontfix-accepted owner=8-2b-the-demo-s-timings-are-measured-and-its-gates-hold by=cr note=reopen_if=a Test.Reset, CustomObjects or CustomCubes run fails with 'locked on all 5 attempts'

### DW-262: The class doc of OcuRush.Content.Loader (Loader.cls:36-37) says no event can match no scene; CheckDays checks a kind only on a day that has a scene of it
- source: spec-8-3-the-readme.md | severity: low | fix-risk: low | footprint: in-epic
- evidence: Loader.cls:1203-1235 (CheckDays) and Advance.cls:207 (the runtime fault); AD-16
- 2026-12-14T07:43:44Z status=routed owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=harvest note=correct the doc comment in a story that already changes src/OcuRush (the engine hash and both play-through reports change with it)
- 2026-12-14T13:32:40Z status=resolved-by:8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=adjudication note=Loader.cls_class_doc_sentence_replaced(task9)

### DW-263: The demo proxy sample answers 404 at / while the teaser's end card and other public text name the bare host demo.ocurush.com; the README now links /ocurush/
- source: spec-8-3-the-readme.md | severity: med | fix-risk: low | footprint: in-epic
- evidence: deploy/nginx-ocurush.conf:63-65 returns 404 for every path but /ocurush/ and the lots path; docs/handoff/teaser-asset.md:23 says the demo plan must serve that hostname
- 2026-12-14T08:32:31Z status=routed owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=cr note=add a root redirect to /ocurush/ in the sample (no new route reaches the instance, AD-13); the Planner redeploys the proxy
- 2026-12-14T13:32:40Z status=resolved-by:8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=adjudication note=nginx_sample_location_=/_return_301_/ocurush/;demo.test.sh+demo-test.sh_pin_it;redeploy_is_the_Planner's(U-166)

### DW-264: The README's TL;DR, demo section and Online Demo bonus row say the demo can be played now; nothing in this repository shows the host serves the release
- source: spec-8-3-the-readme.md | severity: med | fix-risk: low | footprint: out-of-footprint
- evidence: README.md:10,115,128; docs/handoff/demo-deploy.md says the Planner deploys; this review may send no request to the host
- 2026-12-14T08:32:31Z status=decision-pending owner=burndown by=cr note=human=confirm https://demo.ocurush.com/ocurush/ serves this release before the README is published
- 2026-12-14T15:17:40Z status=dropped by=unattended note=action_item:epic-8-retro-item-74-confirm-https-demo-ocurush-com-ocurush-s (human: the Contest Planner confirms the host serves the release; U-167)

### DW-265: The README's IPM section does not say the install changes the instance, needs internet access for the kit, stops part way when the kit tables hold other rows, and has no uninstall
- source: spec-8-3-the-readme.md | severity: med | fix-risk: low | footprint: in-story
- evidence: Installer steps make a service user, unauthenticated web apps, production items, KPIs, custom objects and IRIS BI on /csp/sc before the kit load; Installer.cls:1104 stops with 'Remove the instance and install again'
- 2026-12-14T08:32:31Z status=decision-pending owner=burndown by=cr note=public text the spec does not give (veto window): owner decides the words, e.g. install on a fresh instance of the contest image
- 2026-12-14T15:17:40Z status=routed owner=9-1-a-second-season by=unattended note=veto U-170: README package-install caveats in the ruled words (fresh instance of the contest image; changes the instance; needs internet for the kit; stops part way on foreign kit rows; no uninstall; a rerun changes no setting and starts a new game, retro R3; one sign-in wording, retro R11)
- 2026-12-14T15:31:52Z by=owner note=U-170 kept: the caveat wording as ruled; ships before the release, in Epic 9's X.0 pass
- 2026-12-14T15:34:12Z by=x0 note=to Epic 9 X.0 (owner U-169, U-170: ships before the release); with retro R3, R11
- 2026-12-14T15:34:31Z status=routed owner=9-0-epic-8-deferred-cleanup by=x0 note=moved from 9.1 to 9.0 (owner decision U-169: release work ahead of the season); its epics.md bullet moved with it
- 2026-12-14T19:30:09Z status=resolved-by:9-0-epic-8-deferred-cleanup by=adjudication note=README.md:105-107 caveat paragraph and rerun sentence (owner words U-170, corrected by veto U-173); shared sign-in phrase in Installer ClosingLines and StepViewer; repo.test.sh 99

### DW-266: D9(2)'s release-day fill of the Survey, Article and Video bonus rows turns tests/ci/repo.test.sh red: EMPTY_BONUSES requires those rows empty (task 10)
- source: spec-8-3-the-readme.md | severity: med | fix-risk: low | footprint: in-story
- evidence: a README copy with '| Complete the Survey | <proof> | + |' fails 'bonus table: the row Complete the Survey is not empty'; D9 lists test updates for its step (1) only
- 2026-12-14T08:32:31Z status=decision-pending owner=burndown by=cr note=owner decides: edit EMPTY_BONUSES with each fill before the code freeze, or keep only BI and Community Idea pinned empty
- 2026-12-14T15:17:40Z status=dropped by=unattended note=action_item:epic-8-retro-item-76-release-day-when-the-survey-article-and (decide: keep the pins; the release-day fill, the owner's work per U-165, edits EMPTY_BONUSES in the same commit)

### DW-267: In live weather any day can be damp, but the loader checks the humidity kind only on days with a humidity scene and the play-through plays recorded weather, so a season whose humidity scenes skip a day stops a live game's advance on a damp day
- source: spec-8-3-the-readme.md | severity: med | fix-risk: med | footprint: out-of-footprint
- evidence: Advance.cls:207 stops the advance; Installer.StepWeather stores live for local and demo; content/fixture-3day humidity scene is day-at-most 2 of 3 days; Rush Week covers every day
- 2026-12-14T08:32:31Z status=routed owner=9-1-a-second-season by=cr note=a loader check (or a guide rule) that humidity has a day-only scene on every day when the season can play live; Rush Week is safe
- 2026-12-14T15:37:18Z owner=11-1-a-second-season by=owner note=U-171: the second season moved from Story 9.1 to Epic 11, Story 11.1; its epics.md bullet moved with it
- 2026-12-15T03:53:57Z status=resolved-by:11-1-a-second-season by=adjudication note=Loader.CheckDays refuses a designed week (slip range) with a damp-air rule whose humidity scenes leave a day uncovered: one fault on season.json $.scenes naming the first such day; ContentLoader Windows cases (single, two-day, between, from day 2, no damp rule); guide check 10; scope D2 is veto U-176

### DW-268: The README's and the season page's 'raise a late truck and an expiring lot' days are pinned only as the days that are not damp; no test reads which days have a crossing lot
- source: spec-8-3-the-readme.md | severity: low | fix-risk: med | footprint: in-story
- evidence: tests/ci/repo.test.sh readme_rushweek and tests/ci/season-dataset.test.sh kinds_away_agree derive the dry days from the weather samples (lib.sh dry_damp_days); the kit's lots are not in the repository
- 2026-12-14T08:32:37Z status=wontfix-accepted owner=8-3-the-readme by=cr note=reopen_if=a season edit moves a day's crossing lot while repo.test.sh and season-dataset.test.sh stay green

### DW-269: The README's dashboard section tells a local install to sign in as ocurushviewer on a 127.0.0.1 port; a package install also runs profile local and shows the result screen's dashboard link but has no viewer
- source: spec-8-3-the-readme.md | severity: low | fix-risk: low | footprint: in-story
- evidence: Installer.StepConfig stores the dashboard link for profile local (package installs included); R8f in the IPM section gives the package install's sign-in
- 2026-12-14T08:32:37Z status=wontfix-accepted owner=8-3-the-readme by=cr note=reopen_if=a package-install reader reports the viewer sign-in failing from the result screen's dashboard link

### DW-270: The demo host misses every AD-17 limit at ce61f01: 2 vCPU install 262 s, advance 5.428, click 1.878, reset 3.238, live advance 5.484; 4 vCPU install 212 s, advance 4.287, click 1.218, reset 2.117, live advance 6.382; 0 of 3 gate runs pass on each
- source: spec-8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened.md | severity: high | fix-risk: med | footprint: out-of-footprint
- evidence: docs/handoff/platform-facts.md 8.2c section M2, M3; docs/handoff/host-timings/ce61f01-2vcpu.log and ce61f01-4vcpu.log; every slow click sync 1/1, lock rows 0; queue 1.5-2.0 s as on the hosted runner, call 1.0-2.7 s against 0.58-0.78 s hosted
- 2026-12-14T13:05:24Z status=decision-pending owner=burndown by=lead note=human=Contest Planner (demo host operator, U-136, U-139): choose a host whose cores meet AD-17 and re-run ci/host-timings.sh; a number past its limit gets no rerun-to-green, no raise, no exclusion
- 2026-12-14T15:17:40Z status=dropped by=unattended note=action_item:epic-8-retro-item-75-choose-a-demo-host-whose-cores-meet-ad-1 (human: the Contest Planner chooses the host and re-runs ci/host-timings.sh)
- 2026-12-14T15:19:34Z occurrence=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=lead note=host decided by the owner (s-4vcpu-8gb-amd, premium AMD); re-run at ce61f01 meets every gate limit, 3 of 3 gate runs pass (platform-facts M4); the remaining live three-scene advance over 4 s is DW-275; action item 75 can be closed by the owner through the inbox

### DW-271: On a slower CPU the advance's call grows 1.3-3x (1.017-2.653 s on the demo host against 0.579-0.777 s hosted) while the product's queue stays about 2 s; OcuRush's own share of the call on a slow CPU is not measured
- source: spec-8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened.md | severity: med | fix-risk: med | footprint: in-epic
- evidence: platform-facts.md 8.2c M2, M3 and Reading; hosted run 49251269085 slowest advances call .777/.579/.586, queue 1.911/1.997/1.999
- 2026-12-14T13:05:24Z status=routed owner=burndown by=lead note=measure where the advance call's time goes on a CPU-capped stack (docker --cpus, as 8.2b M1) and cut OcuRush's own share if measurable; no limit, pool, poll or queue changed; asked by the Contest Planner 2026-12-14
- 2026-12-14T13:30:44Z occurrence=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=cr note=SyncCubes now also runs LastCubeEventId and LockRows on advance phase 2 and reset step 4 (probe discarded); local 2-CPU: no growth; include in the measurement
- 2026-12-14T15:07:09Z owner=9-1-a-second-season by=burndown note=overflow: remainder 2 under cap 8, no entry with 2 occurrences, so no burn-down story; Epic 9's X.0 fix-or-close pass takes it (measure the advance call on a CPU-capped stack; no limit, pool, poll or queue changed)
- 2026-12-14T15:37:18Z owner=11-1-a-second-season by=owner note=U-171: the second season moved from Story 9.1 to Epic 11, Story 11.1; its epics.md bullet moved with it
- 2026-12-15T00:33:46Z owner=11-1b-the-advance-s-call-on-a-slower-cpu by=spec_gate note=moved with Story 11.1's split (lead ruling, decide); Declined DW-271 in spec-11-1
- 2026-12-15T02:41:00Z occurrence=11-1-a-second-season by=cr note=11.1 rush-week report (OCR_STACK_CPUS=2): advance max 2.404 s over the 2 s target, within the 4 s limit; slowest call 0.273 s, queue 1.995 s
- 2026-12-15T05:28:22Z status=resolved-by:11-1b-the-advance-s-call-on-a-slower-cpu by=adjudication note=measured on a CPU-capped stack (2 and 0.5 CPU): docs/handoff/platform-facts.md 'The advance's call on a slower CPU (measured, Story 11.1b)'; OcuRush's own share about 48 percent; no cut qualified (discarded work 0.008 s under the 0.02 s floor); candidate ledger-cube build recorded; 40 checks in tests/ci/platform-facts.test.sh

### DW-272: The doc comments of Turn.Join and Turn.Leave still say a join that finds the seat free is seated before the answer and a leave's handover runs before it; since D12 a busy turn skips the handover at once
- source: spec-8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened.md | severity: low | fix-risk: med | footprint: in-story
- evidence: Turn.cls:105-116; HandOver calls TurnLock.Take(0) (Turn.cls:333), so with the turn busy a join gets queued place 1 (Test.SeatHandover); the class doc and docs/api.md now say so; a comment edit changes the engine hash and both play-through reports
- 2026-12-14T13:30:44Z status=wontfix-accepted owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=cr note=reopen_if=src/OcuRush/Engine/Turn.cls changes for another reason (correct both docs in that change, which regenerates the reports anyway)

### DW-273: Cubes.LockRows repeats CheckEventRows's cube-event row loop (SELECT ID after a mark, %OpenId, skip an unfinished row, the LOCKERROR code test); the spec named LatestCubeBuild as its sibling, not CheckEventRows
- source: spec-8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened.md | severity: low | fix-risk: med | footprint: in-story
- evidence: Cubes.cls:122-148 and 160-173 (Rule 2: a weak stated reason); unifying them changes src/OcuRush outside Test, so both play-through reports would be regenerated
- 2026-12-14T13:30:44Z status=wontfix-accepted owner=8-2c-the-page-s-motion-and-the-public-demo-s-edges-are-hardened by=cr note=reopen_if=a third copy of the CubeEvent row loop or a change to how Cubes detects the lock error (unify the loops then)

### DW-274: An out-of-range config value falls back to its default without a word: the server should log one line naming the key, the value given and the default used (log only, no public text), so a deployment typo is visible
- source: inbox U-168 (owner via Contest Planner, 2026-12-14) | severity: low | fix-risk: low | footprint: in-epic
- evidence: U-168 answer #522: KEEP W1, W1b, W2, S1, S2 with one change; Config.Whole ranges from 8.2c (ce61f01) fall back silently
- 2026-12-14T15:05:53Z status=routed owner=burndown by=lead note=veto change U-168: engine change (src/OcuRush/Engine/Config.cls), so both content/*/playthrough.json reports are regenerated; no public text
- 2026-12-14T15:07:09Z owner=9-1-a-second-season by=burndown note=overflow (as DW-271); U-168's change: an out-of-range config value logs one line (key, value given, default used), log only; an engine change, so both play-through reports are regenerated
- 2026-12-14T15:34:12Z by=x0 note=Epic 8 retro R7 joins it: the ranges' lower bounds for QueueIdle and SeatIdleWaiting sit above the page's poll intervals (queued 5 s, seated 30 s); to Epic 9 X.0 (owner U-169: release work ahead of the season)
- 2026-12-14T15:34:31Z status=routed owner=9-0-epic-8-deferred-cleanup by=x0 note=moved from 9.1 to 9.0 (owner decision U-169: release work ahead of the season); its epics.md bullet moved with it
- 2026-12-14T19:30:09Z status=resolved-by:9-0-epic-8-deferred-cleanup by=adjudication note=Config.Whole config-default-used notice once per new bad value (marker set only when the row is written); bounds QueueIdle 15, seat idle 40/40 (Config.cls:107/113/119); SeatRule 27, EngineLog 16; demo-test section 7 live row

### DW-275: On the demo host's premium AMD cores every gate number meets AD-17 (3 of 3 gate runs pass), but the live three-scene advance is 4.086-4.724 s against the 4 s limit: its queue alone is 2.404-3.013 s at the product's one-analysis-per-second floor
- source: Contest Planner host run 2026-12-14 (docs/handoff/host-timings/ce61f01-4vcpu-amd.log) | severity: med | fix-risk: med | footprint: out-of-footprint
- evidence: platform-facts.md 8.2c M4 and Reading of M4; live trials call 1.058-1.215 s, queue 2.404-3.013 s, reraised 0, no engine-log row; hosted runner plays no live trial (nearest: Story 6.2c local three-kind day 2.79 s)
- 2026-12-14T15:19:34Z status=decision-pending owner=burndown by=lead note=human=Contest Planner (U-139 (1): a live three-kind day over 4 s on the demo host is a defect, to the Contest Planner with numbers); Planner's reading: the product's queue floor kept by U-139, not host size; no raise, no rerun, no host change pending
- 2026-12-14T15:19:44Z status=dropped by=unattended note=action_item:epic-8-retro-item-77-the-live-three-scene-advance-on-the-demo (human: the Contest Planner, U-139 (1))
- 2026-12-14T15:31:52Z by=owner note=U-169 (relay, owner's delegation): kept as a recorded defect at the product's queue floor (U-139); no raise, no rerun; action item 77 done

### DW-276: The proxy sample has no per-address limit on the game's own API routes (GET /state, POST /game, /day/advance, /scenes/*/choice); each takes the world lock in Seat.Gate (up to 10 s), so one address flooding /state can delay the seated player's turn
- source: epic-8-retro-2026-12-14.md R1 | severity: med | fix-risk: low | footprint: in-epic
- evidence: deploy/nginx-ocurush.conf location /ocurush/ (no limit_req); src/OcuRush/Engine/Seat.cls:124; ci/demo-test.sh:333-355 floods lots/next only
- 2026-12-14T15:34:12Z status=routed owner=burndown by=x0 note=owner decision U-169: release work, Epic 9 X.0; a limit generous enough for a seated page's real poll intervals, plus a /state flood check in demo-test.sh; the Contest Planner redeploys the sample
- 2026-12-14T15:34:31Z owner=9-0-epic-8-deferred-cleanup by=x0 note=Story 9.0 item
- 2026-12-14T19:30:09Z status=resolved-by:9-0-epic-8-deferred-cleanup by=adjudication note=nginx-ocurush.conf zone ocurush_api :41 (10 r/s, burst 20, 429, any case), location :89 after /seat and lots/next; demo-test section 10 floods (state 79 of 100 refused; choice applied 0.161 s); pace.spec.js; the Contest Planner redeploys the sample

### DW-277: ci/ipm-test.sh and ci/install-test.sh hard-code the Test folder while Installer.TESTONLY is the one definition; a rename would leave their checks passing while checking nothing
- source: epic-8-retro-2026-12-14.md R13 | severity: low | fix-risk: low | footprint: in-epic
- evidence: ci/ipm-test.sh:271,292; ci/install-test.sh:244,248,257; src/OcuRush/Install/Installer.cls:32-34
- 2026-12-14T15:34:12Z status=routed owner=burndown by=x0 note=Epic 9 X.0 (small)
- 2026-12-14T15:34:31Z owner=9-0-epic-8-deferred-cleanup by=x0 note=Story 9.0 item
- 2026-12-14T19:30:09Z status=resolved-by:9-0-epic-8-deferred-cleanup by=adjudication note=ci/install-test.sh and ci/ipm-test.sh read Installer.TESTONLY; pinned by tests/ci/package.test.sh (23, literal-folder copies fail)

### DW-278: Every reset's finish purges the engine log, but no timing covers a purge that deletes rows: the purge test times nothing and host-timings.sh runs on a fresh stack; a demo up more than 3 days is that case
- source: epic-8-retro-2026-12-14.md R4 | severity: low | fix-risk: low | footprint: in-epic
- evidence: src/OcuRush/Engine/Reset.cls:564-567; src/OcuRush/Test/EngineLog.cls:301-315; ci/host-timings.sh:17-21
- 2026-12-14T15:34:12Z status=routed owner=burndown by=x0 note=Epic 9 X.0: time a new game over a full aged log against AD-17's reset limit; no limit raised
- 2026-12-14T15:34:31Z owner=9-0-epic-8-deferred-cleanup by=x0 note=Story 9.0 item
- 2026-12-14T19:30:09Z status=resolved-by:9-0-epic-8-deferred-cleanup by=adjudication note=Test.EngineLog aged-log test (2 s limit); 2 CPUs: new game 0.244-0.249 s, handover 0.246-0.249 s, purge 0.038-0.040 s; platform-facts Story 9.0 section

### DW-279: Epic 8 retro lows accepted with reopen conditions: R2 proxy 120 s budget vs cube-lock retries; R5 Seat.Clear deletes without the world lock; R6 a failed rerun leaves Restart.Due 0; R8 web port read once; R9 IPM FileCopy may keep removed classes (inferred); R10 host-timings stack restarts with the demo override
- source: epic-8-retro-2026-12-14.md R2,R5,R6,R8,R9,R10 | severity: low | fix-risk: med | footprint: out-of-footprint
- evidence: see the retro's findings table for each source
- 2026-12-14T15:34:12Z status=wontfix-accepted owner=burndown by=x0 note=reopen_if=R2 a 504 or a request over 88 s in the proxy log; R5 a token survives a restart; R6 a failed package rerun is reported; R8 a port-change report; R9 a version after 0.1.0 removes a class; R10 a leftover ocr-host-timings stack after a host restart

### DW-280: README IPM caveats (owner-ruled words, U-170) understate the install and a rerun: the list omits roles, the stored credential and the kit rows; 'changes no setting' fails for a number changed by hand
- source: spec-9-0-epic-8-deferred-cleanup.md | severity: med | fix-risk: low | footprint: in-story
- evidence: Config.cls:156-163 StoreSeat (from Installer.cls:264-273 StepConfig) rewrites every number on a rerun; Installer.cls:278-281 rotates the service password; Security.cls makes roles
- 2026-12-14T19:24:24Z status=decision-pending owner=burndown by=cr note=human=owner rules the README caveat words (U-170; veto U-172 open); code lines in the 9.0 spec Review Findings
- 2026-12-14T19:29:53Z status=resolved-by:9-0-epic-8-deferred-cleanup by=adjudication note=veto U-173: README.md:105 and :107 corrected to the code (roles, stored credential, kit rows; a rerun puts the settings back and rotates the password); tests/ci/repo.test.sh pins and broken copy follow (99 passed)

### DW-281: Proxy sample: GET, HEAD, PUT and OPTIONS of /ocurush/api/seat, and pages under /ocurush/, reach the instance in no limit zone
- source: spec-9-0-epic-8-deferred-cleanup.md | severity: low | fix-risk: med | footprint: in-story
- evidence: deploy/nginx-ocurush.conf: the seat location matches first and its map keys only POST and DELETE; GET /seat answers NotFound (no world lock)
- 2026-12-14T19:24:24Z status=wontfix-accepted owner=9-0-epic-8-deferred-cleanup by=cr note=reopen_if=a flood of GET /ocurush/api/seat or of /ocurush/ pages via the sample delays a seated click past 1 s

### DW-282: No test makes Log.Notice fail with an error, so Config.Whole's 'failed save leaves the marker unset' branch is unpinned
- source: spec-9-0-epic-8-deferred-cleanup.md | severity: low | fix-risk: med | footprint: in-story
- evidence: Config.cls:91 guard; removing $$$ISOK(tSC) turns no test red; only the full-log half is pinned (EngineLog TestAConfigFallbackTheFullLogRefusedIsLoggedByALaterRead)
- 2026-12-14T19:24:29Z status=wontfix-accepted owner=9-0-epic-8-deferred-cleanup by=cr note=reopen_if=an engine-log save fails with an error status on any stack, or Log gains a failure switch for tests

### DW-283: Seat.Status's 'takes no lock, writes nothing' and Api.Game.Health's 'with no write' docs are stale: through Config.Whole they now try a log row and a marker
- source: spec-9-0-epic-8-deferred-cleanup.md | severity: low | fix-risk: med | footprint: out-of-footprint
- evidence: Seat.cls:345-348 reads Config.QueueIdle; the health route runs as OcuRushPlayer (%DB_SC:R, Security.cls:19) so the write fails
- 2026-12-14T19:24:30Z status=wontfix-accepted owner=9-0-epic-8-deferred-cleanup by=cr note=reopen_if=next change under src/OcuRush outside Test/, or Protect audit events from /health while a value is bad

### DW-284: Config.Whole's check-then-write is unlocked: privileged readers outside the world lock (lots route, gateway jobs) can each log one new bad value
- source: spec-9-0-epic-8-deferred-cleanup.md | severity: low | fix-risk: med | footprint: in-story
- evidence: Lots.cls:97 PublicCallCap and Gateway.cls:118 WebPort read Config outside the world lock; Config.cls:89-91 has no lock
- 2026-12-14T19:24:35Z status=by-design owner=9-0-epic-8-deferred-cleanup by=cr note=spec Decided in-stage accepts a duplicate row per simultaneous read; its 'Gate reads one at a time' premise misses these

### DW-285: Config.Whole sets the marker on Notice OK and Full() 0, not on a saved row: a log-full row under the cap would log one row per read
- source: spec-9-0-epic-8-deferred-cleanup.md | severity: low | fix-risk: med | footprint: in-story
- evidence: Config.cls:91; Log.Full is 1 while a log-full row exists, which only Purge removes (Log.cls Purge)
- 2026-12-14T19:24:35Z status=wontfix-theoretical owner=9-0-epic-8-deferred-cleanup by=cr note=real if anything but Log.Purge deletes engine-log rows on a live instance, or Purge's log-full delete fails

### DW-286: A refused GET /state read (429 or error) re-enables an accepted action's control before the game answers; release it only on an ok or nogame read
- source: _bmad-output/implementation-artifacts/epic-9-retro-2026-12-14.md#F2 | severity: low | fix-risk: low | footprint: in-epic
- evidence: Epic 9 retro F2 (re-checked at source by the Epic 9 lead); epic-9-retro item 79
- 2026-12-14T22:38:14Z status=routed owner=11-0-epic-9-deferred-cleanup by=x0 note=owner decision U-174: next epic's X.0; Story 11.0 AC
- 2026-12-15T00:23:40Z status=resolved-by:11-0-epic-9-deferred-cleanup by=adjudication note=web/js/main.js readOnce releases only on ok|nogame; phases.spec.js 7 'an accepted' cases (429, 500, reads that keep failing, nogame, Give up + rejoin, Next day, choice); smoke 232 browser + 37 contract pass

### DW-287: The proxy sample's per-address arithmetic holds only up to a queue of 30 behind one address; a deployment with queueCap above 30 could see queued seats refused
- source: _bmad-output/implementation-artifacts/epic-9-retro-2026-12-14.md#F3 | severity: low | fix-risk: low | footprint: in-epic
- evidence: Epic 9 retro F3; epic-9-retro item 80; the default and the demo profile keep queueCap at or below 30
- 2026-12-14T22:38:14Z status=wontfix-accepted owner=11-0-epic-9-deferred-cleanup by=x0 note=reopen_if=a deployment stores queueCap above 30 (owner decision U-174: low, deferred as proposed)

### DW-288: At 0.5 CPU the reset's maximum is over its 2 s limit (2.89 s unprobed, 2.964 and 2.523 s probed on the Epic 11 tree); Story 8.2b M1 read 1.705 s at that cap
- source: spec-11-1b-the-advance-s-call-on-a-slower-cpu.md | severity: med | fix-risk: high | footprint: out-of-footprint
- evidence: 11.1b measurement; lead comparison on the epic's base 613c10f at 0.5 CPU, same machine: reset 2.616 s (advance 5.775 s, click 11.017 s in that run), so not an Epic 11 regression; 2-CPU and hosted gates pass
- 2026-12-15T04:53:04Z status=escalated owner=burndown by=harvest note=for the decision sheet and the Contest Planner (a timing red stays a ledgered defect; nothing rerun, raised or excluded); cause unknown (machine load at the cap, or an older change since 8.2b)
- 2026-12-15T05:19:35Z status=escalated owner=burndown by=cr note=cr caveat: the base 613c10f run was disturbed (click 11.017 s, advance 5.775 s), so not-a-regression is unproven
- 2026-12-15T05:34:06Z occurrence=11-1b-the-advance-s-call-on-a-slower-cpu by=lead note=second comparison at 0.5 CPU, same machine, back to back, unprobed Rush Week gate: base 613c10f reset 2.389 s (advance 3.71, click 7.912); epic head e043b12 reset 4.189 s (advance 5.099, click 1.911). Base runs: reset 2.616, 2.389; epic-tree runs: 2.89, 2.964, 2.523, 4.189. Both trees fail at this cap and the cap is noisy here; the epic tree's resets read higher, so an Epic 11 share is NOT ruled out (inconclusive). 2-CPU (reset 0.482 s) and hosted gates pass.
- 2026-12-15T05:34:20Z occurrence=11-1b-the-advance-s-call-on-a-slower-cpu by=lead note=(inference) Epic 11's engine changes since 613c10f are Loader (load only), Figures/ExpiringKpi (KPI query only), Config VERSION, and Lots.Good computing its date limit per lot through IsGood (two date conversions per lot, about 120 lots: well under a millisecond); none is on the reset's path, so the reset spread at 0.5 CPU is more likely the cap's noise on this machine than Epic 11; not measured per step
- 2026-12-15T12:01:12Z status=decision-pending owner=burndown by=unattended note=inbox=U-186
- 2026-12-15T14:02:59Z status=wontfix-accepted owner=burndown by=owner note=U-186 accepted for the contest: AD-17 limits are judged at the 2-CPU gate, the hosted amd64 runner (reset 0.482 s and 0.735 s, both pass) and the 4-vCPU demo host; 0.5 CPU is a stress measurement, not a supported host; no raise, no exclusion. reopen_if=post-contest performance work starts, or a supported host below 2 CPU (first candidate: the ledger cube build, 0.080 s)

### DW-289: Gingerbread Week reuses ten of Rush Week's stakes, recommendation and overnight lines word for word, where the spec asks for new holiday text
- source: spec-11-1c-a-second-season.md | severity: low | fix-risk: med | footprint: in-story
- evidence: content/gingerbread-week/scenes: 34 of 63 distinct strings equal Rush Week's (13 labels and 11 outcomes, the reused verb patterns; 5 stakes, 3 recommendations, 2 overnight lines); every situation is new
- 2026-12-15T09:02:45Z status=wontfix-accepted owner=11-1c-a-second-season by=cr note=reopen_if=the lead's R3 veto of the scene text asks for new wording of the shared stakes, recommendation or overnight lines

### DW-290: GingerbreadWeek repeats RushWeek's activation hooks, timing parameters and properties instead of sharing a season test base
- source: spec-11-1c-a-second-season.md | severity: low | fix-risk: med | footprint: in-story
- evidence: src/OcuRush/Test/GingerbreadWeek.cls:10-48 repeats src/OcuRush/Test/RushWeek.cls:10-48 (about 30 lines); spec D6: a RushWeek subclass would inherit Rush Week's pins, a shared base rewrites a passing class
- 2026-12-15T09:02:45Z status=wontfix-accepted owner=11-1c-a-second-season by=cr note=reopen_if=a third season's instance test copies OnBeforeAllTests/OnAfterAllTests again (Rule 2: extract a shared base then)

### DW-291: No automated test chooses a season other than fixture-3day with ci/content-reload.sh and reads it back from GET /ocurush/api/state; 11.1c row 7 was a run by hand
- source: spec-11-1c-a-second-season.md | severity: low | fix-risk: med | footprint: out-of-footprint
- evidence: tests/contract/reload.spec.js reloads fixture-3day only; GingerbreadWeek activates through ActivateSeason; row 7 ran once with docker compose -p ocr-11-1c-gw
- 2026-12-15T09:02:45Z status=wontfix-accepted owner=11-1c-a-second-season by=cr note=reopen_if=ci/content-reload.sh or Installer.ReloadSeason changes while reload.spec.js still reloads only fixture-3day

### DW-292: OcuRush.Content.Design slipsPerDayMin doc comment omits that a slip range plus the humidity rule needs a day-only humidity scene every day
- source: spec-11-1d-the-season-writer-s-guide.md | severity: low | fix-risk: low | footprint: in-footprint
- evidence: src/OcuRush/Content/Design.cls slipsPerDayMin comment; Loader.CheckDays tDesigned; guide row fixed by 11.1d (D12)
- 2026-12-15T10:17:50Z status=wontfix-accepted owner=11-1d-the-season-writer-s-guide by=spec_gate note=reopen_if=the next src/OcuRush change that regenerates the three reports (fix the comment then)
- 2026-12-15T10:50:00Z occurrence=11-1d-the-season-writer-s-guide by=harvest note=implement review deferred the same Design.cls:36 comment gap

### DW-293: Hosted amd64 rush-week click 1.211 s past its 1 s limit at ed2b91b (g3 d3 supplier-wednesday: read 0.646, close 0.599 s)
- source: spec-11-1d-the-season-writer-s-guide.md | severity: high | fix-risk: med | footprint: out-of-footprint
- evidence: run 49532860827: clickToApplied max 1.211 s (sent .061 facts .113 read .646 close .599 state .047), next 0.411; advance 2.745 s, reset 0.735 s; same engine green at 7660ad2 run 49515189156
- 2026-12-15T11:53:43Z status=escalated owner=burndown by=lead note=U-136: hosted click red is a defect; no rerun, raise or exclusion without the Planner; 11.1d changed docs/tests only
- 2026-12-15T12:01:12Z status=decision-pending owner=burndown by=unattended note=inbox=U-187
- 2026-12-15T14:02:59Z status=wontfix-accepted owner=burndown by=owner note=U-187 ruled a hosted latency spike (read 0.646 s + close 0.599 s in the product; 11.1d changed only docs/content-guide.md and its shell test; engine green hosted at four earlier heads); no rerun of ed2b91b (U-136). reopen_if=the release's amd64 run on main is red on any limit (goes to the Planner, no waiver)

### DW-294: fixture-3day can stop an advance in live weather: no slip range, so 11.1's humidity-coverage check does not hold it; its only humidity scene is day-at-most 2 of 3 days
- source: epic-11-retro-2026-12-15.md | severity: med | fix-risk: low | footprint: in-footprint
- evidence: spec-11-1-a-second-season.md:262 residual; content/fixture-3day humidity scene day-at-most 2; Loader.CheckDays tDesigned needs both slip ends and the humidity rule
- 2026-12-15T12:01:00Z status=wontfix-accepted owner=11-1-a-second-season by=retro note=reopen_if=a profile plays fixture-3day with live weather (today only the test profile, recorded samples)
