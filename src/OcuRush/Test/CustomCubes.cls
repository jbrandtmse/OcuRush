/// Tests that read what the game's three cubes hold, on an installed instance: the measures (the ledger's sums,
/// the humidity's maximum), the level members (kind, account, verb, mode, peak humidity) and the default listing
/// <b>Records</b> (the record uid) of <b>OcuRushEventCube</b>, <b>OcuRushLedgerCube</b> and
/// <b>OcuRushHumidityCube</b>. The rows are written and deleted through the product's documented data API
/// (<method>OcuRush.Test.ScratchCase.DeleteRows</method>), and the cubes are rebuilt after each test; the call log
/// rows those calls make are removed after each test. Test rows have uids that start <b>OCRTEST-1-6-qa-</b> and the
/// run number <b>9161</b>, so every query filters on that run and sees no other row. The class also checks that every issue KPI
/// OcuRush defines names a cube that exists and has a listing that opens (<method>IssueKpiProblems</method>). The tests make no custom
/// object. The scratch cube classes one test compiles are deleted after every test (<method>DropScratchCubes</method>); IRIS BI keeps
/// its cached result of the drillthrough on a scratch cube, which nothing reads.
Class OcuRush.Test.CustomCubes Extends OcuRush.Test.ScratchCase
{

/// The run number every test row carries, and every query filters on.
Parameter RUN = 9161;

/// The cubes the tests read; a run on an instance where one is not built stops with a message that names it.
Method OnBeforeAllTests() As %Status
{
    Set tIter = ##class(OcuRush.Install.CustomObjects).List().cubes.%GetIterator()
    While tIter.%GetNext(, .tCube) {
        If '##class(OcuRush.Product.Cubes).LatestCubeBuild(tCube).found {
            Return $$$ERROR($$$GeneralError, "OcuRush.Test.CustomCubes needs an installed instance: the cube " _ tCube _ " was never built.")
        }
    }
    Return $$$OK
}

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// Set to 1 by a test that wrote rows, so that the clean-up deletes them and rebuilds the cubes.
Property Wrote As %Boolean;

/// Marks the call log, so that the rows the test's product calls make are removed after it.
Method OnBeforeOneTest(testname As %String) As %Status
{
    Do ..MarkCallLog()
    Return $$$OK
}

/// Deletes the test rows and rebuilds the cubes when a test wrote rows, with the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    Set tSC = $$$OK
    If ..Wrote {
        Do ..DeleteRows(..Rows())
        Set tSC = ##class(OcuRush.Product.Cubes).BuildOwnCubes(##class(OcuRush.Install.CustomObjects).List().cubes, 5, 1)
    }
    Set ..Wrote = 0
    Set tSC = $$$ADDSC(tSC, ..DropScratchCubes())
    Return $$$ADDSC(tSC, ##super(testname))
}

/// The classes of the scratch cubes a test makes, source class last: <b>ScratchNoListing</b> has no listing and <b>ScratchBadListing</b> has one that names no column.
Parameter SCRATCHCLASSES = "OcuRush.Test.ScratchNoListingCube,OcuRush.Test.ScratchBadListingCube,OcuRush.Test.ScratchCubeSource";

/// Deletes the scratch cubes' classes, and with them the cubes, when they exist. Runs after every test of this class and before a test makes them, so
/// that what a stopped run left is removed the next time this class runs. A cube that was never built has no data to remove.
ClassMethod DropScratchCubes() As %Status
{
    Set tSC = $$$OK
    For tAt = 1:1:$Length(..#SCRATCHCLASSES, ",") {
        Set tClass = $Piece(..#SCRATCHCLASSES, ",", tAt)
        If ##class(%Dictionary.ClassDefinition).%ExistsId(tClass) Set tSC = $$$ADDSC(tSC, $System.OBJ.Delete(tClass, "-d"))
    }
    Return tSC
}

/// Makes one scratch cube class named <var>class</var>: the cube <var>cube</var> over the scratch source class, with the one measure <b>Amt</b> and
/// the XML <var>listing</var> inside it ("" for no listing). The cube is never built, so it holds no data.
ClassMethod MakeScratchCube(class As %String, cube As %String, listing As %String) As %Status
{
    Set tDef = ##class(%Dictionary.ClassDefinition).%New(class)
    Set tDef.Super = "%DeepSee.CubeDefinition"
    Set tXData = ##class(%Dictionary.XDataDefinition).%New()
    Set tXData.Name = "Cube"
    Do tXData.Data.WriteLine("<cube xmlns=""http://www.intersystems.com/deepsee"" name=""" _ cube _ """ sourceClass=""OcuRush.Test.ScratchCubeSource"" countMeasureName=""Rows""><measure name=""Amt"" sourceProperty=""Amt"" aggregate=""SUM""/>" _ listing _ "</cube>")
    Do tDef.XDatas.Insert(tXData)
    Return tDef.%Save()
}

/// Makes the scratch source class and the cubes <b>ScratchNoListing</b> (no listing) and <b>ScratchBadListing</b> (a listing that names a column the
/// source does not have), and compiles them. <method>DropScratchCubes</method> removes them.
ClassMethod MakeScratchCubes() As %Status
{
    Set tSC = ..DropScratchCubes()
    If $$$ISERR(tSC) Return tSC
    Set tSource = ##class(%Dictionary.ClassDefinition).%New("OcuRush.Test.ScratchCubeSource")
    Set tSource.Super = "%Persistent"
    Set tProperty = ##class(%Dictionary.PropertyDefinition).%New()
    Set tProperty.Name = "Amt", tProperty.Type = "%Numeric"
    Do tSource.Properties.Insert(tProperty)
    Set tSC = tSource.%Save()
    If $$$ISERR(tSC) Return tSC
    Set tSC = ..MakeScratchCube("OcuRush.Test.ScratchNoListingCube", "ScratchNoListing", "")
    If $$$ISERR(tSC) Return tSC
    Set tSC = ..MakeScratchCube("OcuRush.Test.ScratchBadListingCube", "ScratchBadListing", "<listing name=""Bad"" fieldList=""NoSuchColumn""/>")
    If $$$ISERR(tSC) Return tSC
    Return $System.OBJ.Compile(..#SCRATCHCLASSES, "-d")
}

/// The rows the tests write: the data API path and the body of each. Two ledger rows and two humidity rows, so
/// that a sum differs from a maximum and from a count. The humidity peaks, 64 and 76, are below the lowest damp-air line a season may set, so no humidity KPI can raise an issue for them.
ClassMethod Rows() As %DynamicArray
{
    Set tRows = []
    Set tBase = ", ""run"": " _ ..#RUN _ ", ""day"": 1, ""gameDate"": ""2026-12-15"""
    Do tRows.%Push({"path": "rushevents", "body": ({}.%FromJSON("{""uid"": ""OCRTEST-1-6-qa-event-1"", ""kind"": ""unraised""" _ tBase _ ", ""payload"": ""{}""}"))})
    Do tRows.%Push({"path": "rushledgers", "body": ({}.%FromJSON("{""uid"": ""OCRTEST-1-6-qa-ledger-1"", ""account"": ""cash"", ""verb"": ""pay"", ""amount"": 12.5, ""units"": -3, ""sceneId"": ""OCR-9161-D1-supplier-1""" _ tBase _ "}"))})
    Do tRows.%Push({"path": "rushledgers", "body": ({}.%FromJSON("{""uid"": ""OCRTEST-1-6-qa-ledger-2"", ""account"": ""cash"", ""verb"": ""refund"", ""amount"": -2.25, ""units"": 1, ""sceneId"": ""OCR-9161-D1-supplier-1""" _ tBase _ "}"))})
    Do tRows.%Push({"path": "humidityreadings", "body": ({}.%FromJSON("{""uid"": ""OCRTEST-1-6-qa-humidity-1"", ""peakHumidity"": 64, ""mode"": ""recorded""" _ tBase _ "}"))})
    Do tRows.%Push({"path": "humidityreadings", "body": ({}.%FromJSON("{""uid"": ""OCRTEST-1-6-qa-humidity-2"", ""peakHumidity"": 76, ""mode"": ""recorded""" _ tBase _ "}"))})
    Return tRows
}

/// The lowest damp-air line a season may set: the <b>MINVAL</b> of the <b>threshold</b> of <class>OcuRush.Content.Humidity</class>, read from the class dictionary; "" when it is not there.
ClassMethod DampLineFloor() As %String
{
    Set tProperty = ##class(%Dictionary.CompiledProperty).%OpenId("OcuRush.Content.Humidity||threshold")
    Return $Select($IsObject(tProperty): tProperty.Parameters.GetAt("MINVAL"), 1: "")
}

/// Deletes any row a crashed run left, writes the rows, and builds the three cubes.
Method WriteRowsAndBuild()
{
    Set ..Wrote = 1
    Do ..DeleteRows(..Rows())
    Set tIter = ..Rows().%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Do $$$AssertStatusOK(##class(OcuRush.Test.GatewayOpenDouble).Rest("POST", ..#DATAPATH _ tRow.path, tRow.body), "written: " _ tRow.body.uid)
    }
    Do $$$AssertStatusOK(##class(OcuRush.Product.Cubes).BuildOwnCubes(##class(OcuRush.Install.CustomObjects).List().cubes, 5, 1), "the three cubes are built with the rows")
}

/// Runs <var>mdx</var> and returns the result set in <var>rs</var>.
ClassMethod Query(mdx As %String, Output rs As %DeepSee.ResultSet) As %Status
{
    Set rs = ##class(%DeepSee.ResultSet).%New()
    Set tSC = rs.%PrepareMDX(mdx)
    If $$$ISERR(tSC) Return tSC
    Return rs.%Execute()
}

/// The labels on the row axis of <var>mdx</var>, sorted (see <method>Joined</method>), since a level declares no
/// member order.
Method RowLabels(mdx As %String) As %String
{
    Set tSC = ..Query(mdx, .tRS)
    Do $$$AssertStatusOK(tSC, "the query runs: " _ mdx)
    If $$$ISERR(tSC) Return ""
    For tPos = 1:1:tRS.%GetRowCount() {
        Kill tLabel
        Do tRS.%GetOrdinalLabel(.tLabel, 2, tPos)
        Do $Increment(tFound($Get(tLabel(1))))
    }
    Return ..Joined(.tFound)
}

/// The subscripts of <var>items</var> in collation order (numbers first, by value), each as many times as its count,
/// joined with commas.
ClassMethod Joined(ByRef items) As %String
{
    Set tText = "", tKey = ""
    For {
        Set tKey = $Order(items(tKey))
        Quit:tKey=""
        For i = 1:1:items(tKey) {
            Set tText = tText _ $Select(tText = "": "", 1: ",") _ tKey
        }
    }
    Return tText
}

/// The cell values of the first row of <var>mdx</var>, joined with commas.
Method Cells(mdx As %String) As %String
{
    Set tSC = ..Query(mdx, .tRS)
    Do $$$AssertStatusOK(tSC, "the query runs: " _ mdx)
    If $$$ISERR(tSC) Return ""
    Set tText = ""
    For tCol = 1:1:tRS.%GetColumnCount() {
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tRS.%GetOrdinalValue(tCol, 1)
    }
    Return tText
}

/// Opens the default listing of <var>cube</var> for the drillthrough <b>DRILLTHROUGH SELECT FROM [&lt;cube&gt;]</b> followed by <var>filter</var> (for example
/// <b> %FILTER [Run].[Run].&amp;[9161]</b>, or "" for every row) and returns its result set in <var>list</var>, and the drillthrough's result in <var>result</var>,
/// which the caller keeps for as long as it reads <var>list</var>. Asserts nothing; the status is the drillthrough's, or the listing's when the
/// drillthrough ran. The default listing is the one the cube names, so no listing is named in the query.
ClassMethod OpenListing(cube As %String, filter As %String = "", Output list, Output result) As %Status
{
    Set list = ""
    Set tSC = ..Query("DRILLTHROUGH SELECT FROM [" _ cube _ "]" _ filter, .result)
    If $$$ISERR(tSC) Return tSC
    Return result.%GetListingResultSet(.list)
}

/// The uids on the default listing of <var>cube</var>, for the test run, sorted (see <method>Joined</method>), since
/// the listing declares no order; "" when the query fails.
Method ListingUids(cube As %String) As %String
{
    Set tSC = ..OpenListing(cube, " %FILTER [Run].[Run].&[" _ ..#RUN _ "]", .tList, .tResult)
    Do $$$AssertStatusOK(tSC, cube _ ": the drillthrough runs and its default listing opens")
    If $$$ISERR(tSC) Return ""
    While tList.%Next() {
        Do $Increment(tFound(tList.%GetData(1)))
    }
    Return ..Joined(.tFound)
}

/// The problems of the issue-raising KPI definitions <var>kpis</var> (an array like the <b>kpis</b> of
/// <method>OcuRush.Install.KpiDefinitions.List</method>, each <b>{kind, definition}</b>), as a dynamic array of plain-words entries that name the KPI;
/// empty when every entry is sound. A bad issue-raising KPI silently stops the product's minute task from raising any issue after it, so an entry
/// is sound only when it is issue-raising (<b>issueKpi</b> true), names a cube in <b>deepseeKpiSpec.cube</b> that exists, and that cube has a
/// listing: at least one listing in its metadata, a compiled <b>Listing</b> class (the table the service user reads), and a default listing that
/// opens for the unfiltered drillthrough (what the raise runs). Reads the cubes; writes nothing but IRIS BI's own cache of the drillthrough.
ClassMethod IssueKpiProblems(kpis As %DynamicArray) As %DynamicArray
{
    Set tProblems = []
    Set tIter = kpis.%GetIterator()
    While tIter.%GetNext(, .tKpi) {
        Set tDef = tKpi.%Get("definition")
        Set tName = $Select($IsObject(tDef): tDef.%Get("name"), 1: "")
        If tName = "" Set tName = "of kind " _ tKpi.%Get("kind")
        Set tSpec = $Select($IsObject(tDef): tDef.%Get("deepseeKpiSpec"), 1: "")
        Set tCube = $Select($IsObject(tSpec): tSpec.%Get("cube"), 1: "")
        If '($IsObject(tDef) && tDef.%Get("issueKpi")) Do tProblems.%Push("KPI " _ tName _ " is not issue-raising")
        If (tCube = "") || '##class(%DeepSee.Utils).%CubeExists(tCube) {
            Do tProblems.%Push("KPI " _ tName _ " names no cube that exists")
            Continue
        }
        Kill tListings
        Set tSC = ##class(%DeepSee.Utils).%GetCubeListings(tCube, .tListings)
        Set tClass = ##class(%DeepSee.Utils).%GetCubeClass(tCube)
        If $$$ISERR(tSC) || ($Order(tListings("")) = "") || '##class(%Dictionary.CompiledClass).%ExistsId(tClass _ ".Listing") {
            Do tProblems.%Push("KPI " _ tName _ " names the cube " _ tCube _ ", which has no listing")
            Continue
        }
        If $$$ISERR(..OpenListing(tCube, "", .tList, .tResult)) Do tProblems.%Push("KPI " _ tName _ " names the cube " _ tCube _ ", whose listing does not open")
    }
    Return tProblems
}

/// Rows written to the objects are readable through the cubes (the use the later stories rely on): the ledger
/// cube sums its Amount and Units, the humidity cube takes the maximum of its PeakHumidity, the levels hold the
/// rows' values as members, and each cube's default listing Records gives the record uids.
Method TestCubesReadTheirRows()
{
    Do ..WriteRowsAndBuild()
    Set tFilter = " %FILTER [Run].[Run].&[" _ ..#RUN _ "]"

    Set tLedger = "[OcuRushLedgerCube]" _ tFilter
    Do $$$AssertEquals(..Cells("SELECT {MEASURES.[Amount],MEASURES.[Units],MEASURES.[%COUNT]} ON 0 FROM " _ tLedger), "10.25,-2,2", "ledger: Amount and Units are sums over both rows, the count is 2")
    Do $$$AssertEquals(..RowLabels("SELECT MEASURES.[%COUNT] ON 0, NON EMPTY [Account].[Account].Members ON 1 FROM " _ tLedger), "cash", "ledger: the Account member")
    Do $$$AssertEquals(..RowLabels("SELECT MEASURES.[%COUNT] ON 0, NON EMPTY [Verb].[Verb].Members ON 1 FROM " _ tLedger), "pay,refund", "ledger: the Verb members")
    Do $$$AssertEquals(..RowLabels("SELECT MEASURES.[%COUNT] ON 0, NON EMPTY [Scene].[Scene].Members ON 1 FROM " _ tLedger), "OCR-9161-D1-supplier-1", "ledger: the Scene member is the sceneId")
    Do $$$AssertEquals(..ListingUids("OcuRushLedgerCube"), "OCRTEST-1-6-qa-ledger-1,OCRTEST-1-6-qa-ledger-2", "ledger: the default listing gives the uids")

    Set tHumidity = "[OcuRushHumidityCube]" _ tFilter
    Do $$$AssertEquals(..Cells("SELECT {MEASURES.[PeakHumidity],MEASURES.[%COUNT]} ON 0 FROM " _ tHumidity), "76,2", "humidity: PeakHumidity is the maximum (76, not the sum), the count is 2")
    Do $$$AssertEquals(..RowLabels("SELECT MEASURES.[%COUNT] ON 0, NON EMPTY [PeakHumidity].[PeakHumidity].Members ON 1 FROM " _ tHumidity), "64,76", "humidity: the PeakHumidity level holds the peaks")
    Set tFloor = ..DampLineFloor(), tHighest = 0, tRows = ..Rows().%GetIterator()
    While tRows.%GetNext(, .tRow) {
        If (tRow.path = "humidityreadings") && (tRow.body.peakHumidity > tHighest) Set tHighest = tRow.body.peakHumidity
    }
    Do $$$AssertTrue((tFloor '= "") && (tHighest > 0) && (tHighest < tFloor), "humidity: every test peak, the highest being " _ tHighest _ ", is below the lowest damp-air line a season may set, so no season's humidity KPI raises an issue for them (the floor is " _ tFloor _ ")")
    Do $$$AssertEquals(..RowLabels("SELECT MEASURES.[%COUNT] ON 0, NON EMPTY [Mode].[Mode].Members ON 1 FROM " _ tHumidity), "recorded", "humidity: the Mode member")
    Do $$$AssertEquals(..ListingUids("OcuRushHumidityCube"), "OCRTEST-1-6-qa-humidity-1,OCRTEST-1-6-qa-humidity-2", "humidity: the default listing gives the uids")

    Set tEvent = "[OcuRushEventCube]" _ tFilter
    Do $$$AssertEquals(..Cells("SELECT MEASURES.[%COUNT] ON 0 FROM " _ tEvent), "1", "event: the count is 1")
    Do $$$AssertEquals(..RowLabels("SELECT MEASURES.[%COUNT] ON 0, NON EMPTY [Kind].[Kind].Members ON 1 FROM " _ tEvent), "unraised", "event: the Kind member")
    Do $$$AssertEquals(..ListingUids("OcuRushEventCube"), "OCRTEST-1-6-qa-event-1", "event: the default listing gives the uid")
}

/// Every issue-raising KPI OcuRush defines names a cube that exists and has a listing that opens (tracker issue 39: one bad issue KPI stops the product's
/// minute task): the three KPIs of <method>OcuRush.Install.KpiDefinitions.List</method> have no problem and name cubes OcuRush's custom objects list, and the
/// check reports a cube that does not exist, a definition with no cube spec, and a KPI that is not issue-raising, the last naming its KPI.
Method TestEveryIssueKpiNamesACubeWithAListing()
{
    Set tKpis = ##class(OcuRush.Install.KpiDefinitions).List().kpis
    Do $$$AssertEquals(tKpis.%Size(), 3, "three issue KPIs are defined")
    Set tProblems = ..IssueKpiProblems(tKpis)
    Do $$$AssertEquals(tProblems.%Size(), 0, "no issue KPI has a problem: " _ tProblems.%ToJSON())
    Set tOurs = ##class(OcuRush.Install.CustomObjects).List().cubes, tOutside = 0
    Set tIter = tKpis.%GetIterator()
    While tIter.%GetNext(, .tKpi) {
        Set tCube = tKpi.definition.deepseeKpiSpec.cube
        Set tFound = 0, tCubes = tOurs.%GetIterator()
        While tCubes.%GetNext(, .tOwn) {
            If tOwn = tCube Set tFound = 1
        }
        If 'tFound Set tOutside = tOutside + 1
    }
    Do $$$AssertEquals(tOutside, 0, "every issue KPI names one of OcuRush's own cubes")
    Set tGood = {"kind": "expiry", "definition": {"name": "OcuRushFixtureGood", "issueKpi": true, "deepseeKpiSpec": {"cube": "OcuRushEventCube"}}}
    Set tNoCube = {}.%FromJSON(tGood.%ToJSON())
    Set tNoCube.definition.name = "OcuRushFixtureNoCube"
    Set tNoCube.definition.deepseeKpiSpec.cube = "OcuRushNoSuchCube"
    Set tNoSpec = {}.%FromJSON(tGood.%ToJSON())
    Set tNoSpec.definition.name = "OcuRushFixtureNoSpec"
    Do tNoSpec.definition.%Remove("deepseeKpiSpec")
    Set tQuiet = {}.%FromJSON(tGood.%ToJSON())
    Set tQuiet.definition.name = "OcuRushFixtureNotRaising"
    Do tQuiet.definition.%Set("issueKpi", 0, "boolean")
    Do $$$AssertEquals(..IssueKpiProblems([(tGood)]).%Size(), 0, "a sound fixture has no problem")
    Set tBad = ..IssueKpiProblems([(tNoCube), (tNoSpec), (tQuiet)]).%ToJSON()
    Do $$$AssertTrue(tBad [ "KPI OcuRushFixtureNoCube names no cube that exists", "a cube that does not exist is reported with its KPI named")
    Do $$$AssertTrue(tBad [ "KPI OcuRushFixtureNoSpec names no cube that exists", "a definition with no cube spec is reported with its KPI named")
    Do $$$AssertTrue(tBad [ "KPI OcuRushFixtureNotRaising is not issue-raising", "a KPI that is not issue-raising is reported with its KPI named")
    Do $$$AssertEquals(..IssueKpiProblems([(tNoCube), (tNoSpec), (tQuiet)]).%Size(), 3, "each fixture is reported once")
}

/// An issue KPI whose cube exists but has no listing, and one whose cube has a listing that does not open, are each reported with the KPI and the cube named
/// (tracker issue 39). The product has no such cube, so the test makes two scratch cubes over a scratch class, never builds them, and removes them again;
/// the clean-up after every test removes them too.
Method TestAnIssueKpiWithNoListingOrOneThatDoesNotOpenIsReported()
{
    Set tSC = ..MakeScratchCubes()
    Do $$$AssertStatusOK(tSC, "the scratch cubes are made")
    If $$$ISERR(tSC) Return
    Do $$$AssertTrue(##class(%DeepSee.Utils).%CubeExists("ScratchNoListing") && ##class(%DeepSee.Utils).%CubeExists("ScratchBadListing"), "both scratch cubes exist")
    Set tBase = {"kind": "expiry", "definition": {"name": "OcuRushFixtureNoListing", "issueKpi": true, "deepseeKpiSpec": {"cube": "ScratchNoListing"}}}
    Set tBad = {}.%FromJSON(tBase.%ToJSON())
    Set tBad.definition.name = "OcuRushFixtureBadListing"
    Set tBad.definition.deepseeKpiSpec.cube = "ScratchBadListing"
    Set tProblems = ..IssueKpiProblems([(tBase), (tBad)])
    Do $$$AssertEquals(tProblems.%Size(), 2, "each of the two fixtures is reported once")
    Set tText = tProblems.%ToJSON()
    Do $$$AssertTrue(tText [ "KPI OcuRushFixtureNoListing names the cube ScratchNoListing, which has no listing", "a cube with no listing is reported with its KPI and cube named")
    Do $$$AssertTrue(tText [ "KPI OcuRushFixtureBadListing names the cube ScratchBadListing, whose listing does not open", "a cube whose listing does not open is reported with its KPI and cube named")
    Do $$$AssertStatusOK(..DropScratchCubes(), "the scratch cubes are removed")
    Do $$$AssertNotTrue(##class(%DeepSee.Utils).%CubeExists("ScratchNoListing") || ##class(%DeepSee.Utils).%CubeExists("ScratchBadListing"), "neither scratch cube exists any more")
    Do $$$AssertNotTrue(##class(%Dictionary.ClassDefinition).%ExistsId("OcuRush.Test.ScratchCubeSource"), "the scratch source class is gone")
}

}
