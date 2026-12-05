# Test Automation Summary: Story 2.6b

## Generated Tests

### Unit tests (%UnitTest, `OcuRush.Test.SceneResponse`, real HTTP plus the real production)
- [x] `TestARefusedApplyLeavesTheSceneReadyAndReportsNothing` - the game is `resetting`, so `Apply` refuses; the scene stays `ready`, the decision `pending`, the lot and ledger unchanged, the issue not `closed`, no error response
- [x] `TestAnErroringApplyLeavesTheSceneReadyAndReportsNothing` - a letter that is not the decision's; same state, no report, and the error is returned (an error response is counted)
- [x] `TestAnApplyThatFailsPartWayWritesNothingAndReportsNothing` - the second ledger line collides with a staged uid after the lot and first line were written; all rolled back, no report, error returned

## Coverage
- DW-84 closed: `SceneProcess.OnResponse` over a refused and over an erroring `Apply`. The tests run the real host in the production's job and complete the task with `Product.Issues.CompleteWorkflow`; no host object is made in the test process.
- Mutations (4, each red then reverted): report whatever `Apply` applied; ignore `Apply`'s error and report; swallow the error; `Carry` commits instead of rolling back.
- AC 1 to AC 7 and every matrix row were already pinned (`ChoiceApplied`, `Choice`, `ChoiceRule`, `StateRule`, `EffectRule`, static classes); the next-day AC is pinned over the product's data API (lot 902 on day 2, day-1 ledger line). Nothing else added.

## Run
- `OcuRush.Test.SceneResponse` 3 of 3 on `ocr-2-6b-qa` (removed afterwards), also in reverse method order; `Boundary` 14, `ChoiceApplied` 4, `tests/ci/repo.test.sh` and `tests/ci/unit-test.test.sh` pass.
