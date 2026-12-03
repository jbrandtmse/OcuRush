# Test Automation Summary: Story 1.3

## Generated Tests

### Unit tests (%UnitTest, `OcuRush.Test.ServiceUser`)
- [x] `TestAnUnreadableCredentialIsNotAnAnswerOfNotFound` - `Gateway.SecretIn` says -1 (not 0) when the credential cannot be read; `LogHoldsPassword` passes the -1 on
- [x] `TestAWordAcrossABlockBoundaryIsFound` - the block carry in `LogHoldsPassword` finds a word split by a block boundary

### Test doubles (no tests of their own)
- [x] `src/OcuRush/Test/GatewayNoCredential.cls`
- [x] `src/OcuRush/Test/NeedleSearch.cls`

## Coverage
- Every matrix row and AC of Story 1.3 has a pinning test with a recorded mutation; the two gaps the implement stage named are closed.
- Real-runtime evidence already present: `Test.Gateway` (real HTTP to the product API), `Test.ServiceUser` (unauthenticated probe request), `ci/install-test.sh` (Docker build and second run).
- Open: `Rest` under the player role writing `CallLog` (deferred, unverified).

## Run
- `OcuRush.Test.ServiceUser` 11 of 11 and `OcuRush.Test.Boundary` 6 of 6 on `ocr-1-3-qa`; `ci/gate.sh unit` PASS.
