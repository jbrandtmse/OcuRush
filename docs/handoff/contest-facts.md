# The contest: facts for OcuRush

Written 2026-12-03 by the Contest Planner from the announcement, the contest page and the staff's answers in the announcement's comments.

## The contest

- InterSystems Programming Contest: Holiday Rush Supply Chain (contest 50 on Open Exchange).
- Announcement: https://community.intersystems.com/post/intersystems-programming-contest-holiday-rush-supply-chain
- Contest page: https://openexchange.intersystems.com/contest/50
- Coding and registration: Monday December 7 to Sunday December 20, 2026, 11:59 pm ET (8:59 pm Pacific). No code changes after that. Voting: December 21 to 27.
- Work before December 7 is allowed (the terms do not forbid it, and staff said so in the previous contest).
- Up to three entries per developer, "all of which will be considered by the experts".
- Prizes: experts $4,000 / $3,000 / $1,500 / $500 / $300 and $100 for 6th to 10th; community $600 / $400 / $100.

## What an entry must be

- **The platform:** the image `containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3` (Supply Chain Orchestrator Community Edition). It pulls with no login.
- **The scenario:** Sam is the warehouse manager at CrunchCo Distribution, which buys parts (cookies, candy canes, chocolates, nuts) from suppliers, stores them in one warehouse, packs them into holiday gift baskets and ships the baskets to stores. Three problems keep coming back: **late suppliers, expiring stock, and humidity** (damp weather makes candy canes sticky and soft goods such as cookies go stale).
- **The mission line** (changed on December 1): build a tool that helps Sam get more out of the data and "addresses all the problems above. You can also implement additional dashboards, alerts, and other measures to address other issues that may arise." Staff: "Yes, the idea is to resolve all three original problems."
- **The judges' main question:** "would Sam use this on a Monday morning in December?"
- **Criteria:** Complexity, Clarity of Instructions, Developer Experience, Applicability, Usability.
- "An application or library must be fully functional."

## The four tasks, as written

1. **Supplier Performance KPI:** "Sam knows which suppliers deliver late, and how often." Features: Analytics Cube, Business KPI. Build "a KPI for on-time delivery by supplier, using purchase orders and supply shipments".
2. **Next-Expiring Lot API:** "The warehouse team always packs the oldest good stock first." Features: SCO inventory data, IRIS REST API. Build "an API that takes an item and returns the in-stock lot that expires next, skipping expired lots or lots expiring too soon to ship (i.e. within the next 3 weeks)".
3. **Humidity Alerts:** "Sam hears about damp weather before the candy canes get sticky." Features: Data Integration, Business KPI, Issue Management. Build: "ingest humidity data for the warehouse location from a weather source, and create an issue when humidity is high".
4. **Warehouse Dashboard:** "Sam sees the state of the warehouse on one screen." Features: Analytics Cube, Business KPI, Dashboard. Build "a dashboard with the KPIs you think Sam cares about most, such as % expiring inventory, # of late sales orders, total revenue by product, and the above functionality".

## The data

- The kit: https://github.com/isc-chlangle/sc-developer-contest-setup, pinned at commit `90f15b90705043aab2cd79092db925acc3604a62`. Seventeen CSV files in `dataset/`.
- The data is "a snapshot of CrunchCo's data as of Friday, December 11, 2026". It covers November 20, 2026 through January 31, 2027: everything up to December 11 has happened; after that there are open orders and the demand forecast. Staff confirmed December 11 is "today".
- Staff asked that the setup script fetch the dataset from the kit and load it, and that the CSV files stay out of the entry's repository. Fetching from the kit's GitHub repository at a pinned commit is fine ("Yes, it's fine.").
- Weather: "No preference, but it should be an external data source to IRIS. If you want to create a container that spoofs it, that's fine."

## How judges run an entry

- "Ready to run from a clean clone in a fresh container." Setup steps and the data load go in the setup script; anything manual is documented so the README alone gets it running.
- The reviewer's operating system varies: state platform requirements in the README, and highlight any step that needs `sudo`.
- README: a TL;DR at the top, the same on GitHub and the Open Exchange listing; a video demo or a description of how the application works; a mandatory bonus table for bonus claims.

## Bonuses (29 points; the detailed definitions are not published yet)

Community idea 4; Build Your Own Dataset 3 (a new dataset or an extension of the supplied one); Business Intelligence Visualization 3; Embedded Python 3; Video 3; Find a bug in the product 2, a second one 1; Docker 2; IPM package 2; Online demo 2; First article 2; Second article 1; Survey 1.

## What the previous contest's jury rewarded

- A short, clear path: a judge sees it working in five minutes (install, the top of the README, a demo with a short script).
- The contest's theme done with the product's own features.
- Visible honesty about what is measured and what is not.
- Depth of code that a judge cannot see counted for little. Bonus totals did not predict judges' points.
