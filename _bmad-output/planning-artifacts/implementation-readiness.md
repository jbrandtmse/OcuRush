# Implementation readiness: OcuRush, epics 1 to 9

Date: 2026-12-03. Run: the readiness gate of headless sprint planning at the launch of `/epic-cycle 1-9 --unattended`.

**Verdict: CONCERNS.** The plan can be built, but 15 decisions are not recorded yet. Each concern is a ledger entry routed to the story it first affects, and that story's block in `epics.md` has a matching `DW-n` acceptance bullet. The story's plan stage must address or decline each one.

| DW | Severity | First affects | Concern |
|---|---|---|---|
| DW-1 | high | 2.4 | No artifact records what an advance does to the world: the tables written, delivery to stock, packing need, order fulfilment, a late sales order. |
| DW-2 | high | 2.2 (and 2.3) | The day-0 test and the reset fingerprint read the task-1 KPI and the next-expiring lot, which exist only from 3.1 and 3.2 (a forward dependency). |
| DW-3 | high | 3.3 | The weather call's place relative to phase 1 and the advance lock is not recorded. |
| DW-4 | med | 1.4 | HumidityReading's record shape decides whether the humidity KPI raises one issue per reading or one per day. The object is create-only. |
| DW-5 | med | 1.4 | RushLedger's and HumidityReading's attributes are not listed, though both objects are create-only. |
| DW-6 | med | 1.2 | 1.2 and 1.5 run the README's commands, but no Epic 1 story writes a README. |
| DW-7 | med | 2.2 | Not recorded: whether the product's loader replaces, appends or upserts on a second load of every kit row. |
| DW-8 | med | 3.1 | Late trucks have two sources (the season design and the KPI threshold), with no rule between them. |
| DW-9 | med | 2.4 | Not recorded: what the first advance does with the weekend between day 0 and day 1, or the fixture season's dates. |
| DW-10 | med | 2.6 | AD-3's 15-second pending-to-failed rule and the re-choice semantics are in no story. |
| DW-11 | low | 1.4 | No story enables IRIS BI for `/csp/sc` (AD-15 step 2). |
| DW-12 | low | 2.2 | The spine's Deferred item on which kit rows the generator keeps is settled by AD-4 but not marked resolved. |
| DW-13 | low | 1.2 | platform-facts says the CSV headers need mapping; the handoff and the spine say the loader takes them unchanged. |
| DW-14 | low | 2.6 | 2.6's 0.5-second bound for `applied` differs from AD-17's 2-second test bound. |
| DW-15 | low | 4.1 | No story tests tablet use (UX-DR7). |

Also noted: `epics.md` has 32 stories.
