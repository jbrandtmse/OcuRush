# OcuRush: handoff to the planning sessions

From the Contest Planner, 2026-12-03. This is the input for the architecture and for the epics. Read it with `contest-facts.md` (the contest's rules), `platform-facts.md` (what the product does) and `spike-findings.md` (what was measured) in this folder.

Planning is short on purpose: this handoff, a brief architecture, then the epics. There is no long requirements document and no screen-by-screen design document. The look is set by a one-page art direction.

## 1. What OcuRush is

An adventure game for a browser, built on InterSystems Supply Chain Orchestrator. The player takes over CrunchCo's gift-basket warehouse for the holiday rush and plays it day by day. Each game day the product raises that day's events from the season's data and from live weather: a supplier's truck that is late, stock about to pass its ship-by date, damp air on its way. Each event is a scene with an illustration, a short text and two or three choices. The choice is written back to the product, so the next day is different because of it. At the end of the season the player sees how they did, in figures the product computed.

The product is not a prop. Every scene is one of the product's own issues, raised by one of its own KPIs, and the player's choice goes through the product's own workflow.

**The line that answers the judges' question:** "Play the week before you work it." Sam's seasonal hires and new shift leads play the week on real data in ten minutes and learn the three rules that matter: which suppliers to trust, oldest good stock first, and what damp weather does to soft goods. Sam plays the coming week to see which choices hold up.

## 2. Decisions already made by the owner

- The name is OcuRush. The repository is private until its release.
- The form is an adventure played day by day. The season, "Rush Week", is five game days, Monday, December 14 to Friday, December 18, 2026 (decided December 3). It plays on a designed season dataset built by a seeded generator in the kit's CSV format, which the product's loader loads unchanged; the same dataset is the entry's own dataset. The number of days is content, not code, so days 4 and 5 can be cut late.
- The game has a holiday theme and graphics. This is part of the product, not an extra.
- The audience is both: seasonal hires and new shift leads, and Sam.
- No AI model in the product.
- The game is original: nothing taken from an existing game.
- The online demo runs on its own server. It is single-seat: one player at a time, a short queue, an idle timeout. No multiplayer (decided December 3).
- The game resets between players: every player starts from a clean day 1, and nothing of a previous game carries over. A local install does the same on "New game". No leaderboard or other state is kept across players (decided December 3).
- Code freezes on Sunday, December 20, 2026, at 8:59 pm Pacific.

## 3. What the contest requires, and where it lives in the game

All three problems must be addressed: late suppliers, expiring stock, humidity. The four tasks are built with the product's features and are used by the game:

| Task | In the game |
| --- | --- |
| 1. Supplier on-time KPI (cube, KPI) | The supplier's record in every late-truck scene; it changes as the season is played |
| 2. Next-expiring-lot API (inventory data, REST) | The answer behind every "which lot do we pack" choice; picking against it costs stock. Also a documented call a judge can run |
| 3. Humidity issue from a weather source (data integration, KPI, issue) | The damp-weather scenes: a live forecast shown with its real time, and a recorded sample for offline play |
| 4. Warehouse dashboard (cube, KPI, dashboard) | The end-of-day board and the end-of-season result, as an IRIS BI dashboard |

Also required: one command from a clean clone on the required image; the setup script fetches the data from the kit at its pinned commit and loads it; a README with a TL;DR and a bonus table.

## 4. The two halves of the build

- **The engine** is code: install, load the data, advance a day, raise the day's events through the product, apply a choice, keep score, reset. It is built by epics and stories, with tests.
- **The content** is data files: scenes, choices, effects, text and the names of illustrations. It is written in live sessions with the owner playing. An automated play-through of the whole season runs before any content change is saved, so content can never break the engine.

The architecture must make this split real: one schema for content, one loader that checks it, one play-through test that runs every scene and choice.

## 5. The starting architecture, from the spike

`spike-findings.md` has the measurements. In short, one game day works end to end on the product's own features:

- Advancing a day writes that day's records into the product's tables, plus one event record in a custom data object.
- A cube over the event records and an issue-raising KPI make the product raise one issue per event. The product's own task steps are called on demand, so a day takes one to two seconds, not a minute.
- A business process in the product's production writes the scene (situation, stakes, recommendation, options) into the issue's analysis records and waits on a workflow task.
- The player's choice completes the workflow. The process carries the choice out on the product's data and records it in a ledger, which the score is computed from.
- A reset returns the instance to day 1 in well under a second.
- The page and its REST class are served by the instance, so the entry is one container.

Questions the architecture must settle:

1. **Documented calls first.** The spike called the product's API implementation classes in-process. Use the documented REST API wherever it does the job in acceptable time, and say where it does not.
2. **The five-second decision.** Completing an issue's workflow takes five seconds inside the product, every time. Decide what the player sees during it, and whether a choice can be accepted on the page at once and confirmed behind it.
3. **A season where every problem bites.** On the supplied data, a late truck does not hurt in the first days, because plenty of stock arrives; expiry is where the money is. The season needs designed data. The same data can be the entry's own dataset (a contest bonus), built by a generator and loaded beside or instead of the supplied one. **Settled December 3 by the owner:** a five-day designed season from a seeded generator in the kit's CSV format, loaded by the product's loader; it is the entry's own dataset.
4. **Replays and the product's one-issue rule.** The product raises one issue per KPI and record, once. Every event is a new record, and "new game" is a real reset.
5. **More than one player.** An instance holds one data set, and the license allows eight users at once. Decide what the online demo does when several people play: one shared world, a queue, or play in the browser with results written back. **Settled December 3 by the owner:** single seat with a short queue and an idle timeout, a reset between players, no multiplayer.
6. **Where tests and installs run.** Not on a dev slot (Rule 21): on throwaway stacks the build starts and removes itself.
7. **"What is real here."** Every scene can show the product's issue, the KPI that raised it and the figures behind the choice. The last contest's jury rewarded visible honesty.

## 6. The look

- A holiday and winter theme, in the contest's own words ("Holiday Rush"): the warehouse in December, snow, lights, and the products in the data (candy canes, gingerbread cookies, chocolate Santas, gift baskets).
- Original vector art drawn in code. Every asset that is not written here is listed with its source and license, and only licenses the run policy allows are used.
- Motion respects the visitor's reduced-motion setting. Every illustration has a text equivalent: the game plays without the pictures.
- The style is the owner's choice. A one-page art direction (palette, type, illustration style, motion rules, the list of scenes and items to draw) is written before the page is built.

## 7. Build order, which is also the cut line

Cuts come from the end.

1. Install with one command; data fetched, loaded and checked; reset to day 1.
2. The day engine on the product: advance, events, a choice written back, the next day changed by it.
3. The three event kinds, each on its contest task: late supplier, expiring stock, humidity with the live forecast.
4. The page with the holiday theme: scenes, choices, the day's board, the end-of-season result. The theme's frame, palette and snow come first; the number of illustrated scenes is what flexes.
5. The content schema, loader, checks and the automated play-through.
6. The season: the generator for the designed five-day dataset, then the season's content.
7. The dashboard as IRIS BI; the "what is real here" view.
8. README, IPM package, the single-seat online demo.
9. If time allows: a second season from the same generator.

## 8. Dates

| When | What |
| --- | --- |
| By Tue Dec 8 | One game day plays end to end in the real code; content sessions start |
| By Sun Dec 13 | The engine is complete; the season is playable start to finish |
| Wed Dec 16 | IPM, demo and README done |
| Thu Dec 17 | Content freeze |
| Dec 18 to 19 | Install rehearsal from a clean clone, on a second machine |
| Sun Dec 20, 8:59 pm Pacific | Code freeze |

## 9. Bonuses to aim for

The detailed definitions are not published yet. Aim for: Docker, IPM, online demo, Embedded Python (the weather fetch), Business Intelligence (the dashboard), video, two articles, the survey. The entry's own dataset if item 6 is built with a generator. A community idea and product bug reports only if something real fits.

## 10. Public text

Every committed file will be public.

- The owner is "the owner", with they/them. No employer is named.
- No other contest entry or entrant is named.
- Plain US English.
- InterSystems reference source is never pasted: cite a class and method by name.
- No file describes how an account that ships with the image can be taken over.
