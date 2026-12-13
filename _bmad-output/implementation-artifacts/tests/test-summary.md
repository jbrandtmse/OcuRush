# Test Automation Summary: Story 8.2

## Generated Tests

### Unit tests (%UnitTest, real stack)
- [x] `OcuRush.Test.EngineLog.TestANewGamePurgesTheRowsOlderThanTheKeptDays` - a log at its cap with a marker: a new game removes the rows older than the kept days and the marker, keeps the row inside the kept days, `logFull` reads false and a row is written again
- [x] `OcuRush.Test.Restart.TestTheDutyPurgesTheLogRowsOlderThanTheKeptDays` - the start duty removes the row five days old and keeps the row one day old

## Coverage
- Gaps found by mutation and closed: the purge at a new game's finish and the purge step of `Restart.Run` each went green when removed (only the demo suite pinned the second). Both are red now.
- 29 mutations shown red and restored byte-identical across the ACs (recorded in the spec's `## Verification`). One survived by design: removing only the re-arm line of `Weather.Ahead` leaves the demo suite green (a new row is made instead); the unit test pins it.
- The browser suite sees a CSP violation: a tightened header turns `phases.spec.js` red, and with the header check removed, an `img-src 'none'` header turns the violation counter to 1.
- Declared unit total: 800.

## Run
- Unit suite: 798 of 798 on a fresh stack (97 classes, five calls), then `EngineLog` 14 of 14 and `Restart` 6 of 6; hermeticity on a fresh stack, `SeatRule SeatHandover EngineLog Restart Reset`, 84 of 84 forward and in reverse.
- `ci/demo-test.sh` `elapsed=140`; `ci/e2e.sh contract` 37 passed; `ci/gate.sh shell`, `paths` and `content` pass; Rush Week gate on `local` with 2 CPUs: 1.995 s, 0.302 s, 0.479 s.
- DW-239 through the final proxy sample: `POST /game` maximum 23.77 s, `DELETE /seat` maximum 23.70 s (3 trials each).
