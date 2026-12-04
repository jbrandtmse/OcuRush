/// Pins the season activation (AD-4) on an installed instance whose active season is <b>fixture-3day</b>: the
/// record and the accepted copy, the day-0 inventory figures read through the product's data API against a
/// reference computed from the kit's file, an activation that finds its rows loaded and loads nothing, the
/// product's loader leaving a loaded row as it is, a game row that is not a kit row, the refusals that change
/// nothing, and the repeat kit step. The active fixture is the installed environment's starting state, like the
/// loaded kit: no test leaves it changed. The content file names the refusal tests write are in the XData block
/// <b>Names</b>.
Class OcuRush.Test.SeasonActivation Extends OcuRush.Test.ScratchCase
{

/// The id of the season every test expects to be active.
Parameter SEASON = "fixture-3day";

/// The uid of the game row the test <method>TestGameRowsAreNotKitRows</method> writes.
Parameter GAMEUID = "OCR-0-T-1";

XData Names [ MimeType = application/json ]
{
    {"art": "art-ids.json", "season": "season.json"}
}

/// The uid of the row the running test may have written to the inventory table, or "".
Property Wrote As %String;

/// The active season's record as the running test found it, restored after the test when it holds anything.
Property Saved As %String [ MultiDimensional ];

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The tests need the installed instance with the fixture active; any other instance stops here with a message
/// that says what is missing.
Method OnBeforeAllTests() As %Status
{
    If ##class(OcuRush.Season.Active).Id() '= ..#SEASON {
        Return $$$ERROR($$$GeneralError, "OcuRush.Test.SeasonActivation needs an installed instance whose active season is " _ ..#SEASON _ "; the active season is '" _ ##class(OcuRush.Season.Active).Id() _ "'.")
    }
    Return $$$OK
}

/// Marks the call log, so that the rows the test's product calls make are removed after it.
Method OnBeforeOneTest(testname As %String) As %Status
{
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
    Do $$$AssertEquals(tCopy.sceneObjects.Count(), 2, "the copy holds the two scenes")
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
    Do $$$AssertEquals(##class(OcuRush.Install.Kit).State(.tDetail), "loaded", "the kit counts as loaded: " _ tDetail)
}

/// AC 3: the inventory figures read through the product's data API at day 0 equal the reference computed from the
/// kit's file, and the reference is the published figures.
Method TestDayZeroEqualsTheKit()
{
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the accepted copy is read")
    Set tZero = tSeason.dayZero
    Set tZeroH = $ZDateH(tZero, 3), tEndH = tZeroH + 21
    Set tSC = ##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tRows)
    Do $$$AssertStatusOK(tSC, "the inventory is read through the data API")
    If $$$ISERR(tSC) Return
    Set tUnits = 0, tLots = 0, tExpiredLots = 0, tExpiredUnits = 0, tSoonLots = 0, tSoonUnits = 0
    Set tIter = tRows.%GetIterator()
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
    Set tReference = {}.%FromJSON(..Reference(##class(OcuRush.Install.Kit).KitDir() _ "productInventory.csv", tZero))
    Do $$$AssertEquals(tUnits _ " units in " _ tLots _ " lots", tReference.units _ " units in " _ tReference.lots _ " lots", "the units and lots equal the reference")
    Do $$$AssertEquals(tExpiredLots _ " expired lots with " _ tExpiredUnits, tReference.expiredLots _ " expired lots with " _ tReference.expiredUnits, "the expired lots equal the reference")
    Do $$$AssertEquals(tSoonLots _ " lots with " _ tSoonUnits, tReference.soonLots _ " lots with " _ tReference.soonUnits, "the lots expiring within 21 days equal the reference")
    Set tCount = 0, tItem = ""
    For {
        Set tItem = $Order(tItems(tItem))
        Quit:tItem=""
        Set tCount = tCount + 1
    }
    Do $$$AssertEquals(tCount, tReference.items, "the item count equals the reference")
    Set tWant = 0, tIter = tReference.next.%GetIterator()
    While tIter.%GetNext(.tItem, .tUid) {
        Set tWant = tWant + 1
        Do $$$AssertEquals($List($Get(tNext(tItem), $ListBuild("")), 1), tUid, "the next-expiring lot of " _ tItem)
    }
    Set tHave = 0, tItem = ""
    For {
        Set tItem = $Order(tNext(tItem))
        Quit:tItem=""
        Set tHave = tHave + 1
    }
    Do $$$AssertEquals(tHave, tWant, "no item has a next-expiring lot that the reference lacks")
    Do $$$AssertEquals(tReference.units _ "|" _ tReference.lots _ "|" _ tReference.expiredLots _ "|" _ tReference.expiredUnits _ "|" _ tReference.soonLots _ "|" _ tReference.soonUnits _ "|" _ tReference.items, "122783|120|8|5091|54|64569|16", "the reference is the published figures")
    Do $$$AssertEquals(tWant, 16, "all 16 items have a next-expiring lot")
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

/// A season whose rows are loaded in some tables but not as generated is refused with the table named, and
/// nothing changes.
Method TestRefusesAPartlyLoadedSeason()
{
    Set tUid = "FX-T-1"
    Set ..Wrote = tUid
    Do ..DeleteRows(..RowsFor(tUid))
    Set tRow = ..RowsFor(tUid).%Get(0)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("POST", ..#DATAPATH _ tRow.path, tRow.body), "the stray season row is written")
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
    Do ..MarkCallLog()
    Set tSC = ##class(OcuRush.Product.Dataset).ListRecords("product-inventories", .tRows)
    Do $$$AssertStatusNotOK(tSC, "a name that is not letters is refused")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "nothing was sent")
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
    Set tSC = ##class(OcuRush.Product.Gateway).Rest("POST", ..#DATAPATH _ tRow.path, tRow.body)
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

/// The content folder of a scratch copy of the active season written to <var>dir</var>: its art id list, its
/// season file with <var>id</var> and the design change <var>quantity</var> (when not "") and <var>prefix</var>
/// (when not ""), and its scenes. The file names come from the XData block <b>Names</b>.
Method WriteContent(dir As %String, id As %String, quantity As %Integer = "", prefix As %String = "")
{
    Set tNames = {}.%FromJSON(##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||Names").Data)
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the accepted copy is read")
    Do $$$AssertStatusOK(tSeason.%JSONExportToString(.tJSON), "the season is exported")
    Set tObject = {}.%FromJSON(tJSON)
    Do tObject.%Set("id", id)
    If quantity '= "" Do tObject.design.forecasts.%Get(0).%Set("quantity", quantity)
    If prefix '= "" Do tObject.design.%Set("idPrefix", prefix)
    Set tFiles = {}, tArt = []
    Do tFiles.%Set(id _ "/" _ tNames.season, tObject)
    For i = 1:1:tSeason.sceneObjects.Count() {
        Set tScene = tSeason.sceneObjects.GetAt(i)
        Do $$$AssertStatusOK(tScene.%JSONExportToString(.tSceneJSON), "scene " _ tScene.id _ " is exported")
        Do tFiles.%Set(id _ "/scenes/" _ tScene.id _ ".json", {}.%FromJSON(tSceneJSON))
        If '$Data(tSeen(tScene.art)) Do tArt.%Push(tScene.art)
        Set tSeen(tScene.art) = ""
    }
    Do tFiles.%Set(tNames.art, tArt)
    Do ..WriteFiles(dir, tFiles)
}

/// A refused activation changes nothing: after each refusal the row counts, the record and the copy are as they
/// were. A changed design is refused because its rows are loaded, another season because the active one's rows
/// are loaded, and content that is not there with the fault named.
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
    Do $$$AssertTrue(tText [ "no-such-season/", "the message names the season's folder: " _ tText)
    Do $$$AssertEquals(..Counts(), tCounts, "faulty content: every row count is unchanged")
    Do $$$AssertEquals(..Snapshot(), tSnapshot, "faulty content: the record and the copy are unchanged")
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
