/// Pins the season activation (AD-4) on an installed instance whose active season is <b>fixture-3day</b>: the
/// record and the accepted copy, the day-0 inventory figures read through the product's data API against a
/// reference computed from the kit's file, an activation that finds its rows loaded and loads nothing, one that
/// loads a season row that is gone, the count check after a load, the product's loader leaving a loaded row as it
/// is, a game row that is not a kit row, the refusals that change nothing, and the repeat kit step. The active fixture is the installed environment's starting state, like the
/// loaded kit: no test leaves it changed. The content file names the refusal tests write are in
/// <method>OcuRush.Test.ScratchCase.ContentNames</method>. Two guards keep a first run on a fresh stack from failing in a cascade (DW-165): the class takes a lock
/// that a second session on the same instance cannot get (<method>Claim</method>, no wait), because this class deletes the
/// season's row, and every test starts only when the fixture is intact (<method>Precondition</method>), so that a missing
/// row is named with its counts and no refusal test can leave another season active.
Class OcuRush.Test.SeasonActivation Extends OcuRush.Test.ScratchCase
{

/// The id of the season every test expects to be active.
Parameter SEASON = "fixture-3day";

/// The uid of the game row the test <method>TestGameRowsAreNotKitRows</method> writes.
Parameter GAMEUID = "OCR-0-T-1";

/// The uid of the row the running test may have written to the inventory table, or "".
Property Wrote As %String;

/// The active season's record as the running test found it, restored after the test when it holds anything.
Property Saved As %String [ MultiDimensional ];

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The tests need the installed instance with the fixture active, and no other session running this class on it; any other
/// instance stops here with a message that says what is missing.
Method OnBeforeAllTests() As %Status
{
    If ##class(OcuRush.Season.Active).Id() '= ..#SEASON {
        Return $$$ERROR($$$GeneralError, "OcuRush.Test.SeasonActivation needs an installed instance whose active season is " _ ..#SEASON _ "; the active season is '" _ ##class(OcuRush.Season.Active).Id() _ "'.")
    }
    Return ..Claim()
}

/// Releases the class lock <method>Claim</method> took.
Method OnAfterAllTests() As %Status
{
    Lock -^OcuRush.Test.SeasonActivation
    Return ##super()
}

/// Takes the class lock, without waiting: this class deletes the season's row, so a second session that runs it on the
/// same instance at the same time can fail on a row that is gone (DW-165). A lock that is not granted is an error that
/// says another session is running this class on this instance. The lock is held until <method>OnAfterAllTests</method>.
ClassMethod Claim() As %Status
{
    Lock +^OcuRush.Test.SeasonActivation:0
    If '$TEST {
        Return $$$ERROR($$$GeneralError, "Another session is running OcuRush.Test.SeasonActivation on this instance; run one batch at a time.")
    }
    Return $$$OK
}

/// An error unless the fixture is intact: the active season is <b>fixture-3day</b> with the prefix <b>FX</b>, its row counts match
/// the generator's, and the kit reads <b>loaded</b>. The text holds counts and ids only: the rows of the prefix in <b>SC_Data.DemandPlan</b> (read through
/// <method>OcuRush.Product.Dataset.KitTableCounts</method>), the generated count, the active id and prefix, the kit state word and the number of other jobs in the
/// namespace whose current routine is a <b>%UnitTest</b> or <b>OcuRush.Test</b> one. A count that cannot be read is <b>unread</b>.
ClassMethod Precondition() As %Status
{
    Set tId = ##class(OcuRush.Season.Active).Id(), tPrefix = ##class(OcuRush.Season.Active).Prefix()
    Kill tGen
    Merge tGen = ^OcuRush.Season("generated")
    Set tCounts = ##class(OcuRush.Install.Installer).CheckSeasonCounts("FX", .tGen)
    Set tKit = ##class(OcuRush.Install.Kit).State()
    If (tId = ..#SEASON) && (tPrefix = "FX") && $$$ISOK(tCounts) && (tKit = "loaded") Return $$$OK
    Set tTables = ["SC_Data.DemandPlan"]
    Set tRead = ##class(OcuRush.Product.Dataset).KitTableCounts(tTables, .tFound, "", "FX-")
    Set tRows = $Select($$$ISOK(tRead): +$Get(tFound("SC_Data.DemandPlan")), 1: "unread")
    Set tJobs = "unread"
    Set tPS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM %SYS.ProcessQuery WHERE NameSpace = ? AND Pid <> ? AND (Routine [ ? OR Routine [ ?)", $NAMESPACE, $Job, "UnitTest", "OcuRush.Test.")
    If (tPS.%SQLCODE >= 0) && tPS.%Next() Set tJobs = +tPS.%GetData(1)
    Return $$$ERROR($$$GeneralError, "The fixture is not intact: SC_Data.DemandPlan holds " _ tRows _ " rows of FX, the generator wrote " _ +$Get(tGen("SC_Data.DemandPlan")) _ "; the active season is '" _ tId _ "' with the prefix '" _ tPrefix _ "'; the season counts are " _ $Select($$$ISOK(tCounts): "ok", 1: "off") _ "; the kit is " _ tKit _ "; other unit test jobs: " _ tJobs _ ".")
}

/// Stops the test, with the counts, when the fixture is not intact; marks the call log, so that the rows the test's product calls make are removed after it.
Method OnBeforeOneTest(testname As %String) As %Status
{
    Set tSC = ..Precondition()
    If $$$ISERR(tSC) Return tSC
    Do ..MarkCallLog()
    Set ..Wrote = ""
    Kill i%Saved
    Return $$$OK
}

/// Deletes the inventory row the test may have written and puts back the season's record when the test took it
/// away, with the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    If ..Wrote '= "" Do ..DeleteRows(..RowsFor(..Wrote))
    Set ..Wrote = ""
    If $Data(i%Saved) {
        Kill ^OcuRush.Season
        Merge ^OcuRush.Season = i%Saved
        Kill i%Saved
    }
    Return ##super(testname)
}

/// The data API path and the body of an inventory row with <var>uid</var>, as the product's GET shape of a kit row
/// holds them.
ClassMethod RowsFor(uid As %String) As %DynamicArray
{
    Return [{"path": "productinventories", "body": {"uid": (uid), "siteLocationId": "LOC-WARE-001", "productId": "PART001", "quantity": 1, "quantityUom": "Each", "expirationDate": "2028-01-14T14:42:00Z"}}]
}

/// The game row of <method>TestGameRowsAreNotKitRows</method>.
ClassMethod GameRows() As %DynamicArray
{
    Return ..RowsFor(..#GAMEUID)
}

/// The id of the latest build of the product cube over the inventory table, or 0.
ClassMethod CubeBuildId() As %Integer
{
    Return +##class(OcuRush.Product.Cubes).LatestCubeBuild("ProductInventoryCube").%Get("id", 0)
}

/// The row count of every kit table, all rows, as a string.
ClassMethod Counts() As %String
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).KitTableCounts(##class(OcuRush.Install.Kit).Tables(), .tCounts))
    Set tText = "", tTable = ""
    For {
        Set tTable = $Order(tCounts(tTable))
        Quit:tTable=""
        Set tText = tText _ tTable _ "=" _ tCounts(tTable) _ ";"
    }
    Return tText
}

/// The active season's record and accepted copy as one string: id, prefix, dataset hash, the season's JSON and
/// each scene's JSON.
ClassMethod Snapshot() As %String
{
    Set tSC = ##class(OcuRush.Season.Active).Copy(.tSeason)
    Return ##class(OcuRush.Season.Active).Id() _ "|" _ ##class(OcuRush.Season.Active).Prefix() _ "|" _ ##class(OcuRush.Season.Active).Dataset() _ "|" _ ..CopyText(tSC, tSeason)
}

/// The JSON of <var>season</var> and of each of its scenes, joined, or the error text of <var>status</var>.
ClassMethod CopyText(status As %Status, season As %RegisteredObject) As %String
{
    If $$$ISERR(status) Return $System.Status.GetOneStatusText(status)
    $$$ThrowOnError(season.%JSONExportToString(.tText))
    For i = 1:1:season.sceneObjects.Count() {
        $$$ThrowOnError(season.sceneObjects.GetAt(i).%JSONExportToString(.tScene))
        Set tText = tText _ "|" _ tScene
    }
    Return tText
}

/// The kit's inventory figures at <var>dayZero</var> (an ISO date), computed in Python from the kit's file
/// <var>path</var>: the units and lots, the lots and units already expired, the lots and units that expire from
/// day 0 to day 21 inclusive, the number of items, and for each item the uid of its next-expiring lot (a lot with
/// stock that expires after day 21: the earliest expiry time, then the lowest uid). Returns them as JSON text.
ClassMethod Reference(path As %String, dayZero As %String) As %String [ Language = python ]
{
    import csv, datetime, json
    zero = datetime.date.fromisoformat(dayZero)
    end = zero + datetime.timedelta(days=21)
    with open(path, newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    out = {"units": 0, "lots": 0, "expiredLots": 0, "expiredUnits": 0, "soonLots": 0, "soonUnits": 0}
    best = {}
    items = set()
    for row in rows:
        quantity = float(row["Quantity"])
        stamp = row["ExpirationDate"]
        day = datetime.date.fromisoformat(stamp[:10])
        item = row["ProductId"]
        items.add(item)
        out["units"] += quantity
        out["lots"] += 1
        if day < zero:
            out["expiredLots"] += 1
            out["expiredUnits"] += quantity
        if zero <= day <= end:
            out["soonLots"] += 1
            out["soonUnits"] += quantity
        if quantity > 0 and day > end:
            key = (stamp[:19], row["id"])
            if item not in best or key < best[item]:
                best[item] = key
    for key in ("units", "expiredUnits", "soonUnits"):
        if out[key] == int(out[key]):
            out[key] = int(out[key])
    out["items"] = len(items)
    out["next"] = {item: key[1] for item, key in best.items()}
    return json.dumps(out)
}

/// Each supplier's delivered and on-time shipments, computed in Python from the kit's files <var>shipmentsPath</var>
/// (<b>supplyShipments.csv</b>) and <var>suppliersPath</var> (<b>suppliers.csv</b>): a row with a <b>DeliveryDate</b> is delivered, and is
/// on time when it has a <b>RequestedDeliveryDate</b> and arrived no more than 8 hours after it. Returns JSON text, an object keyed by
/// the supplier's <b>Name</b>, each value <b>{"onTime", "delivered"}</b>.
ClassMethod OnTimeReference(shipmentsPath As %String, suppliersPath As %String) As %String [ Language = python ]
{
    import csv, datetime, json
    def stamp(text):
        return datetime.datetime.strptime(text, "%Y-%m-%d %H:%M:%S")
    with open(suppliersPath, newline="", encoding="utf-8") as f:
        names = {row["ID"]: row["Name"] for row in csv.DictReader(f)}
    out = {}
    with open(shipmentsPath, newline="", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            if not row["DeliveryDate"]:
                continue
            entry = out.setdefault(names[row["SupplierId"]], {"onTime": 0, "delivered": 0})
            entry["delivered"] += 1
            if row["RequestedDeliveryDate"]:
                late = (stamp(row["DeliveryDate"]) - stamp(row["RequestedDeliveryDate"])).total_seconds() / 3600
                if late <= 8:
                    entry["onTime"] += 1
    return json.dumps(out)
}

/// The record names the fixture and its prefix, the copy equals a fresh load of the content, the season's rows
/// are the one demand plan row, and the kit counts as loaded.
Method TestTheFixtureIsActive()
{
    Do $$$AssertEquals(##class(OcuRush.Season.Active).Id(), ..#SEASON, "the record holds the season id")
    Do $$$AssertEquals(##class(OcuRush.Season.Active).Prefix(), "FX", "the record holds the id prefix")
    Do $$$AssertEquals($Length(##class(OcuRush.Season.Active).Dataset()), 64, "the record holds a dataset SHA-256")
    Set tSC = ##class(OcuRush.Content.Loader).Load(##class(OcuRush.Engine.Config).Root() _ "content/", ..#SEASON, .tFresh, .tFaults)
    Do $$$AssertStatusOK(tSC, "the content loads")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tCopy), "the kept copy is read")
    Do $$$AssertTrue($IsObject(tCopy) && $IsObject(tFresh), "both copies are objects")
    Do $$$AssertEquals(tCopy.sceneObjects.Count(), 4, "the copy holds the four scenes")
    Do $$$AssertEquals(..CopyText($$$OK, tCopy), ..CopyText($$$OK, tFresh), "the kept copy equals a fresh load, scenes included")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).KitTableCounts(##class(OcuRush.Install.Kit).Tables(), .tOwn, "", "FX-"), "the season's rows are counted")
    Set tTable = "", tOthers = 0
    For {
        Set tTable = $Order(tOwn(tTable))
        Quit:tTable=""
        If tTable '= "SC_Data.DemandPlan" Set tOthers = tOthers + tOwn(tTable)
    }
    Do $$$AssertEquals($Get(tOwn("SC_Data.DemandPlan")), 1, "the demand plan holds one season row")
    Do $$$AssertEquals(tOthers, 0, "no other table holds a season row")
    Do $$$AssertEquals($Order(^OcuRush.Season("generated", "")) _ "|" _ $Get(^OcuRush.Season("generated", "SC_Data.DemandPlan")) _ "|" _ $Order(^OcuRush.Season("generated", "SC_Data.DemandPlan")), "SC_Data.DemandPlan|1|", "the record holds one generated row, in the demand plan only")
    Do $$$AssertEquals(##class(OcuRush.Install.Kit).State(.tDetail), "loaded", "the kit counts as loaded: " _ tDetail)
}

/// The inventory figures at <var>zero</var> (an ISO date), computed in ObjectScript from <var>rows</var> (the
/// product's inventory records as the data API returns them): the units and lots, the lots and units already
/// expired (an expiry date before day 0), the lots and units that expire from day 0 to day 21 inclusive, the
/// number of items, and for each item the uid of its next-expiring lot (a lot with stock that expires after day 21:
/// the earliest expiry time, then the lowest uid). The names are those of <method>Reference</method>.
ClassMethod Figures(rows As %DynamicArray, zero As %String) As %DynamicObject
{
    Set tZeroH = $ZDateH(zero, 3), tEndH = tZeroH + 21
    Set tUnits = 0, tLots = 0, tExpiredLots = 0, tExpiredUnits = 0, tSoonLots = 0, tSoonUnits = 0
    Set tIter = rows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tQuantity = tRow.quantity
        Set tDay = $ZDateH($Extract(tRow.expirationDate, 1, 10), 3)
        Set tStamp = $Translate($Extract(tRow.expirationDate, 1, 19), "T", " ")
        Set tUnits = tUnits + tQuantity, tLots = tLots + 1
        Set tItems(tRow.productId) = ""
        If tDay < tZeroH Set tExpiredLots = tExpiredLots + 1, tExpiredUnits = tExpiredUnits + tQuantity
        If (tDay >= tZeroH) && (tDay <= tEndH) Set tSoonLots = tSoonLots + 1, tSoonUnits = tSoonUnits + tQuantity
        If (tQuantity > 0) && (tDay > tEndH) {
            Set tBest = $Get(tNext(tRow.productId))
            If (tBest = "") || ($List(tBest, 2) ] tStamp) || (($List(tBest, 2) = tStamp) && ($List(tBest, 1) ] tRow.uid)) {
                Set tNext(tRow.productId) = $ListBuild(tRow.uid, tStamp)
            }
        }
    }
    Set tCount = 0, tItem = ""
    For {
        Set tItem = $Order(tItems(tItem))
        Quit:tItem=""
        Set tCount = tCount + 1
    }
    Set tFigures = {"units": (tUnits), "lots": (tLots), "expiredLots": (tExpiredLots), "expiredUnits": (tExpiredUnits), "soonLots": (tSoonLots), "soonUnits": (tSoonUnits), "items": (tCount), "next": {}}
    Set tItem = ""
    For {
        Set tItem = $Order(tNext(tItem))
        Quit:tItem=""
        Do tFigures.next.%Set(tItem, $List(tNext(tItem), 1))
    }
    Return tFigures
}

/// Asserts that the figures of <method>Figures</method> over <var>rows</var> at <var>zero</var> equal the
/// reference that <method>Reference</method> computes from the kit's file, and returns the reference.
Method AssertFiguresEqualTheReference(rows As %DynamicArray, zero As %String, label As %String) As %DynamicObject
{
    Set tHave = ..Figures(rows, zero)
    Set tReference = {}.%FromJSON(..Reference(##class(OcuRush.Install.Kit).KitDir() _ "productInventory.csv", zero))
    Do $$$AssertEquals(tHave.units _ " units in " _ tHave.lots _ " lots", tReference.units _ " units in " _ tReference.lots _ " lots", label _ ": the units and lots equal the reference")
    Do $$$AssertEquals(tHave.expiredLots _ " expired lots with " _ tHave.expiredUnits, tReference.expiredLots _ " expired lots with " _ tReference.expiredUnits, label _ ": the expired lots equal the reference")
    Do $$$AssertEquals(tHave.soonLots _ " lots with " _ tHave.soonUnits, tReference.soonLots _ " lots with " _ tReference.soonUnits, label _ ": the lots expiring within 21 days equal the reference")
    Do $$$AssertEquals(tHave.items, tReference.items, label _ ": the item count equals the reference")
    Set tWant = 0, tIter = tReference.next.%GetIterator()
    While tIter.%GetNext(.tItem, .tUid) {
        Set tWant = tWant + 1
        Do $$$AssertEquals(tHave.next.%Get(tItem), tUid, label _ ": the next-expiring lot of " _ tItem)
    }
    Set tHas = 0, tIter = tHave.next.%GetIterator()
    While tIter.%GetNext() {
        Set tHas = tHas + 1
    }
    Do $$$AssertEquals(tHas, tWant, label _ ": no item has a next-expiring lot that the reference lacks")
    Return tReference
}

/// <var>pairs</var> (a dynamic object of item to text) as one text, <b>item=text;</b> for each item in item order, so that two objects of the same pairs give the same text whatever
/// their order.
ClassMethod Sorted(pairs As %DynamicObject) As %String
{
    Kill tPairs
    Set tIter = pairs.%GetIterator()
    While tIter.%GetNext(.tKey, .tValue) {
        Set tPairs(tKey) = tValue
    }
    Set tText = "", tKey = ""
    For {
        Set tKey = $Order(tPairs(tKey), 1, tValue)
        Quit:tKey=""
        Set tText = tText _ tKey _ "=" _ tValue _ ";"
    }
    Return tText
}

/// The day-0 figures of the vocabulary's <b>figures</b> (<method>OcuRush.Content.Vocabulary.Get</method>) as a dynamic object, from the stock figures <var>stock</var> (<method>Figures</method>'s
/// object, or the reference's: <b>units</b>, <b>lots</b>, <b>expiredLots</b>, <b>expiredUnits</b>, <b>soonLots</b>, <b>soonUnits</b>, <b>items</b> and <b>next</b>) and the suppliers' counts
/// <var>onTime</var> (a dynamic object of supplier name to <b>{onTime, delivered}</b>): the soon figures are <b>expiringLots</b> and <b>expiringUnits</b>, <b>expiringShare</b> is
/// the expiring units in percent of the units, to one decimal, <b>nextLots</b> is the next-expiring lot of each item (<method>Sorted</method>) and <b>onTime</b> the suppliers'
/// counts as text, in name order. Pure.
ClassMethod Named(stock As %DynamicObject, onTime As %DynamicObject) As %DynamicObject
{
    Kill tCounts
    Set tIter = onTime.%GetIterator()
    While tIter.%GetNext(.tName, .tCount) {
        Set tCounts(tName) = tCount.onTime _ "/" _ tCount.delivered
    }
    Set tOnTime = "", tName = ""
    For {
        Set tName = $Order(tCounts(tName), 1, tCount)
        Quit:tName=""
        Set tOnTime = tOnTime _ $Select(tOnTime = "": "", 1: "|") _ tName _ " " _ tCount
    }
    Return {"units": (stock.units), "lots": (stock.lots), "expiredLots": (stock.expiredLots), "expiredUnits": (stock.expiredUnits), "expiringLots": (stock.soonLots), "expiringUnits": (stock.soonUnits), "expiringShare": ($Number(100 * stock.soonUnits / stock.units, 1)), "items": (stock.items), "nextLots": (..Sorted(stock.next)), "onTime": (tOnTime)}
}

/// The day-0 figures of the active season as the product holds them now, keyed by the vocabulary's <b>figures</b> (<method>Named</method>). It resets the game first and
/// stops with an error, from <method>OcuRush.Test.GameCase.Unclean</method>, unless the start is clean, so that the figures are day 0's whatever ran before it.
ClassMethod DayZeroFigures() As %DynamicObject
{
    $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
    $$$ThrowOnError(##class(OcuRush.Engine.Reset).Reset())
    Set tUnclean = ##class(OcuRush.Test.GameCase).Unclean()
    If tUnclean '= "" $$$ThrowStatus($$$ERROR($$$GeneralError, "The start is not clean: " _ tUnclean))
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tRows))
    $$$ThrowOnError(##class(OcuRush.Engine.Suppliers).OnTime(.tShares))
    Return ..Named(..Figures(tRows, tSeason.dayZero), tShares)
}

/// The kit's own day-0 figures at <var>dayZero</var>, computed from the kit's files in Python (<method>Reference</method> and <method>OnTimeReference</method>), keyed as
/// <method>DayZeroFigures</method> keys them.
ClassMethod ReferenceFigures(dayZero As %String) As %DynamicObject
{
    Set tDir = ##class(OcuRush.Install.Kit).KitDir()
    Set tStock = {}.%FromJSON(..Reference(tDir _ "productInventory.csv", dayZero))
    Return ..Named(tStock, {}.%FromJSON(..OnTimeReference(tDir _ "supplyShipments.csv", tDir _ "suppliers.csv")))
}

/// What differs between the day-0 figures of a season and the kit's, in words, or "" when nothing does: the figures of the vocabulary (in its order) in <var>figures</var> that differ from
/// those of <var>reference</var> (the kit's, as <method>ReferenceFigures</method> gives them) and that <var>exceptions</var> (a dynamic array of figure names, the design's) does not list
/// give <b>moved but not listed: </b> and their names, and the listed figures that do not differ give <b>listed but not moved: </b> and their names, the two parts joined by <b>; </b>.
/// A figure moves when its value, as text, is not the reference's. Pure.
ClassMethod Unlisted(reference As %DynamicObject, figures As %DynamicObject, exceptions As %DynamicArray) As %String
{
    Kill tListed
    Set tIter = exceptions.%GetIterator()
    While tIter.%GetNext(, .tName) {
        Set tListed(tName) = ""
    }
    Set tMoved = "", tStale = ""
    Set tIter = ##class(OcuRush.Content.Vocabulary).Get().figures.%GetIterator()
    While tIter.%GetNext(, .tName) {
        Set tDiffers = (figures.%Get(tName) '= reference.%Get(tName))
        If tDiffers && '$Data(tListed(tName)) Set tMoved = tMoved _ $Select(tMoved = "": "", 1: ", ") _ tName
        If 'tDiffers && $Data(tListed(tName)) Set tStale = tStale _ $Select(tStale = "": "", 1: ", ") _ tName
        Kill tListed(tName)
    }
    Set tName = ""
    For {
        Set tName = $Order(tListed(tName))
        Quit:tName=""
        Set tStale = tStale _ $Select(tStale = "": "", 1: ", ") _ tName
    }
    Set tText = $Select(tMoved = "": "", 1: "moved but not listed: " _ tMoved)
    If tStale '= "" Set tText = tText _ $Select(tText = "": "", 1: "; ") _ "listed but not moved: " _ tStale
    Return tText
}

/// The names of the figures the design of <var>season</var> lists as exceptions, as a dynamic array.
ClassMethod Listed(season As OcuRush.Content.Season) As %DynamicArray
{
    Set tNames = []
    For i = 1:1:season.design.exceptions.Count() {
        Do tNames.%Push(season.design.exceptions.GetAt(i).figure)
    }
    Return tNames
}

/// AC 3: the inventory figures read through the product's data API at day 0 equal the reference computed from the
/// kit's file, and the reference is the published figures. Every day-0 figure of the vocabulary equals the kit's, except the figures the design lists as exceptions
/// (the fixture lists none). The test first resets the game and stops unless the start is clean (<method>DayZeroFigures</method>), so that the stock is read at day 0 whatever ran before it.
Method TestDayZeroEqualsTheKit()
{
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the accepted copy is read")
    Set tFigures = ..DayZeroFigures()
    Set tSC = ##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tRows)
    Do $$$AssertStatusOK(tSC, "the inventory is read through the data API")
    If $$$ISERR(tSC) Return
    Do $$$AssertEquals(..Unlisted(..ReferenceFigures(tSeason.dayZero), tFigures, ..Listed(tSeason)), "", "every day-0 figure equals the kit's, but the listed exceptions")
    Set tReference = ..AssertFiguresEqualTheReference(tRows, tSeason.dayZero, "day 0")
    Do $$$AssertEquals(tReference.units _ "|" _ tReference.lots _ "|" _ tReference.expiredLots _ "|" _ tReference.expiredUnits _ "|" _ tReference.soonLots _ "|" _ tReference.soonUnits _ "|" _ tReference.items, "122783|120|8|5091|54|64569|16", "the reference is the published figures")
    Set tWant = 0, tIter = tReference.next.%GetIterator()
    While tIter.%GetNext() {
        Set tWant = tWant + 1
    }
    Do $$$AssertEquals(tWant, 16, "all 16 items have a next-expiring lot")
}

/// AC 2 (DW-2): each supplier's on-time and delivered counts read through the KPI at day 0 equal the reference computed from the kit's
/// files, its value is that share in whole percent, and the six pairs are the published ones. The test first resets the game and
/// stops unless the start is clean, so that the KPI is read at day 0 whatever ran before it.
Method TestDayZeroOnTimeSharesEqualTheKit()
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the game is reset to day 0")
    Set tUnclean = ##class(OcuRush.Test.GameCase).Unclean()
    If '$$$AssertEquals(tUnclean, "", "the start is clean: " _ tUnclean) Return
    Set tDir = ##class(OcuRush.Install.Kit).KitDir()
    Set tReference = {}.%FromJSON(..OnTimeReference(tDir _ "supplyShipments.csv", tDir _ "suppliers.csv"))
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tShares), "the shares are read through the KPI")
    If '$IsObject($Get(tShares)) Return
    Do $$$AssertEquals(tShares.%Size(), tReference.%Size(), "the KPI answers every supplier of the kit, and no other")
    Set tPin = "", tIter = tReference.%GetIterator()
    While tIter.%GetNext(.tName, .tWant) {
        Set tHave = tShares.%Get(tName)
        Do $$$AssertTrue($IsObject(tHave), "the KPI answers the supplier " _ tName)
        If '$IsObject(tHave) Continue
        Do $$$AssertEquals(tHave.onTime _ "/" _ tHave.delivered, tWant.onTime _ "/" _ tWant.delivered, "the counts of " _ tName _ " equal the reference")
        Set tShare = 100 * tWant.onTime / tWant.delivered
        Do $$$AssertTrue(($Number(tHave.value - tShare, 6) < 1) && ($Number(tShare - tHave.value, 6) < 1), "the value of " _ tName _ " is its share in whole percent: " _ tHave.value _ " for " _ $Number(tShare, 2))
    }
    Set tIter = tShares.%GetIterator()
    While tIter.%GetNext(.tName, .tHave) {
        Set tPin = tPin _ $Select(tPin = "": "", 1: "|") _ tName _ " " _ tHave.onTime _ "/" _ tHave.delivered
    }
    Do $$$AssertEquals(tPin, "Cocoa Ridge Chocolatiers 247/276|Golden Oven Bakery 186/292|Harvest Hollow Nut Co. 240/259|North Pole Confections 287/304|Prairie Crunch Snacks 159/267|Ribbon & Box Packaging 262/269", "the six suppliers hold the published counts")
}

/// <method>Unlisted</method> over a table of figures: equal figures and no exception give "", a figure that moved and is not listed is named whatever else is listed, a listed figure that did not move is
/// named as stale, the moved figures are named in the vocabulary's order and the exceptions that list exactly the moved figures give "".
Method TestAnUnlistedOrStaleExceptionFails()
{
    Set tKit = {"units": 122783, "lots": 120, "expiredLots": 8, "expiredUnits": 5091, "expiringLots": 54, "expiringUnits": 64569, "expiringShare": 52.6, "items": 16, "nextLots": "a=1;", "onTime": "x 1/2"}
    Set tAdded = {"units": 123333, "lots": 122, "expiredLots": 8, "expiredUnits": 5091, "expiringLots": 54, "expiringUnits": 64569, "expiringShare": 52.4, "items": 16, "nextLots": "a=1;", "onTime": "x 1/2"}
    Set tCases = [
        {"name": "the kit's own figures, no exception", "figures": (tKit), "listed": [], "text": ""},
        {"name": "three figures moved, none listed", "figures": (tAdded), "listed": [], "text": "moved but not listed: units, lots, expiringShare"},
        {"name": "three figures moved, one listed", "figures": (tAdded), "listed": ["lots"], "text": "moved but not listed: units, expiringShare"},
        {"name": "three figures moved, all listed", "figures": (tAdded), "listed": ["expiringShare", "units", "lots"], "text": ""},
        {"name": "a listed figure that did not move", "figures": (tAdded), "listed": ["units", "lots", "expiringShare", "onTime"], "text": "listed but not moved: onTime"},
        {"name": "nothing moved, one listed", "figures": (tKit), "listed": ["onTime"], "text": "listed but not moved: onTime"},
        {"name": "one moved unlisted, another listed and not moved", "figures": (tAdded), "listed": ["units", "lots", "items"], "text": "moved but not listed: expiringShare; listed but not moved: items"},
        {"name": "a name that is no figure never moves", "figures": (tKit), "listed": ["bogus"], "text": "listed but not moved: bogus"}
    ]
    Set tIter = tCases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Do $$$AssertEquals(..Unlisted(tKit, tCase.figures, tCase.listed), tCase.text, tCase.name)
    }
}

/// AC 3, the rules at their edges: the kit's lots do not sit on day 0's own bounds, so two other days are read the
/// same way. On 2026-12-15 five lots expire on day 0 itself (they are not expired, and they are within 21 days). On
/// 2028-08-01 the zero-stock lot of PART001 would be its next-expiring lot if stock were not required; the lot
/// after it is.
Method TestFiguresAgreeWithTheReferenceAtTheEdgesOfTheRules()
{
    Set tSC = ##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tRows)
    Do $$$AssertStatusOK(tSC, "the inventory is read through the data API")
    If $$$ISERR(tSC) Return
    Set tOnDayZero = ..AssertFiguresEqualTheReference(tRows, "2026-12-15", "2026-12-15")
    Do $$$AssertEquals(tOnDayZero.expiredLots _ " " _ tOnDayZero.soonLots, "14 52", "on 2026-12-15 the five lots that expire that day are within 21 days and are not expired")
    Set tNoStock = ..AssertFiguresEqualTheReference(tRows, "2028-08-01", "2028-08-01")
    Do $$$AssertEquals(tNoStock.next.PART001, "2eaa29e3-3bac-496d-8618-6c12fa142a63", "on 2028-08-01 PART001's next-expiring lot is the one with stock, after the zero-stock lot")
}

/// The same season again loads nothing: it says so, and the counts and the record are as they were.
Method TestActivatingAgainLoadsNothing()
{
    Set tCounts = ..Counts(), tSnapshot = ..Snapshot(), tBuild = ..CubeBuildId()
    Do $$$AssertTrue(tBuild > 0, "the inventory cube has a build")
    Set tSC = ..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON)
    Do $$$AssertStatusOK(tSC, "the season activates again")
    Set tHash = $Extract(##class(OcuRush.Season.Active).Dataset(), 1, 12)
    Do $$$AssertTrue($Match(tText, "(?s).*Season: " _ ..#SEASON _ " active; dataset " _ tHash _ " already loaded.*"), "the line says the dataset is already loaded: " _ tText)
    Do $$$AssertNotTrue(tText [ "loaded 1 generated", "nothing is loaded: " _ tText)
    Do $$$AssertEquals(..Counts(), tCounts, "every row count is unchanged")
    Do $$$AssertEquals(..Snapshot(), tSnapshot, "the record and the copy are as they were")
    Do $$$AssertEquals(..CubeBuildId(), tBuild, "the product cubes were not rebuilt")
}

/// An activation that stopped after its rows were loaded and before its record was kept finishes on a re-run: it
/// loads nothing, rebuilds the product cubes and keeps the same record again.
Method TestResumesAnActivationThatStoppedBeforeKeep()
{
    Set tCounts = ..Counts(), tSnapshot = ..Snapshot(), tBuild = ..CubeBuildId()
    Merge i%Saved = ^OcuRush.Season
    Kill ^OcuRush.Season
    Do $$$AssertEquals(##class(OcuRush.Install.Kit).State(), "partial", "without the record, the season's rows read as extra kit rows")
    Set tSC = ..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON)
    Do $$$AssertStatusOK(tSC, "the season activates again: " _ tText)
    Do $$$AssertTrue(tText [ " already loaded", "the line says the dataset is already loaded: " _ tText)
    Do $$$AssertEquals(..Counts(), tCounts, "every row count is unchanged")
    Do $$$AssertEquals(..Snapshot(), tSnapshot, "the same record is kept again")
    Do $$$AssertTrue(..CubeBuildId() > tBuild, "the product cubes were rebuilt")
    Do $$$AssertEquals(##class(OcuRush.Install.Kit).State(), "loaded", "the kit counts as loaded again")
}

/// The probe of <method>TestASecondSessionIsRefused</method>, run in its own job: it starts the class as a second session would (<method>OnBeforeAllTests</method>,
/// which claims the class lock) and keeps, under the lock's own global name, only whether the start was refused and whether its text says another session.
/// The job ends and holds nothing.
ClassMethod ProbeClaim()
{
    Set tCase = ..%New("")
    Set tSC = tCase.OnBeforeAllTests()
    Set tText = $Select($$$ISERR(tSC): $ZConvert($System.Status.GetOneStatusText(tSC), "L"), 1: "")
    Set ^OcuRush.Test.SeasonActivation("probe", $Job) = ($$$ISERR(tSC) _ "|" _ (tText [ "another session"))
}

/// A test starts only when the fixture is intact (DW-165): with the season's row <b>FX-DP-001</b> gone (the generator wrote one row of the prefix in
/// <b>SC_Data.DemandPlan</b>), <method>Precondition</method> is an error that names the table with its counts, 0 rows against the generator's 1,
/// <method>OnBeforeOneTest</method> returns it, and after the season is activated again it is OK.
Method TestAStartWithTheSeasonRowGoneIsRefused()
{
    Do ..DeleteRows([{"path": "demandplans", "body": {"uid": "FX-DP-001"}}])
    Set tSC = ..Precondition()
    Set tStart = ..OnBeforeOneTest("TestAStartWithTheSeasonRowGoneIsRefused")
    Set tText = $Select($$$ISERR(tSC): $System.Status.GetOneStatusText(tSC), 1: "")
    Set tNamed = $$$ISERR(tSC) && (tText [ "SC_Data.DemandPlan holds 0 rows of FX, the generator wrote 1;") && (tText [ "the season counts are off")
    Set tReload = ..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON)
    Do $$$AssertStatusNotOK(tSC, "a start with the season's row gone is refused")
    Do $$$AssertTrue(tNamed, "the refusal names SC_Data.DemandPlan with 0 rows of FX against the generator's 1 and reports the season counts as off")
    Do $$$AssertStatusNotOK(tStart, "a test does not start with the season's row gone")
    Do $$$AssertStatusOK(tReload, "the season activates again")
    Do $$$AssertStatusOK(..Precondition(), "the fixture is intact after the activation")
}

/// A second session is refused at once (DW-165): while this session holds the class lock, a job that claims it gets an error that says another session
/// runs the class. The job's result is read from the node it stores (at most 10 seconds), and the node is removed.
Method TestASecondSessionIsRefused()
{
    Kill ^OcuRush.Test.SeasonActivation("probe")
    Job ##class(OcuRush.Test.SeasonActivation).ProbeClaim()
    Set tResult = ""
    For i = 1:1:100 {
        Set tJob = $Order(^OcuRush.Test.SeasonActivation("probe", ""))
        If tJob '= "" Set tResult = ^OcuRush.Test.SeasonActivation("probe", tJob) Quit
        Hang 0.1
    }
    Kill ^OcuRush.Test.SeasonActivation("probe")
    Do $$$AssertTrue(tResult '= "", "the second session answered within 10 s")
    Do $$$AssertEquals($Piece(tResult, "|", 1), 1, "the second session's claim is refused")
    Do $$$AssertEquals($Piece(tResult, "|", 2), 1, "the refusal says another session")
}

/// With the record kept and the season's row gone, an activation loads the row again and rebuilds the product
/// cubes; the counts and the record are then as they were.
Method TestReloadsTheSeasonRowWhenTheRecordIsKeptAndTheRowIsGone()
{
    Set tCounts = ..Counts(), tSnapshot = ..Snapshot(), tBuild = ..CubeBuildId()
    Do ..DeleteRows([{"path": "demandplans", "body": {"uid": "FX-DP-001"}}])
    Do $$$AssertNotEquals(..Counts(), tCounts, "the season's row is gone")
    Set tSC = ..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON)
    Do $$$AssertStatusOK(tSC, "the season activates: " _ tText)
    Do $$$AssertTrue(tText [ ("Season: " _ ..#SEASON _ " active; loaded 1 generated row (SC_Data.DemandPlan 1) in "), "the line says the row was loaded: " _ tText)
    Do $$$AssertEquals(..Counts(), tCounts, "every row count is back")
    Do $$$AssertEquals(..Snapshot(), tSnapshot, "the same record is kept again")
    Do $$$AssertTrue(..CubeBuildId() > tBuild, "the product cubes were rebuilt")
}

/// The count check after a season load names the first table out of line: a season row count that differs from
/// what the generator wrote, and, under another prefix, the season's row read as an extra kit row.
Method TestTheSeasonCountCheckNamesTheTableOutOfLine()
{
    Set tGenerated("SC_Data.DemandPlan") = 1
    Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).CheckSeasonCounts("FX", .tGenerated), "the fixture's rows check")
    Set tGenerated("SC_Data.DemandPlan") = 2
    Set tSC = ##class(OcuRush.Install.Installer).CheckSeasonCounts("FX", .tGenerated)
    Do $$$AssertStatusNotOK(tSC, "a season row count that differs is an error")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "SC_Data.DemandPlan holds 1 rows of the season; the generator wrote 2", "the message names the table and both counts: " _ $System.Status.GetOneStatusText(tSC))
    Kill tGenerated
    Set tSC = ##class(OcuRush.Install.Installer).CheckSeasonCounts("FY", .tGenerated)
    Do $$$AssertStatusNotOK(tSC, "under another prefix the season's row is an extra kit row")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "SC_Data.DemandPlan holds 39 kit rows; the kit has 38", "the message names the table and both counts: " _ $System.Status.GetOneStatusText(tSC))
}

/// A season whose rows are loaded in some tables but not as generated is refused with the table named, and
/// nothing changes.
Method TestRefusesAPartlyLoadedSeason()
{
    Set tUid = "FX-T-1"
    Set ..Wrote = tUid
    Do ..DeleteRows(..RowsFor(tUid))
    Set tRow = ..RowsFor(tUid).%Get(0)
    Do $$$AssertStatusOK(##class(OcuRush.Test.GatewayOpenDouble).Rest("POST", ..#DATAPATH _ tRow.path, tRow.body), "the stray season row is written")
    Set tCounts = ..Counts(), tSnapshot = ..Snapshot()
    Set tSC = ##class(OcuRush.Install.Installer).ActivateSeason(..#SEASON)
    Do $$$AssertStatusNotOK(tSC, "the season is refused")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "holds 1 rows in SC_Data.ProductInventory and its dataset has 0", "the message names the table and both counts: " _ tText)
    Do $$$AssertEquals(..Counts(), tCounts, "every row count is unchanged")
    Do $$$AssertEquals(..Snapshot(), tSnapshot, "the record and the copy are unchanged")
}

/// AC 5 (DW-7): the product's loader rejects a row that is loaded: its created and updated times and the table's
/// count are the same after the load, and the loader reports success.
Method TestTheLoaderLeavesALoadedRowAsItIs()
{
    Set tKit = ..Bytes(##class(OcuRush.Install.Kit).LoadDir() _ "productInventory.csv")
    Set tLine1 = $Piece(tKit, $Char(10), 1), tLine2 = $Piece(tKit, $Char(10), 2)
    Set tUid = $Piece(tLine2, ",", 1)
    Set tDir = ..NewDir()
    Do ..WriteFiles(tDir, {"productInventory.csv": (tLine1 _ $Char(10) _ tLine2 _ $Char(10))})
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tBefore), "the inventory is read before")
    Set tOld = ..Find(tBefore, tUid)
    Do $$$AssertTrue($IsObject(tOld), "the row is loaded: " _ tUid)
    If '$IsObject(tOld) Return
    Set tSC = ##class(OcuRush.Product.Dataset).LoadKit(tDir, ["LoadProductInventory"])
    Do $$$AssertStatusOK(tSC, "the loader reports success")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tAfter), "the inventory is read after")
    Set tNew = ..Find(tAfter, tUid)
    Do $$$AssertTrue($IsObject(tNew), "the row is still there")
    If '$IsObject(tNew) Return
    Do $$$AssertEquals(tAfter.%Size(), tBefore.%Size(), "the table holds the same number of rows")
    Do $$$AssertEquals(tBefore.%Size(), 120, "the table holds 120 rows")
    Do $$$AssertEquals(tNew.recordCreatedTime, tOld.recordCreatedTime, "the created time is the same")
    Do $$$AssertEquals(tNew.lastUpdatedTime, tOld.lastUpdatedTime, "the updated time is the same")
}

/// The product's data API answers a page of at most the page size, so a read that fills the page is an error
/// (there may be more), a page one larger holds all 120 rows, and a name that is not letters is refused with
/// nothing sent.
Method TestListRecordsRefusesAFullPageAndABadName()
{
    Set tSC = ##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tRows, 120)
    Do $$$AssertStatusNotOK(tSC, "a read that fills the page is an error")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "a full page of 120", "the message says the page is full: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(tRows, "", "no rows are returned for a full page")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tRows, 121), "a page one larger is read")
    Do $$$AssertEquals(tRows.%Size(), 120, "the page holds all 120 rows")
    Set tSent = ..CallLogRowsSince().%Size()
    Do $$$AssertTrue(tSent > 0, "the two reads were logged")
    Set tSC = ##class(OcuRush.Product.Dataset).ListRecords("product-inventories", .tRows)
    Do $$$AssertStatusNotOK(tSC, "a name that is not letters is refused")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), tSent, "nothing was sent")
}

/// A page size above the data API's 1000 rows is refused with nothing sent, and <b>ListAllRecords</b> reads every page: the 1667 delivered trucks of the kit at day 0 come back
/// as 1667 rows with 1667 different uids, in pages of 1000 and 667.
Method TestListAllRecordsReadsEveryPageAndAPageAbove1000IsRefused()
{
    Set tSent = ..CallLogRowsSince().%Size()
    Set tSC = ##class(OcuRush.Product.Dataset).ListRecords("supplyshipments", .tCut, 1001, , {"status": "Delivered"})
    Do $$$AssertStatusNotOK(tSC, "a page of 1001 rows is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "1000", "the message names the 1000-row page of the data API")
    Do $$$AssertEquals(tCut, "", "no rows are returned for the refused page")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), tSent, "nothing was sent")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListAllRecords("supplyshipments", .tRows, , {"status": "Delivered"}), "every delivered truck is read")
    Do $$$AssertEquals(tRows.%Size(), 1667, "the read holds all 1667 delivered trucks")
    Set tIter = tRows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tUids(tRow.uid) = ""
    }
    Set tUnique = 0, tUid = ""
    For {
        Set tUid = $Order(tUids(tUid))
        Quit:tUid=""
        Set tUnique = tUnique + 1
    }
    Do $$$AssertEquals(tUnique, 1667, "their uids are all different, so no page overlapped")
    Do $$$AssertEquals(..CallLogRowsSince().%Size() - tSent, 2, "the read took two pages")
    Do $$$AssertStatusNotOK(##class(OcuRush.Product.Dataset).ListAllRecords("supplyshipments", .tFew, , {"status": "Delivered"}, 1), "a read that is still on a full page after the pages it may read is an error")
    Do $$$AssertEquals(tFew, "", "and returns no rows")
}

/// The record of <var>rows</var> (a dynamic array of data API records) whose <b>uid</b> is <var>uid</var>, or "".
ClassMethod Find(rows As %DynamicArray, uid As %String) As %DynamicObject
{
    Set tIter = rows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        If tRow.uid = uid Return tRow
    }
    Return ""
}

/// A row whose uid starts OCR- is a game row: with one written to a kit table, the kit is still loaded and its
/// counts still check.
Method TestGameRowsAreNotKitRows()
{
    Set ..Wrote = ..#GAMEUID
    Do ..DeleteRows(..GameRows())
    Set tRow = ..GameRows().%Get(0)
    Set tSC = ##class(OcuRush.Test.GatewayOpenDouble).Rest("POST", ..#DATAPATH _ tRow.path, tRow.body)
    Do $$$AssertStatusOK(tSC, "the game row is written")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tRows), "the inventory is read")
    Do $$$AssertEquals(tRows.%Size(), 121, "the table holds the kit rows and the game row")
    Do $$$AssertEquals(##class(OcuRush.Install.Kit).State(.tDetail), "loaded", "the kit is loaded: " _ tDetail)
    Do $$$AssertStatusOK(##class(OcuRush.Install.Kit).CheckCounts(), "the kit's counts check")
    Do ..DeleteRows(..GameRows())
    Set ..Wrote = ""
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tAfter), "the inventory is read after the delete")
    Do $$$AssertEquals(tAfter.%Size(), 120, "the game row is gone")
}

/// A refused activation changes nothing: after each refusal the row counts, the record and the copy are as they
/// were. A changed design (a quantity, or the id prefix) is refused because its rows are loaded, a prefix that a
/// kit uid starts with by the generator, another season because the active one's rows are loaded, and content that
/// is not there with the fault named. The work folders the refusals wrote are put back.
Method TestRefusalsChangeNothing()
{
    Set tCounts = ..Counts(), tSnapshot = ..Snapshot()
    Set tDir = ..NewDir()
    Do ..WriteContent(tDir, ..#SEASON, 61)
    Set tSC = ##class(OcuRush.Install.Installer).ActivateSeason(..#SEASON, tDir)
    Do $$$AssertStatusNotOK(tSC, "a changed design is refused")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ "changed") && (tText [ "ReloadSeason"), "the message says the design changed and what replaces rows: " _ tText)
    Do $$$AssertEquals(..Counts(), tCounts, "a changed design: every row count is unchanged")
    Do $$$AssertEquals(..Snapshot(), tSnapshot, "a changed design: the record and the copy are unchanged")
    Set tDir = ..NewDir()
    Do ..WriteContent(tDir, ..#SEASON, "", "FY")
    Set tSC = ##class(OcuRush.Install.Installer).ActivateSeason(..#SEASON, tDir)
    Do $$$AssertStatusNotOK(tSC, "a changed prefix is refused")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ "changed") && (tText [ "ReloadSeason"), "the message says the design changed and what replaces rows: " _ tText)
    Do $$$AssertEquals(..Counts(), tCounts, "a changed prefix: every row count is unchanged")
    Do $$$AssertEquals(..Snapshot(), tSnapshot, "a changed prefix: the record and the copy are unchanged")
    Do ..DeleteRows([{"path": "demandplans", "body": {"uid": "FY-DP-001"}}])
    Set tDir = ..NewDir()
    Do ..WriteContent(tDir, ..#SEASON, "", "LOC")
    Set tSC = ##class(OcuRush.Install.Installer).ActivateSeason(..#SEASON, tDir)
    Do $$$AssertStatusNotOK(tSC, "a prefix that a kit uid starts with is refused")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "a season prefix must start no kit uid", "the generator's refusal is the message: " _ tText)
    Do $$$AssertEquals(..Counts(), tCounts, "a kit prefix: every row count is unchanged")
    Do $$$AssertEquals(..Snapshot(), tSnapshot, "a kit prefix: the record and the copy are unchanged")
    Set tDir = ..NewDir()
    Do ..WriteContent(tDir, "other-season", "", "OT")
    Set tSC = ##class(OcuRush.Install.Installer).ActivateSeason("other-season", tDir)
    Do $$$AssertStatusNotOK(tSC, "another season is refused")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ ..#SEASON _ " is active", "the message names the active season: " _ tText)
    Do $$$AssertEquals(..Counts(), tCounts, "another season: every row count is unchanged")
    Do $$$AssertEquals(..Snapshot(), tSnapshot, "another season: the record and the copy are unchanged")
    Set tSC = ##class(OcuRush.Install.Installer).ActivateSeason("no-such-season", tDir)
    Do $$$AssertStatusNotOK(tSC, "content that is not there is refused")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Set tNames = ..ContentNames()
    Do $$$AssertTrue(tText [ ("no-such-season/" _ tNames.season _ " $: There is no season folder"), "the message names the fault's file, path and message: " _ tText)
    Do $$$AssertEquals(..Counts(), tCounts, "faulty content: every row count is unchanged")
    Do $$$AssertEquals(..Snapshot(), tSnapshot, "faulty content: the record and the copy are unchanged")
    Set tWork = ##class(OcuRush.Install.Kit).WorkDir() _ "season/"
    Do ##class(%File).RemoveDirectoryTree(tWork _ "other-season/")
    Do $$$AssertNotTrue(##class(%File).DirectoryExists(tWork _ "other-season/"), "the other season's work folder is removed")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the accepted copy is read")
    Do $$$AssertStatusOK(tSeason.design.%JSONExportToString(.tDesign), "the design is exported")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Generator).Generate(tDesign, ##class(OcuRush.Install.Kit).LoadDir(), tWork _ ..#SEASON, .tSummary), "the season's work folder is written again from the kept design")
    Do $$$AssertEquals(tSummary.dataset, ##class(OcuRush.Season.Active).Dataset(), "the work folder holds the recorded dataset again")
}

/// The kit report lists each manifest file with its table and the kit rows only (the season's row is not in it),
/// and the season report names the active season, its prefix and dataset, and the one table that holds season rows.
Method TestTheReportsCountKitRowsAndSeasonRowsApart()
{
    Set tWant = ""
    Set tIter = ##class(OcuRush.Install.KitManifest).Get().files.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tWant = tWant _ tEntry.file _ " " _ tEntry.table _ " " _ tEntry.rows _ $Char(10)
    }
    Do $$$AssertStatusOK(..CallText("OcuRush.Install.Kit", "Report", .tText), "the kit report is printed")
    Do $$$AssertEquals($Translate(tText, $Char(13)), tWant, "the kit report lists the 17 manifest counts")
    Do $$$AssertStatusOK(..CallText("OcuRush.Season.Active", "Report", .tSeasonText), "the season report is printed")
    Do $$$AssertEquals($Translate(tSeasonText, $Char(13)), "season " _ ..#SEASON _ " FX " _ ##class(OcuRush.Season.Active).Dataset() _ $Char(10) _ "generated SC_Data.DemandPlan 1" _ $Char(10), "the season report names the season and its one generated row")
}

/// The kit step on an instance whose kit is loaded and has a season on top of it says the kit is loaded and
/// loads nothing.
Method TestRepeatLoadStepSaysLoaded()
{
    Set tCounts = ..Counts()
    Set tSC = ..CallText("OcuRush.Install.Installer", "StepLoadKit", .tText, ##class(OcuRush.Engine.Config).Root(), ##class(OcuRush.Engine.Config).Profile())
    Do $$$AssertStatusOK(tSC, "the kit step succeeds")
    Do $$$AssertTrue(tText [ "already loaded; nothing to do", "the step says the kit is loaded: " _ tText)
    Do $$$AssertEquals(..Counts(), tCounts, "every row count is unchanged")
}

}
