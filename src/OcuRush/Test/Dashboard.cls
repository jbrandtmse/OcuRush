/// Tests of the warehouse dashboard (Story 7.1, contest task 4, AD-14; <class>OcuRush.BI.Dashboard</class> and the KPI classes under OcuRush.BI) on an installed instance
/// whose active season is <b>fixture-3day</b>: the library holds the dashboard with its six widgets, each over its KPI and labeled with the cube it comes from, and the KPIs
/// give the figures an independent read gives (the product's own supplier KPI, a direct MDX count, the stock the product's data API lists at the game date, the scene row of the
/// day's humidity issue); the share is the product's ceiling; the score is the season's start plus the ledger cube; the installer's step reports <b>unchanged</b> on a second run and
/// leaves one definition. Each test starts from a reset game and the reset puts back what it changed.
Class OcuRush.Test.Dashboard Extends OcuRush.Test.GameCase
{

/// The late sales orders (<b>latestDeliveryVsRequested</b> <b>Late</b>) of the supplied kit, as measured on a fresh install (platform fact M6).
Parameter LATEORDERS = 1715;

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The widgets the dashboard must hold, as <b>name|KPI|KPI class|properties|words of the widget's title</b>, one per line: the title names the cube the figure comes from, and each
/// of the words, separated by semicolons, must be in it.
XData Widgets [ MimeType = text/plain ]
{
Score|OcuRushWarehouseScore|OcuRush.BI.ScoreKpi|Score,Start,Ledger|OcuRushLedgerCube
LateOrders|OcuRushWarehouseLateOrders|OcuRush.BI.LateOrdersKpi|Orders|the product's count;SalesOrderCube
SupplierOnTime|OcuRushWarehouseSupplierOnTime|OcuRush.BI.SupplierKpi|Share,OnTime,Delivered,Note|OcuRushSupplierOnTime;rounded up;SupplyShipmentCube
Expiring|OcuRushWarehouseExpiring|OcuRush.BI.ExpiringKpi|Percent,Expiring,OnHand,AsOf,Note|OcuRushStockCube
Humidity|OcuRushWarehouseHumidity|OcuRush.BI.HumidityKpi|Peak,Mode,Line,Issue|a game rule;OcuRushHumidityCube
Revenue|OcuRushWarehouseRevenue|OcuRush.BI.RevenueKpi|Revenue|open orders included;SalesOrderLineCube
}

/// The lines of the XData block <b>Widgets</b>, as an array subscripted by the widget's name: <b>kpi|class|properties|words</b>.
ClassMethod Expected(Output expected)
{
    Kill expected
    Set tXData = ##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||Widgets")
    Set tText = tXData.Data.Read(tXData.Data.Size)
    For i = 1:1:$Length(tText, $Char(10)) {
        Set tLine = $ZStrip($Piece(tText, $Char(10), i), "<>C")
        If tLine '= "" Set expected($Piece(tLine, "|", 1)) = $Piece(tLine, "|", 2, 5)
    }
}

/// The values of the KPI <var>kpi</var> (class <var>class</var>) for the properties <var>properties</var> (comma separated) and the series name, one row for each series, as
/// <b>$List</b>s in <var>rows</var>, subscripted from 1; the status of the read is returned.
ClassMethod Values(class As %String, kpi As %String, properties As %String, Output rows) As %Status
{
    Kill rows
    Return $ClassMethod(class, "%GetKPIValueArray", kpi, .rows, $ListFromString(properties, ",") _ $ListBuild("%series"), "")
}

/// A direct MDX count or sum: the first cell of <var>mdx</var>, 0 when the cube is empty.
ClassMethod Cell(mdx As %String) As %Numeric
{
    Set tRS = ##class(%DeepSee.ResultSet).%New()
    $$$ThrowOnError(tRS.%PrepareMDX(mdx))
    $$$ThrowOnError(tRS.%Execute())
    Return +tRS.%GetOrdinalValue(1, 1)
}

/// The dashboard is in the library with six widgets, each over its KPI and each title naming the figure's source; every KPI answers at day 0, and its figures are the independent
/// read's: the score is the season's starting score (an empty ledger), the supplier figures are the product's own KPI over all suppliers (the one the board reads), the late
/// orders are a direct count of <b>SalesOrderCube</b>'s <b>Late</b> members, the revenue rows add up to the cube's total, the humidity says there is no reading yet and names the season's line.
Method TestTheDashboardShowsTheSixFigures()
{
    Do $$$AssertStatusOK(##class(OcuRush.BI.Dashboard).Install(), "the dashboard is installed")
    Set tItem = ##class(%DeepSee.UserLibrary.Utils).%OpenFolderItem(##class(OcuRush.BI.Dashboard).#NAME)
    If '$$$AssertTrue($IsObject(tItem), "the library holds the dashboard") Return
    Do ..Expected(.tExpected)
    Do $$$AssertEquals(tItem.widgets.Count(), 6, "the dashboard has six widgets")
    For i = 1:1:tItem.widgets.Count() {
        Set tWidget = tItem.widgets.GetAt(i)
        Set tWidgets(tWidget.name) = tWidget
    }
    Set tName = ""
    For {
        Set tName = $Order(tExpected(tName), 1, tLine)
        Quit:tName=""
        Set tKpi = $Piece(tLine, "|", 1), tClass = $Piece(tLine, "|", 2), tProperties = $Piece(tLine, "|", 3), tWords = $Piece(tLine, "|", 4)
        If '$$$AssertTrue($Data(tWidgets(tName)), "the dashboard has the widget " _ tName) Continue
        Do $$$AssertEquals(tWidgets(tName).dataSource, tKpi _ ".kpi", tName _ ": the widget is over its KPI")
        For j = 1:1:$Length(tWords, ";") {
            Do $$$AssertTrue(tWidgets(tName).title [ $Piece(tWords, ";", j), tName _ ": the title says '" _ $Piece(tWords, ";", j) _ "': " _ tWidgets(tName).title)
        }
        If tName = "Expiring" Do $$$AssertTrue(tWidgets(tName).title [ ("within " _ ##class(OcuRush.Engine.Lots).#MINDAYS _ " days of the game date"), "the Expiring title names the window of Lots: " _ tWidgets(tName).title)
        Do $$$AssertStatusOK(..Values(tClass, tKpi, tProperties, .tRows), tName _ ": the KPI answers")
        Do $$$AssertTrue($Data(tRows(1)), tName _ ": the KPI has a series: " _ $Order(tRows(""), -1))
        If $Data(tRows(1)) Set tRow(tName) = tRows(1)
    }
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the season is read")
    Do $$$AssertEquals($ListToString($List(tRow("Score"), 1, 3), "|"), tSeason.rules.score.start _ "|" _ tSeason.rules.score.start _ "|0", "the score at day 0 is the starting score, from an empty ledger")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).Overall(.tShare), "the product's supplier KPI is read")
    Do $$$AssertEquals($ListToString($List(tRow("SupplierOnTime"), 1, 4), "|"), tShare.value _ "|" _ tShare.onTime _ "|" _ tShare.delivered _ "|", "the supplier figures are the product's own: share, on time and delivered, and no note")
    Do $$$AssertEquals($List(tRow("LateOrders"), 1), ..Cell("SELECT {[Measures].[%COUNT]} ON 0 FROM [SalesOrderCube] %FILTER [latestDeliveryVsRequested].[H1].[status].&[Late]"), "the late orders are the cube's Late count")
    Do $$$AssertTrue($List(tRow("LateOrders"), 1) > 0, "and there are some")
    Do $$$AssertStatusOK(..Values("OcuRush.BI.RevenueKpi", "OcuRushWarehouseRevenue", "Revenue", .tRevenue), "the revenue KPI is read again")
    Set tSum = 0, tRows = 0, tKey = ""
    For {
        Set tKey = $Order(tRevenue(tKey), 1, tValue)
        Quit:tKey=""
        Set tSum = tSum + $List(tValue, 1), tRows = tRows + 1
    }
    Do $$$AssertTrue(tRows > 1, "the revenue has a row for each product: " _ tRows)
    Do $$$AssertEquals($Number(tSum, 2), $Number(..Cell("SELECT {[Measures].[lineValue]} ON 0 FROM [SalesOrderLineCube]"), 2), "the revenue rows add up to the cube's total")
    Do $$$AssertEquals($List(tRow("Humidity"), 1) _ "|" _ $List(tRow("Humidity"), 3) _ "|" _ $List(tRow("Humidity"), 4), ##class(OcuRush.BI.HumidityKpi).#NOREADING _ "|" _ tSeason.rules.humidity.threshold _ "|" _ ##class(OcuRush.BI.HumidityKpi).#NOREADING, "at day 0 the humidity says there is no reading yet and names the season's line")
}

/// The late orders and the revenue are compared with the product's own records, not with the cube they come from: the revenue rows add up, to the cent, to the <b>value</b> of every sales
/// order line the product's data API lists; the product's three delivery statuses (<b>Late</b>, <b>OnTime</b>, <b>Unknown</b>) cover every sales order the data API lists, and the late
/// count is <parameter>LATEORDERS</parameter>, the count measured on the supplied kit's sales orders (platform fact M6; the kit's files are pinned by hash, and the game changes no sales order).
Method TestLateOrdersAndRevenueMatchTheProductsRecords()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListAllRecords("salesorderlines", .tLines), "the sales order lines are listed")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListAllRecords("salesorders", .tOrders), "the sales orders are listed")
    If '$IsObject(tLines) || '$IsObject(tOrders) Return
    Set tValue = 0, tIter = tLines.%GetIterator()
    While tIter.%GetNext(, .tLine) {
        Set tValue = tValue + tLine.value
    }
    Do $$$AssertTrue(tLines.%Size() > 1000, "the product lists the kit's lines: " _ tLines.%Size())
    Do $$$AssertStatusOK(..Values("OcuRush.BI.RevenueKpi", "OcuRushWarehouseRevenue", "Revenue", .tRevenue), "the revenue KPI is read")
    Set tSum = 0, tKey = ""
    For {
        Set tKey = $Order(tRevenue(tKey), 1, tRow)
        Quit:tKey=""
        Set tSum = tSum + $List(tRow, 1)
    }
    Do $$$AssertEquals($Number(tSum, 2), $Number(tValue, 2), "the revenue rows add up to the value of the product's sales order lines, to the cent")
    Do $$$AssertStatusOK(..Values("OcuRush.BI.LateOrdersKpi", "OcuRushWarehouseLateOrders", "Orders", .tLate), "the late orders KPI is read")
    Do $$$AssertEquals($List(tLate(1), 1), ..#LATEORDERS, "the late sales orders are the count measured on the kit's orders")
    Set tAll = ..Cell("SELECT {[Measures].[%COUNT]} ON 0 FROM [SalesOrderCube]")
    Do $$$AssertEquals(tAll, tOrders.%Size(), "the product's cube holds every sales order the product lists")
    Do $$$AssertTrue(($List(tLate(1), 1) > 0) && ($List(tLate(1), 1) < tAll), "and the late ones are some of them, not none and not all")
}

/// The installer's step prints <b>ready</b> when the library lacks the dashboard and <b>unchanged</b> when it holds it as the class gives it, on a second run and also after a run
/// that changed nothing; a dashboard that was edited is put back (<b>ready</b>); and the library holds one definition under the name throughout.
Method TestStepDashboardRunsTwice()
{
    Set tRoot = ##class(OcuRush.Engine.Config).Root(), tProfile = ##class(OcuRush.Engine.Config).Profile(), tName = ##class(OcuRush.BI.Dashboard).#NAME
    Do $$$AssertStatusOK(##class(%DeepSee.UserLibrary.Utils).%DeleteFolderItem(tName), "the dashboard is taken out of the library")
    Do $$$AssertEquals(..Items(tName), 0, "the library holds none")
    Do $$$AssertStatusOK(..CallText("OcuRush.Install.Installer", "StepDashboard", .tText, tRoot, tProfile), "the first run succeeds")
    Do $$$AssertEquals($ZStrip(tText, "<>C"), "Dashboard: " _ tName _ " ready", "and says ready")
    Do $$$AssertEquals(..Items(tName), 1, "the library holds one")
    Do $$$AssertStatusOK(..CallText("OcuRush.Install.Installer", "StepDashboard", .tText, tRoot, tProfile), "the second run succeeds")
    Do $$$AssertEquals($ZStrip(tText, "<>C"), "Dashboard: unchanged (" _ tName _ ")", "and says unchanged")
    Do $$$AssertEquals(..Items(tName), 1, "the library still holds one")
    Set tItem = ##class(%DeepSee.UserLibrary.Utils).%OpenFolderItem(tName)
    Set tItem.title = "Edited"
    Do $$$AssertStatusOK(tItem.%Save(), "the dashboard is edited")
    Do $$$AssertStatusOK(..CallText("OcuRush.Install.Installer", "StepDashboard", .tText, tRoot, tProfile), "the run after the edit succeeds")
    Do $$$AssertEquals($ZStrip(tText, "<>C"), "Dashboard: " _ tName _ " ready", "and puts it back")
    Do $$$AssertEquals(##class(%DeepSee.UserLibrary.Utils).%OpenFolderItem(tName).title, "The warehouse", "the title is the class's")
    Do $$$AssertEquals(..Items(tName), 1, "the library holds one")
}

/// The number of items the library holds under the full name <var>name</var>.
ClassMethod Items(name As %String) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM %DeepSee_UserLibrary.FolderItem WHERE fullName = ?", name)
    Return $Select(tRS.%Next(): +tRS.%GetData(1), 1: 0)
}

/// The supplier figure's share is the product's whole percent: the ceiling of 100 * on time / delivered, not a rounding. The figures of the product's own six suppliers and its total, as
/// measured, and a half that rounds down; with no delivered shipment there is no number.
Method TestTheShareIsTheProductsCeiling()
{
    Set tCases = $ListBuild("247|276|90", "186|292|64", "240|259|93", "287|304|95", "159|267|60", "262|269|98", "1381|1667|83", "1|2|50", "1|3|34", "0|5|0", "5|5|100")
    For i = 1:1:$ListLength(tCases) {
        Set tCase = $List(tCases, i)
        Do $$$AssertEquals(##class(OcuRush.BI.Figures).Share($Piece(tCase, "|", 1), $Piece(tCase, "|", 2)), $Piece(tCase, "|", 3), $Piece(tCase, "|", 1) _ " of " _ $Piece(tCase, "|", 2) _ " is " _ $Piece(tCase, "|", 3) _ " percent")
    }
    Do $$$AssertEquals(##class(OcuRush.BI.Figures).Share(0, 0), "", "no delivered shipment, no number")
    Do $$$AssertEquals(##class(OcuRush.BI.SupplierKpi).Note(""), ##class(OcuRush.BI.Figures).#NOSHARE, "and the figure's note says why")
    Do $$$AssertEquals(##class(OcuRush.BI.SupplierKpi).Note(0), "", "a share of 0 is a number and has no note")
    Do $$$AssertEquals(##class(OcuRush.BI.Figures).Percent(1, 0), "", "and no share of an empty stock either")
    Do $$$AssertEquals(##class(OcuRush.BI.Figures).Percent(64569, 122783), 52.6, "a share to one decimal")
}

/// The score the dashboard shows is the season's starting score plus the sum of the ledger cube's <b>Amount</b>, by the board's own rule: with an empty ledger it is the starting
/// score, and with a ledger line written to the product and the cube rebuilt it is the starting score plus the line, to the cent.
Method TestTheScoreIsStartPlusTheLedgerCube()
{
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the season is read")
    Set tStart = tSeason.rules.score.start
    Do ##class(OcuRush.BI.ScoreKpi).Read(.tReadStart, .tTotal, .tScore)
    Do $$$AssertEquals(tReadStart _ "|" _ tTotal _ "|" _ tScore, tStart _ "|0|" _ tStart, "an empty ledger gives the starting score")
    Do ..PlayDayOne()
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tGame = ##class(OcuRush.Store.Game).Current()
    Set tUid = "OCR-" _ tRun _ "-D1-dashboard-L1"
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).InsertLedger(tUid, tRun, 1, tGame.Date, "OCR-" _ tRun _ "-D1-dashboard-1", "dashboard", "dashboard", "sales", 1234.56, "", "{}"), "a ledger line of 1,234.56 is written")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes([(##class(OcuRush.Engine.Board).#CUBE)]), "the ledger cube is rebuilt")
    Do ##class(OcuRush.BI.ScoreKpi).Read(.tReadStart, .tTotal, .tScore)
    Do $$$AssertEquals(tTotal _ "|" _ tScore, "1234.56|" _ $Number(tStart + 1234.56, 2), "the score is the starting score plus the line")
    Do $$$AssertStatusOK(..Values("OcuRush.BI.ScoreKpi", "OcuRushWarehouseScore", "Score,Ledger", .tRows), "and the KPI answers the same")
    Do $$$AssertEquals($ListToString($List(tRows(1), 1, 2), "|"), $Number(tStart + 1234.56, 2) _ "|1234.56", "its score and ledger total are those")
}

/// The share of stock that expires soon moves with the game date and uses the rule's window: units on hand that expire after the game date and not after the game date plus
/// <parameter>OcuRush.Engine.Lots.MINDAYS</parameter> days, over all units on hand, both counting only lots with some quantity, as the product's lot list gives them at the game date. At
/// day 0 and, after the game moved to day 1 and the cube was rebuilt, at day 1's date, the KPI gives the reference's units, total and percent to one decimal. The window and
/// the date are the pure method's: a lot that expires on the game date is out, one that expires on the last day is in.
Method TestTheExpiringShareUsesTheGameDate()
{
    Set tAtDayZero = ..AssertAgainstReference("day 0: ")
    Do ..PlayDayOne()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).BuildDashboardCubes(), "the dashboard's cubes are rebuilt at day 1")
    Set tAtDayOne = ..AssertAgainstReference("day 1: ")
    Do $$$AssertTrue(tAtDayZero + tAtDayOne > 0, "some units expire in the window at one of the two dates, so the figure is not an empty sum: " _ tAtDayZero _ " and " _ tAtDayOne)
    Do ..AssertWindowEdges()
}

/// The window's edges, from one fixed game date and <parameter>OcuRush.Engine.Lots.MINDAYS</parameter>: units that expire on the game date, the day after, the game date plus the days and
/// that plus one. <method>OcuRush.BI.Figures.ExpiringUnits</method> counts the second and the third only, which is the units after the game date less the units of the lots
/// <method>OcuRush.Engine.Lots.Good</method> keeps, and no lot of the four is good except the last.
Method AssertWindowEdges()
{
    Set tToday = "2026-12-11", tDays = ##class(OcuRush.Engine.Lots).#MINDAYS
    Set tFirst = $ZDate($ZDateH(tToday, 3) + 1, 3), tEdge = $ZDate($ZDateH(tToday, 3) + tDays, 3), tPast = $ZDate($ZDateH(tToday, 3) + tDays + 1, 3)
    Kill tByDate
    Set tByDate(tToday) = 5, tByDate(tFirst) = 7, tByDate(tEdge) = 11, tByDate(tPast) = 13
    Set tLots = [], tAfter = 0, tDate = ""
    For {
        Set tDate = $Order(tByDate(tDate), 1, tUnits)
        Quit:tDate=""
        Do tLots.%Push({"uid": ("L" _ tDate), "productId": "P1", "siteLocationId": "W1", "quantity": (tUnits), "expirationDate": (tDate)})
        If tDate ] tToday Set tAfter = tAfter + tUnits
    }
    Set tGoodUnits = 0, tIter = ##class(OcuRush.Engine.Lots).Good(tLots, "P1", tToday).%GetIterator()
    While tIter.%GetNext(, .tLot) {
        Set tGoodUnits = tGoodUnits + tLot.quantity
    }
    Do $$$AssertEquals(tGoodUnits, 13, "only the lot that expires after the game date plus the days is good")
    Do $$$AssertEquals(##class(OcuRush.BI.Figures).ExpiringUnits(.tByDate, tToday, tDays), 18, "units after the game date up to the last day of the window count: the day after and the last day, not the game date or the day beyond")
    Do $$$AssertEquals(##class(OcuRush.BI.Figures).ExpiringUnits(.tByDate, tToday), tAfter - tGoodUnits, "and that is the units after the game date less the units of the good lots")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).IsGood(tEdge, tToday), 0, "a lot that expires on the last day of the window is not good")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).IsGood(tPast _ "T00:00:00Z", tToday), 1, "one that expires the day after is good, from the date of a date-time")
}

/// Asserts that the KPI's expiring units, units on hand and percent are the reference's, computed here from the product's lot list at the game date: the units that expire after that date less the units of the lots <method>OcuRush.Engine.Lots.Good</method> keeps, part by part; and that the KPI shows that date and its note.
/// Returns the reference's expiring units.
Method AssertAgainstReference(label As %String) As %Numeric
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tLots, 1000), label _ "the lots are listed")
    Set tToday = ##class(OcuRush.Engine.Clock).Today()
    Set tAfter = 0, tOnHand = 0, tIter = tLots.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        If +tLot.quantity <= 0 Continue
        Set tOnHand = tOnHand + tLot.quantity
        Set tParts(tLot.productId) = ""
        If $Extract(tLot.expirationDate, 1, 10) ] tToday Set tAfter = tAfter + tLot.quantity
    }
    Set tGoodUnits = 0, tPart = ""
    For {
        Set tPart = $Order(tParts(tPart))
        Quit:tPart=""
        Set tGoodIter = ##class(OcuRush.Engine.Lots).Good(tLots, tPart, tToday).%GetIterator()
        While tGoodIter.%GetNext(, .tGood) {
            Set tGoodUnits = tGoodUnits + tGood.quantity
        }
    }
    Set tExpiring = tAfter - tGoodUnits
    Do $$$AssertStatusOK(..Values("OcuRush.BI.ExpiringKpi", "OcuRushWarehouseExpiring", "Percent,Expiring,OnHand,AsOf,Note", .tRows), label _ "the KPI answers")
    If '$Data(tRows(1)) Return 0
    Set tRow = tRows(1)
    Do $$$AssertTrue(tOnHand > 0, label _ "there are units on hand: " _ tOnHand)
    Do $$$AssertEquals($ListToString($List(tRow, 2, 4), "|"), tExpiring _ "|" _ tOnHand _ "|" _ tToday, label _ "the units expiring, the units on hand and the game date are the reference's")
    Do $$$AssertEquals($List(tRow, 1), $Select(tOnHand > 0: $Number(100 * tExpiring / tOnHand, 1), 1: ""), label _ "and so is the percent to one decimal")
    Do $$$AssertEquals($List(tRow, 5), ##class(OcuRush.BI.ExpiringKpi).#ASOF, label _ "with the note that the stock is as of the last new game or the end of the season")
    Return tExpiring
}

/// The stock cube is current at the season's end: the board of an earlier day (<method>OcuRush.Engine.Board.Compute</method>) leaves the dashboard's cube as it is, and the board of the
/// season's last day rebuilds it, one fact for each lot. The cube's facts are removed first, so that a build is the only way they come back; the stock figure over the empty cube
/// shows no percent and says why, first.
Method TestOnlyTheBoardThatEndsTheSeasonBuildsTheStockCube()
{
    Set tCube = ##class(OcuRush.Engine.Reset).DashboardCubes().%Get(0)
    Do $$$AssertTrue(##class(%DeepSee.Utils).%GetCubeFactCount(tCube) > 0, "the reset built the stock cube: " _ ##class(%DeepSee.Utils).%GetCubeFactCount(tCube))
    Do $$$AssertStatusOK(##class(%DeepSee.Utils).%KillCube(tCube, 1), "the stock cube's facts are removed")
    Do $$$AssertEquals(##class(%DeepSee.Utils).%GetCubeFactCount(tCube), 0, "and none is left")
    Do $$$AssertStatusOK(..Values("OcuRush.BI.ExpiringKpi", "OcuRushWarehouseExpiring", "Percent,Expiring,OnHand,Note", .tRows), "the stock figure of an empty cube answers")
    Do $$$AssertEquals($ListToString($Get(tRows(1)), "|"), "|0|0|" _ ##class(OcuRush.BI.Figures).#NOSTOCK _ " " _ ##class(OcuRush.BI.ExpiringKpi).#ASOF _ "|Stock expiring soon", "it has no percent and says that no unit is on hand")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the season is read")
    Set tLast = tSeason.days.Count(), tRun = ##class(OcuRush.Engine.Reset).Run(), tDate = ##class(OcuRush.Engine.Clock).Today()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Board).Compute(tRun, tLast - 1, tDate, .tBoard, .tResult), "the board of the day before the last is made")
    Do $$$AssertEquals(##class(%DeepSee.Utils).%GetCubeFactCount(tCube), 0, "it did not build the stock cube")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Board).Compute(tRun, tLast, tDate, .tBoard, .tResult), "the board of the last day is made")
    Do $$$AssertTrue(##class(%DeepSee.Utils).%GetCubeFactCount(tCube) > 0, "it built the stock cube: " _ ##class(%DeepSee.Utils).%GetCubeFactCount(tCube))
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).BuildDashboardCubes(), "the cube is put back as the reset leaves it")
}

/// A reset builds the stock cube again, so that the dashboard after a new game shows the new game's stock and nothing of the game before it, and an advance does not, so that its
/// seconds do not move (AD-17): with the cube's facts removed, a played day leaves none, and <method>OcuRush.Engine.Reset.Reset</method> leaves one fact for each lot and the stock
/// figure is the reference's units on hand.
Method TestAResetBuildsTheStockCube()
{
    Set tCube = ##class(OcuRush.Engine.Reset).DashboardCubes().%Get(0)
    Do $$$AssertStatusOK(##class(%DeepSee.Utils).%KillCube(tCube, 1), "the stock cube's facts are removed")
    Do ..PlayDayOne()
    Do $$$AssertEquals(##class(%DeepSee.Utils).%GetCubeFactCount(tCube), 0, "and the advance to day 1 built none")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the game is reset")
    Do $$$AssertTrue(##class(%DeepSee.Utils).%GetCubeFactCount(tCube) > 0, "the reset built the stock cube: " _ ##class(%DeepSee.Utils).%GetCubeFactCount(tCube))
    Do ..AssertAgainstReference("after the reset: ")
}

/// A stock cube that cannot be rebuilt stops neither a new game nor the season's result, because only the dashboard reads it: while another process holds the cube's lock, a reset
/// ends with the game ready at day 0 and the board of the season's last day is made with its result, and each writes one engine log row <b>dashboard-cube-not-built</b> that names the cube.
Method TestAStockCubeThatCannotBeBuiltStopsNoGame()
{
    Set tCube = ##class(OcuRush.Engine.Reset).DashboardCubes().%Get(0), tSource = "OcuRush.Engine.Reset:BuildDashboardCubes"
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the season is read")
    If '$$$AssertStatusOK(##class(OcuRush.Test.SynchDouble).Start(tCube, 0, 120), "another process holds the stock cube's lock") Return
    Set tReset = ##class(OcuRush.Engine.Reset).Reset()
    Set tAfterReset = ..LogRows(tSource)
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Set tMade = ##class(OcuRush.Engine.Board).Compute(##class(OcuRush.Engine.Reset).Run(), tSeason.days.Count(), tGame.Date, .tBoard, .tResult)
    Set tAfterBoard = ..LogRows(tSource)
    Do $$$AssertStatusOK(##class(OcuRush.Test.SynchDouble).Stop(tCube), "the lock is let go")
    Do $$$AssertStatusOK(tReset, "the reset succeeds without the cube")
    Do $$$AssertEquals(tGame.Status _ "|" _ tGame.Day, "ready|0", "and the game is ready at day 0")
    Do $$$AssertEquals(..RowCodes(tAfterReset), "1 row(s): failure:dashboard-cube-not-built", "one engine log row says that the cube was not built")
    If tAfterReset.%Size() Do $$$AssertTrue(tAfterReset.%Get(0).text [ tCube, "and names it")
    Do $$$AssertStatusOK(tMade, "the board of the last day is made without the cube")
    Do $$$AssertTrue($IsObject(tBoard) && $IsObject(tResult), "with the season's result")
    Do $$$AssertEquals(..RowCodes(tAfterBoard), "2 row(s): failure:dashboard-cube-not-built,failure:dashboard-cube-not-built", "and a second row says that the cube was not built")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).BuildDashboardCubes(), "with the lock free the cube is built again")
}

/// The humidity figure at day 1 of the fixture (a recorded reading that peaks at 93, over the season's line of 88) is the day's reading from the cube with its mode, the season's line
/// as a game rule, and the day's issue: the uid and the scene's status of the scene row the store keeps for the reading's uid. A day with no scene says there is no issue, a scene
/// whose issue the product did not raise says so with the scene's status, and day 0 says there is no reading yet.
Method TestTheHumidityFigureNamesTheDaysIssue()
{
    Do ..PlayDayOne()
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = "OCR-" _ tRun _ "-D1-humidity-1"
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT IssueId, Status FROM OcuRush_Store.Scene WHERE SceneId = ?", tUid)
    If '$$$AssertTrue(tRS.%Next(), "the store holds the humidity scene of day 1") Return
    Set tIssue = tRS.%GetData(1), tStatus = tRS.%GetData(2)
    Do $$$AssertTrue(tIssue '= "", "the scene has its issue")
    Do ##class(OcuRush.BI.HumidityKpi).Read(.tFigures)
    Do $$$AssertEquals(tFigures.day _ "|" _ tFigures.peak _ "|" _ tFigures.mode _ "|" _ tFigures.line, "1|93|recorded|88", "the day's peak, the reading's mode and the season's line")
    Do $$$AssertEquals(tFigures.issue, tIssue _ ", scene " _ tStatus, "the issue is the scene's, with the scene's status")
    Do $$$AssertStatusOK(##class(%DeepSee.Utils).%KillCube(##class(OcuRush.BI.HumidityKpi).#CUBE, 1), "the humidity cube's readings are removed")
    Do ##class(OcuRush.BI.HumidityKpi).Read(.tNone)
    Do $$$AssertEquals(tNone.day _ "|" _ tNone.peak _ "|" _ tNone.mode, "1||", "a day whose reading the cube does not hold has no peak and no mode")
    Do $$$AssertStatusOK(..Values("OcuRush.BI.HumidityKpi", "OcuRushWarehouseHumidity", "Peak,Mode", .tRows), "and the KPI answers")
    Do $$$AssertEquals($List(tRows(1), 1), ##class(OcuRush.BI.HumidityKpi).#NOREADING, "and says there is no reading yet")
    Do $$$AssertEquals(##class(OcuRush.BI.HumidityKpi).IssueWords(tRun, 2), ##class(OcuRush.BI.HumidityKpi).#NOISSUE, "a day with no scene has no issue")
    Do $$$AssertEquals(##class(OcuRush.BI.HumidityKpi).IssueWords(tRun, 0), ##class(OcuRush.BI.HumidityKpi).#NOREADING, "and day 0 has no reading yet")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET IssueId = NULL, Status = 'failed' WHERE SceneId = ?", tUid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the scene is made one whose issue the product did not raise")
    Do $$$AssertEquals(##class(OcuRush.BI.HumidityKpi).IssueWords(tRun, 1), "Issue not raised, scene failed", "the figure says so, with the scene's status")
}

}
