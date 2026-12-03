# Test Automation Summary: Story 2.1

## Generated Tests

### Unit tests (%UnitTest, `OcuRush.Test.ContentLoader`)
- [x] `TestAnUnexpectedErrorBecomesAFaultNeverAThrow` - a scene id of 40000 characters makes the walk throw `<SUBSCRIPT>`; `Load` returns an error status, no season object, and one fault at the season file, path `$`, without the `ERROR #n:` prefix (review patch P3)
- [x] `TestNonObjectConditionsAreSkippedByTheSemanticChecks` - `on.when` entries that are a string, an array, a number and null are one shape fault each and add nothing from the day-window and catch-all checks (review patch P4)

## Coverage
- AC 1, AC 2, AC 3, AC 4 and the five matrix rows were already pinned (`ContentLoader`, `ContentVocabulary`, `ContentReaders`) with mutation lines in the spec's `## Verification`.
- P3 and P4 had no pinning test; both now have one. Mutations: two, each red then reverted (`Try`/`Catch` removed; `DayBound` object guards removed). One equivalent mutant is recorded in the spec.
- Not added: the `playthrough.json` and dot-name exemptions, a non-JSON file in `scenes/`, a missing or non-array `art-ids.json`, and season-wide option id uniqueness across scenes have no planted case. They are not matrix rows or ACs.

## Run
- `OcuRush.Test.ContentLoader` 7 of 7 on `ocr-2-1-qa` (removed afterwards); the gate `unit` run follows.
