# Test Automation Summary: Story 2.0

## Generated Tests

### Unit tests (%UnitTest, `OcuRush.Test.ProductMemberMap`)
- [x] `TestEveryMovedMemberLivesInItsConcernClass` - each of the 45 moved methods and 12 moved parameters is defined by the concern class the Code Map names (AC 1)
- [x] `TestTheConcernClassesExtendTheClassesTheCodeMapNames` - five concern classes extend `Gateway`, `ServiceUser` extends `Security` (AC 1)

## Coverage
- AC 1: pinned by `Test.Gateway:TestTheGatewayKeepsOnlyItsOwnMembers` (the gateway's 13 and 9, no name twice) and now by `ProductMemberMap` (where each moved member went). Mutations: two, both red then reverted.
- AC 2, AC 3, AC 5: already pinned with mutation lines by the implement stage (Boundary fixtures, doubles and callers, subclass credential read).
- AC 4: a before/after comparison of install output and call-log rows; no standing test can hold it, and the implement stage recorded the diffs.
- The spec has no I/O and edge-case matrix section.

## Run
- `OcuRush.Test.ProductMemberMap` 2 of 2 on `ocr-2-0-qa-dev` (removed afterwards).
