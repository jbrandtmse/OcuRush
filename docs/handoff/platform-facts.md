# The platform: facts for OcuRush

Written 2026-12-03 by the Contest Planner, from tests on the contest image and from the public bug tracker. Each fact is a starting point: confirm it on your slot before you build on it. `spike-findings.md` beside this file has what the spike measured.

- The product's documentation: https://docs.intersystems.com/supplychain20261/csp/docbook/ (the data API is under `framework-api/scdata.html`; its base path on an instance is `/api/SC/scdata/v1`).
- The public bug tracker: https://github.com/intersystems-community/sco-bug-reports (11 reports as of December 2).
- The reference source and how to search it: `CLAUDE.md`.

## The instance

- IRIS 2026.1 (Build 234U). The product lives in namespace `SC`; its production `SC.Core.BP.SCDefaultProduction` starts by itself.
- `Ens.Director.UpdateProduction` can fail with `ErrJobNotStopped` when it has to stop a host job that started milliseconds earlier (2 of 5 test runs on a stack up 5 to 10 minutes). A setting changed only in the saved configuration, while the running value already matches, stops no job (confirmed by Story 1.7).
- One instance uses about 1.6 GB idle and about 2.3 GB under load. The image is 6.5 GB.
- Community Edition license: 8 users at once. How many units a browser session or an API call holds has to be measured.
- A fresh image answers 401 to the shipped accounts' REST calls until their forced password change is cleared (tracker issue 2). A new user made with `Security.Users.Create`, no forced password change and the product API roles is answered at once (measured, Story 1.3): `ocurushsvc` gets 200 from `/api/SC/scmodel/v1/objects` and `/api/SC/scbi/v1/kpi/definitions`, and a wrong password gets 401. On a dev slot the forced change is already cleared for `_SYSTEM`.
- Embedded Python (3.12) is on the image.
- The service credential's password is kept in the database `scsecondary` (resource `%DB_SCSECONDARY`), not under `%Ens_Credentials`: `Ens.Config.Credentials` reads it through the global `^Ens.SecondaryData.Password`, which `SC` maps to that database. An unauthenticated web application holding only `%DB_SC:R` cannot read it, and neither can one that also holds `%Ens_Credentials:R`. `GetValue(id, "Password")` goes through SQL and fails under those roles; `%OpenId(id).Password` works once the process can read the database (measured, Story 1.3).
- AD-13 measurement (throwaway stack `ocr-1-3-dev`, 2026-12-03): the mechanism that lets the unauthenticated `OcuRushPlayer` application read the service credential for one read is a privileged routine application. `OcuRushCredentialRead` (type 4, `MatchRoles` `:OcuRushCredentialRead`, `Routines` `OcuRush.Product.Gateway:SC:1`, the class named with flag 1 and the database that holds it) gives the role `OcuRushCredentialRead`, which holds exactly `%DB_SCSECONDARY:R`. The gateway's private credential read does `New $ROLES` and `$SYSTEM.Security.AddRoles("OcuRushCredentialRead")` only when `$SYSTEM.Security.Check("%DB_SCSECONDARY","READ")` is false. In a request to a web application set up like `/ocurush/api` the read succeeded, the roles before and after were the same (`OcuRushPlayer` among them, the elevation role not), the database was not readable afterwards and `OcuRushPlayer` still held exactly `%DB_SC:R`. Without `AddRoles` the read came back empty; without `New $ROLES` the added role stayed.
- AD-13 through a subclass (throwaway stacks `ocr-2-0-dev` and `ocr-2-0-cr`, 2026-12-03, Story 2.0): a class that extends `OcuRush.Product.Gateway` and does not override `ServiceCredential` reads the credential the same way. Under the player probe application, `##class(OcuRush.Product.DataModel).CredentialReadProbe()` elevated, the roles after were the same as before, and the database was not readable afterwards, while `OcuRushCredentialRead` still lists only `OcuRush.Product.Gateway:SC:1`. A copy of `ServiceCredential` defined in `OcuRush.Product.DataModel` itself was refused: its routine `OcuRush.Product.DataModel.1` is not authorized to add roles for the application. A `Rest` call through `DataModel` in the same request signed in and reached the product, then failed on its call-log row with `<PROTECT>` on `^OcuRush.Store.CallLogD`, because the player role reads the SC database only (DW-39).
- IRIS BI dashboards need IRIS BI turned on for the product's web application `/csp/sc`.

## Issues and KPIs (the part a game's events would stand on)

- A KPI marked as issue-raising makes the product create one issue per matching record. The product's own task does this once a minute.
- **One issue per KPI and record, once.** A condition that comes back on the same record does not raise a new issue, and once a KPI issue for a record is closed the KPI never raises one for that record again (tracker issue 9). An event that should happen again needs a new record. A "new game" needs a real reset: issues, analyses, waiting processes and workflow tasks all have to go, or the instance's data folder is restored from a saved copy.
- The issue analysis process is slow by default: the production polls every 30 seconds and takes one analysis per poll, and status is stamped once a minute (four analyses took 139 seconds). With the poll interval at 1 second and the product's task called on demand, one analysis completed in 1.6 seconds.
- A KPI on shipments or inventory rows raises one issue per row, which is dozens to hundreds. For a handful of events, one product-native way is a custom data object with one record per event, a cube over it and an issue-raising KPI.
- Known defects to step around: a percentage KPI returns HTTP 500 when its denominator is zero (issue 4); the KPI listings call returns 500 for a KPI whose base object is a custom object (issue 7); closing an issue leaves its close time empty (issue 8); data API searches with ISO date-times never match and date ranges compare as text (issue 5); a Boolean custom attribute reads back in two forms (issue 10); the analysis process and `closeissue` have timing quirks (issues 6 and 11).
- Custom objects are created through the data model API. There is no delete for a custom object.
- The product's scenario analysis ("what if") works and returned correct numbers in a test, but needs five kinds of artifact per template.

## The data

- Load it yourself: the Workbench's load route drops 54 columns and refuses 3 files (issue 3), and the bill-of-materials loader reports success even when every row is rejected. Check row counts after loading.
- The CSV headers do not match the product's column names, but the product's own loader (`SC.Core.Util.DataLoader`) maps them itself: the kit loads unchanged except the bill-of-materials file, which needs the BOM fix (a lowercase file name, headers without spaces, YES and NO written as 1 and 0). Every table reached its manifest row count this way (confirmed by Story 1.2). Any other route, such as a direct `LOAD DATA`, the data API or the Workbench, needs the mapping done by hand.
- The product's cube rebuild task (`SC.Core.Tasks.BuildCubes`, shipped without source) returns success even when one cube's build lost its lock to another process, such as the product's own once-a-minute task. That cube's build row in the IRIS BI cube event log then holds error #20005 and no size, so read each build row after the task (confirmed by Story 1.7). The product's daily task `SC_SCDailyTask` runs the same rebuild at midnight.
- 120 inventory lots hold 122,783 units across 16 parts. On December 11: 8 lots (5,091 units) are expired; 54 lots (64,569 units, 52.6%) are not expired but expire within 21 days.
- Six suppliers, with on-time shares from about 60% to 97%.
- Two supply stories are planted in the data: parts that run short against the forecast in mid and late December, and about $416,000 on order for parts already covered.
- **Humidity has no data behind it:** the data has only the warehouse's coordinates and the product categories. Readings must come from a weather source.
- 380 sales shipment lines have quantity 0.

## Custom objects (measured, Story 1.6)

Measured on throwaway stacks built from this repository (2026-12-03). A custom object can never be deleted or changed, so none was made on a dev slot.

- The documented data model API (`/api/SC/scmodel/v1`) is reachable during `docker build`: the web server answers as soon as the instance starts, so the installer's REST calls work there.
- `ocurushsvc` (role `SC_SC_API_Datamodel_Admin`) creates an object with `POST /objects` in about 1.3 seconds. The answer lists the class `SC.Data.<Name>` and the API path, which is the lower-case name with an `s`. A second create of the same name is answered 400 "already exists". `GET /objects` lists every object, each with `isCustom`; `GET /objects/<Name>` returns the object's `attributes` sorted by name, each with `required` as true or false and, for a String, `maxLength` as a number (a custom attribute) or a string (the product's own `uid`, "50"). An absent object is answered 404 "Object [<Name>] not found."
- Every object has the product's own `uid` (a String of at most 50 characters, unique), `recordCreatedTime` and `lastUpdatedTime`. `isCustom` is false for these three.
- `POST /attributes/<Name>` adds one attribute in about 0.1 seconds and keeps the rows. Adding it again is answered 400 "already exists". There is no call that changes or removes an attribute or an object.
- Names: an object name is an upper-case letter and then letters and digits, 2 to 32 characters; an attribute name is a lower-case letter and then letters and digits, 2 to 32 characters. A name with an underscore is refused. Every attribute name of the game's three objects was accepted.
- Descriptions are checked too. A description with a colon, a hyphen, an underscore, a percent sign, a plus sign or an equals sign is answered 400 "Invalid description for ...", on an object and on an attribute. Periods, commas, semicolons, apostrophes, quotes, slashes, question marks, ampersands and parentheses were accepted.
- The attribute types are String, Integer, Numeric and Date. A String with `maxLength` 32000 held a 29,008-character JSON text, and a `maxLength` of 3641144 was accepted by the product. The list keeps to 32000, which is the project's own cap. A Numeric has scale 2 (1.234 was stored as 1.23). A Date takes `YYYY-MM-DD` over the data API. A DateTime refused `2026-12-15T09:00:00Z`, and a Boolean reads back in two forms (tracker issue 10), so neither is used.
- Data API `POST`, `GET` and `DELETE` on `/api/SC/scdata/v1/<path>[/<uid>]` work for a custom object, with the path the create answered. A `DELETE` of a record that is not there is answered 404.
- A cube class over a custom object compiles only after the object exists. `%DeepSee.Utils.%BuildCube` builds it in 0.03 to 0.6 seconds and writes a `build` row with the cube's size to the cube event log; `%SynchronizeCube` is refused because the object has no DSTIME. A build whose lock is held by another process fails at once and writes a build row holding error 20005, so the same retry as for the product's cubes applies. A cube may have a dimension and a measure of the same name (`PeakHumidity`).
- The product's every-minute cube synchronization leaves the three cubes alone. Measured on a throwaway stack about 8 minutes after the install: it ran 11 rounds that wrote `synch` rows for six of the product's eight cubes, wrote no row of any kind for `OcuRushEventCube`, `OcuRushLedgerCube` or `OcuRushHumidityCube` (only their install `build` rows), and logged no error in the interoperability event log. So the game's cubes change only when the game rebuilds them.
- A custom object's KPI that raises issues raised one issue per row in the KPI's listing (3 issues for 3 rows on one day), with `impactedObjectId` equal to each row's uid.
- Unresolved: the KPI listings call (`kpiissues`) answers 500 for a KPI whose base object is a custom object (tracker issue 7). It is routed to Story 2.4 (DW-41), which must settle it before an issue-raising KPI over `OcuRushEventCube`.

## Leads not yet verified on our own instance

- A column declared `TIMESTAMP` in SQL DDL stores a PosixTime value, and a comparison with a string literal matches nothing with no error; `DATETIME` or `{ts '...'}` works.
- `GROUP BY` on a string column returns the upper-case collated value unless `%EXACT` is used.
- `iris.sql.exec` with a Python `None` among the bound values does not send NULL.
