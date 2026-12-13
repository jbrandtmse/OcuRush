/// Pins the humidity scene (Story 3.3b, AD-2, AD-8, AD-14, AD-16) over real unauthenticated HTTP on an installed instance whose active season is <b>fixture-3day</b>, in
/// recorded mode: day 1's reading peaks at 93, at or above the season's line of 88, so the humidity KPI raises one issue on the reading and the scene is composed from it, with
/// the reading's fetch time, source and mode in its text and its <b>real.weather</b> block; days 2 and 3 peak at 82, raise nothing, and the state says so in plain words. Each humidity
/// verb runs in a game of its own. The figures are compared with an independent read of the reading and of the lot at stake. Live-mode cases use
/// <class>OcuRush.Test.WeatherStub</class> only, never the real forecast service. Each test starts from a reset game and waits for the product's confirmations before the clean-up resets it.
Class OcuRush.Test.HumidityScene Extends OcuRush.Test.SupplierSceneCase
{

/// The parts of the fixture's damp-air rule, as the season's file lists them.
Parameter PARTS = "PART001,PART002";

/// The address the recorded samples came from.
Parameter SOURCE = "https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly";

/// The fetch time of the recorded samples.
Parameter FETCHEDAT = "2026-12-06T10:57:29Z";

/// The most seconds a scene may take from the advance to every scene of the day ready: twice AD-17's target of 2 s.
Parameter GATESECONDS = 4;

/// The line of the day with no damp air, as the ruled text fills it for a recorded day that peaks at 82.
Parameter DRYLINE = "No damp-air issue today: a recorded forecast peaks at 82% humidity, under the 88% line this season treats as damp.";

/// The most seconds a test waits for the forecast calls of a run to have an outcome.
Parameter WAITSECONDS = 8;

/// The lot at stake on <var>date</var> as the test works it out from the stock the product holds, with no help from the engine: of the lots of the rule's parts that hold
/// some stock and expire more than 21 days after the date, the one with the most units, then the earliest expiry, then the lowest uid. Returns its uid, "" when there is none;
/// <var>item</var> and <var>units</var> return its part and its units.
ClassMethod LeadLot(date As %String, Output item As %String, Output units As %Integer) As %String
{
    Set item = "", units = 0
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tStock, 1000))
    Set tLimit = $ZDate($ZDateH(date, 3) + 21, 3)
    Kill tOrder
    Set tIter = tStock.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        If (("," _ ..#PARTS _ ",") '[ ("," _ tLot.productId _ ",")) || (+tLot.quantity <= 0) Continue
        Set tExpires = $Extract(tLot.expirationDate, 1, 10)
        If tExpires '] tLimit Continue
        Set tOrder(-tLot.quantity, tExpires, "u" _ tLot.uid) = tLot.productId _ "|" _ tLot.quantity
    }
    Set tUnits = $Order(tOrder(""))
    If tUnits = "" Return ""
    Set tExpires = $Order(tOrder(tUnits, ""))
    Set tKey = $Order(tOrder(tUnits, tExpires, ""), 1, tValue)
    Set item = $Piece(tValue, "|", 1), units = $Piece(tValue, "|", 2)
    Return $Extract(tKey, 2, *)
}

/// The reading of the scene <var>sceneId</var> as the product holds it, "" when it cannot be read.
ClassMethod Reading(sceneId As %String, Output http As %Integer) As %DynamicObject
{
    Set tSC = ##class(OcuRush.Product.Dataset).GetRecord("humidityreadings", sceneId, .tReading, , .http)
    Return $Select($$$ISOK(tSC) && $IsObject(tReading): tReading, 1: "")
}

/// The number of issues the product holds for the impacted object <var>uid</var>.
ClassMethod IssuesOf(uid As %String) As %Integer
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("issues", .tIssues, 1000, , {"impactedObjectId": (uid)}))
    Return tIssues.%Size()
}

/// The number of issues the product holds that the KPI <var>kpi</var> raised.
ClassMethod IssuesOfKpi(kpi As %String) As %Integer
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("issues", .tIssues, 1000))
    Set tCount = 0, tIter = tIssues.%GetIterator()
    While tIter.%GetNext(, .tIssue) {
        If tIssue.triggerObjectId = kpi Set tCount = tCount + 1
    }
    Return tCount
}

/// The verbs of the ledger lines of the scene <var>sceneId</var> in order, comma separated.
ClassMethod Verbs(sceneId As %String) As %String
{
    Set tText = "", tIter = ##class(OcuRush.Test.ChoiceApplied).LedgerRows(sceneId).%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tRow.verb
    }
    Return tText
}

/// The fingerprint now, "" when it cannot be read.
Method Fingerprint() As %DynamicObject
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tFingerprint), "the fingerprint is read")
    Return $Get(tFingerprint)
}

/// The seconds of the elapsed-time counter (AD-19).
ClassMethod Elapsed() As %Numeric
{
    Return $ClassMethod("OcuRush.Engine.Advance", "Now")
}

/// Asserts the weather block <var>block</var> (the state's <b>weather</b> or a scene's <b>real.weather</b>) against the reading <var>reading</var> as the product holds it: the reading's
/// own mode, fetch time, source and peak hour, and <var>fallback</var> ("" for a <b>null</b> one). <var>label</var> starts each message.
Method AssertWeatherBlock(block As %DynamicObject, reading As %DynamicObject, fallback As %String, label As %String)
{
    If '$$$AssertTrue($IsObject(block) && $IsObject(reading), label _ "the block and the reading are there") Return
    Do $$$AssertEquals(block.mode _ "|" _ block.fetchedAt _ "|" _ block.source _ "|" _ block.peakAt, reading.mode _ "|" _ reading.fetchedAt _ "|" _ reading.source _ "|" _ reading.peakAt, label _ "the block holds the reading's own mode, fetch time, source and peak hour")
    Do $$$AssertEquals(block.%Get("fallback") _ "|" _ block.%GetTypeOf("fallback"), fallback _ "|" _ $Select(fallback = "": "null", 1: "string"), label _ "its fallback is " _ $Select(fallback = "": "null", 1: fallback))
}

/// Asserts the humidity scene <var>scene</var> of the game day <var>day</var> against an independent read of the reading and of the lot at stake: its figures, with their sources, the texts they fill,
/// the weather block and the state's <b>weather</b> of <var>state</var>. <var>forecast</var> is the words for the forecast, <var>fetchedAt</var> the reading's fetch time (ISO), <var>source</var>
/// its address, <var>host</var> that address's host, <var>mode</var> its mode and <var>fallback</var> its fallback code ("" for none). Returns the lead lot's uid.
Method AssertTheScene(state As %DynamicObject, scene As %DynamicObject, day As %Integer, forecast As %String, fetchedAt As %String, source As %String, host As %String, mode As %String, fallback As %String) As %String
{
    Set tLabel = "day " _ day _ ": "
    Set tId = scene.id, tComposer = "OcuRush.Engine.Composer"
    Set tDate = state.game.date
    Set tReading = ..Reading(tId)
    If '$$$AssertTrue($IsObject(tReading), tLabel _ "the day's reading is read") Return ""
    Do $$$AssertEquals(tReading.peakHumidity _ "|" _ tReading.mode _ "|" _ tReading.source _ "|" _ tReading.fetchedAt, "93|" _ mode _ "|" _ source _ "|" _ fetchedAt, tLabel _ "the reading peaks at 93 and has the mode, source and fetch time expected")
    Set tLot = ..LeadLot(tDate, .tItem, .tUnits)
    If '$$$AssertTrue(tLot '= "", tLabel _ "a good lot of the rule's parts is in stock") Return ""
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("products", tItem, .tProduct), tLabel _ "the part is read")
    Set tWorth = ##class(OcuRush.Test.Scene).UnitValue(tItem, tUnits)
    Set tPath = ##class(OcuRush.Product.Dataset).#DATAPATH _ "humidityreadings/" _ tId
    Set tLotPath = ##class(OcuRush.Product.Dataset).#DATAPATH _ "productinventories/" _ tLot
    Set tWanted = $ListBuild("peak|93|93%", "threshold|88|88%", "forecast|" _ forecast _ "|" _ forecast, "fetchedAt|" _ fetchedAt _ "|" _ $ClassMethod(tComposer, "FormatTime", fetchedAt), "source|" _ source _ "|" _ host, "item|" _ tProduct.name _ "|" _ tProduct.name, "lot|" _ tLot _ "|" _ tLot, "units|" _ tUnits _ "|" _ $ClassMethod(tComposer, "FormatUnits", tUnits), "value|" _ tWorth _ "|" _ $ClassMethod(tComposer, "FormatDollars", tWorth))
    For i = 1:1:$ListLength(tWanted) {
        Set tSlot = $Piece($List(tWanted, i), "|", 1)
        Set tFigure = ..Figure(scene, tSlot)
        If '$$$AssertTrue($IsObject(tFigure), tLabel _ "the scene has a figure for " _ tSlot) Continue
        Do $$$AssertEquals(tFigure.slot _ "|" _ tFigure.value _ "|" _ tFigure.text, $List(tWanted, i), tLabel _ "the figure " _ tSlot _ " is the independent read, in the composer's form")
    }
    Do $$$AssertEquals(..SourceText(..Figure(scene, "peak").source), "GET " _ tPath _ " peakHumidity", tLabel _ "the peak is the reading's peakHumidity")
    Do $$$AssertEquals(..SourceText(..Figure(scene, "fetchedAt").source), "GET " _ tPath _ " fetchedAt", tLabel _ "the fetch time is the reading's fetchedAt")
    Do $$$AssertEquals(..SourceText(..Figure(scene, "source").source), "GET " _ tPath _ " source", tLabel _ "the source is the reading's source")
    Do $$$AssertEquals(..SourceText(..Figure(scene, "forecast").source), "rule " _ tPath, tLabel _ "the forecast is a rule over the reading")
    Do $$$AssertEquals(..SourceText(..Figure(scene, "threshold").source), "rule ", tLabel _ "the line is a game rule that reads no record")
    Do $$$AssertEquals(..SourceText(..Figure(scene, "units").source), "GET " _ tLotPath _ " quantity", tLabel _ "the units are the lot's quantity")
    Do $$$AssertEquals(scene.text.situation, "Damp air is on the way. This reading comes from " _ forecast _ ", fetched on " _ $ClassMethod(tComposer, "FormatTime", fetchedAt) _ " from " _ host _ ": humidity peaks at 93%, at or above the 88% line this season treats as damp.", tLabel _ "the situation states the forecast, its fetch time and source, the peak and the line")
    Do $$$AssertEquals(scene.text.stakes, $ClassMethod(tComposer, "FormatUnits", tUnits) _ " units of " _ tProduct.name _ " in lot " _ tLot _ " are in stock, worth " _ $ClassMethod(tComposer, "FormatDollars", tWorth) _ " at cost. Damp air makes soft goods sticky or stale.", tLabel _ "the stakes name the lot, its units and its worth")
    Do $$$AssertEquals(scene.text.recommendation, "Protect the " _ tProduct.name _ " before the damp gets in.", tLabel _ "the recommendation names the part")
    Do $$$AssertEquals(scene.options.%Get(0).id _ "," _ scene.options.%Get(1).id _ "," _ scene.options.%Get(2).id, "damp-air-wait,damp-air-dry,damp-air-sell", tLabel _ "the options are wait, dry and sell, in that order")
    Do $$$AssertEquals(scene.options.%Get(0).label _ "|" _ scene.options.%Get(1).label _ "|" _ scene.options.%Get(2).label, "Leave the lot where it is|Run the dehumidifiers|Sell half of the lot at a markdown", tLabel _ "the options' labels are the ruled words")
    Do $$$AssertEquals(scene.art _ "|" _ scene.mood, "damp-dock-door|tense", tLabel _ "the scene's art and mood are the ruled ones")
    Do ..AssertWeatherBlock(scene.real.weather, tReading, fallback, tLabel _ "real.weather: ")
    Do ..AssertWeatherBlock(state.weather, tReading, fallback, tLabel _ "weather: ")
    Do $$$AssertEquals(state.weather.date _ "|" _ state.weather.peakHumidity _ "|" _ state.weather.threshold _ "|" _ state.weather.damp _ "|" _ state.weather.%GetTypeOf("damp") _ "|" _ state.weather.%GetTypeOf("text"), tDate _ "|93|88|1|boolean|null", tLabel _ "the day's weather is damp, with no plain line")
    Return tLot
}

/// AC 1 (the Integration AC): day 1 of the fixture, advanced over HTTP, raises one issue of <b>OcuRushHumidity</b> on the reading (<b>OCR-&lt;run&gt;-D1-humidity-1</b>) in phase 2 and writes no
/// event row for it; <b>GET /state</b> lists the humidity scene beside the expiry scene, <b>ready</b> within the gate's 4 seconds, with its text and figures equal to an independent read of the reading and of the lot at stake, and
/// <b>real.weather</b> and <b>real.kpi</b> filled. At day 0 the state's <b>weather</b> is <b>null</b>.
Method TestADampDayRaisesTheHumidityScene()
{
    Do $$$AssertEquals(..Get("/state", .tDayZero), 200, "day 0: the state is read")
    If $IsObject($Get(tDayZero)) Do $$$AssertEquals(tDayZero.%GetTypeOf("weather"), "null", "day 0: the state's weather is null")
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tId = "OCR-" _ tRun _ "-D1-humidity-1"
    Set tBegan = ..Elapsed()
    If '..Advance(.tState) Return
    Set tTook = ..Elapsed() - tBegan
    Do $$$AssertTrue(tTook < ..#GATESECONDS, "day 1: the day is ready within the gate's " _ ..#GATESECONDS _ " seconds: " _ tTook)
    Do $$$AssertEquals(tState.scenes.%Size() _ "|" _ tState.scenes.%Get(0).kind _ "," _ tState.scenes.%Get(1).kind, "2|expiry,humidity", "day 1: the expiry scene and the humidity scene, in that order")
    Set tScene = ..SceneOf(tState, "humidity")
    If '$$$AssertTrue($IsObject(tScene), "day 1: the state lists a humidity scene") Return
    Do $$$AssertEquals(tScene.id _ "|" _ tScene.status, tId _ "|ready", "day 1: its id is the reading's uid, and it is ready")
    Do $$$AssertEquals(..IssuesOf(tId), 1, "day 1: the product holds one issue on the reading")
    Do $$$AssertEquals(..IssuesOfKpi("OcuRushHumidity"), 1, "day 1: and it is the only one the humidity KPI raised")
    Do $$$AssertEquals(tScene.real.issue.kpi _ "|" _ tScene.real.kpi.name, "OcuRushHumidity|OcuRushHumidity", "day 1: the issue and the KPI of its real block are the humidity KPI's")
    Do $$$AssertEquals(tScene.real.kpi.value _ "|" _ tScene.real.kpi.warningThreshold, "1|1", "day 1: the KPI counts the one damp reading")
    Set tHttp = 0
    Do ##class(OcuRush.Product.Dataset).GetRecord("rushevents", tId, .tEvent, , .tHttp)
    Do $$$AssertEquals(tHttp, 404, "day 1: the engine wrote no event row for the humidity event")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("rushevents", .tEvents, 1000), "day 1: the event rows are read")
    Set tKinds = "", tIter = tEvents.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tKinds = tKinds _ $Select(tKinds = "": "", 1: ",") _ tRow.kind
    }
    Do $$$AssertEquals(tKinds, "expiry", "day 1: the only event row is the expiry's")
    Do ..AssertTheScene(tState, tScene, 1, "a recorded forecast", ..#FETCHEDAT, ..#SOURCE, "api.weather.gov", "recorded", "")
    Do $$$AssertEquals(..Keys(tScene.real), "issue,kpi,figures,rules,calls,dayCalls,weather", "day 1: the real block keeps its keys and adds the game rules and weather")
    Do $$$AssertEquals(..Keys(tState), "seat,game,scenes,board,result,weather,overnight,dashboard", "day 1: the state keeps its keys and adds weather and overnight")
    Do $$$AssertEquals(..Keys(tState.weather), "date,peakHumidity,threshold,damp,mode,source,fetchedAt,peakAt,fallback,text", "day 1: the state's weather holds its ten members")
    Set tExpiry = ..SceneOf(tState, "expiry")
    Do $$$AssertEquals(tExpiry.real.%GetTypeOf("weather"), "null", "day 1: the expiry scene has no weather")
    Do ..ChooseDay(tState, 0)
}

/// AC 2: days 2 and 3 peak at 82, under the line of 88, so no humidity issue and no humidity scene exist for them, and the state says so in plain words: <b>weather.damp</b> is false and
/// <b>weather.text</b> is the filled line, with the reading's own mode, source and fetch time. Day 1's reading is damp. Every scene of the three days is chosen; then the humidity KPI
/// is asked to raise the issues of every reading the cube lists, the three of them, and raises one, the damp day's.
Method TestADryDaySaysSoPlainly()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    For tDay = 1:1:3 {
        If '..Advance(.tState) Return
        Set tLabel = "day " _ tDay _ ": ", tId = "OCR-" _ tRun _ "-D" _ tDay _ "-humidity-1"
        Set tScene = ..SceneOf(tState, "humidity")
        If tDay = 1 {
            Do $$$AssertTrue($IsObject(tScene), tLabel _ "the damp day has a humidity scene")
            Do $$$AssertEquals(tState.weather.damp _ "|" _ tState.weather.%GetTypeOf("text"), "1|null", tLabel _ "and its weather is damp with no plain line")
        } Else {
            Do $$$AssertEquals(tScene, "", tLabel _ "the dry day has no humidity scene")
            Do $$$AssertEquals(..IssuesOf(tId), 0, tLabel _ "and the product holds no issue on its reading")
            Set tReading = ..Reading(tId, .tHttp)
            If $$$AssertTrue($IsObject(tReading), tLabel _ "the day's reading is written all the same: " _ tHttp) {
                Do $$$AssertEquals(tReading.peakHumidity _ "|" _ tReading.mode _ "|" _ tReading.fetchedAt, "82|recorded|" _ ..#FETCHEDAT, tLabel _ "it peaks at 82")
                Do ..AssertWeatherBlock(tState.weather, tReading, "", tLabel _ "weather: ")
            }
            Do $$$AssertEquals(tState.weather.peakHumidity _ "|" _ tState.weather.threshold _ "|" _ tState.weather.damp _ "|" _ tState.weather.%GetTypeOf("damp") _ "|" _ tState.weather.date, "82|88|0|boolean|" _ tState.game.date, tLabel _ "the weather is the reading's peak under the line, and is not damp")
            Do $$$AssertEquals(tState.weather.text, ..#DRYLINE, tLabel _ "the plain line is the filled one")
            Do $$$AssertEquals(..Keys(tState.weather), "date,peakHumidity,threshold,damp,mode,source,fetchedAt,peakAt,fallback,text", tLabel _ "the weather holds its ten members")
        }
        Do $$$AssertEquals(..IssuesOfKpi("OcuRushHumidity"), 1, tLabel _ "the humidity KPI has raised one issue in all")
        If '..ChooseDay(tState, 0) Return
    }
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes(), "the cubes are synchronized, so that the humidity cube lists the three readings")
    Set tQuery = ##class(OcuRush.Test.CustomCubes).Query("SELECT MEASURES.[%COUNT] ON 0 FROM [OcuRushHumidityCube] %FILTER [Run].[Run].&[" _ tRun _ "]", .tCount)
    Do $$$AssertStatusOK(tQuery, "the humidity cube is asked for the run's readings")
    If $$$ISOK(tQuery) Do $$$AssertEquals(tCount.%GetOrdinalValue(1, 1), 3, "the humidity cube lists the run's three readings")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).RaiseKpiIssues("OcuRushHumidity", , {"run": (tRun)}), "the humidity KPI raises the issues of every reading the cube lists")
    Do $$$AssertEquals(..IssuesOf("OCR-" _ tRun _ "-D1-humidity-1") _ "|" _ ..IssuesOf("OCR-" _ tRun _ "-D2-humidity-1") _ "|" _ ..IssuesOf("OCR-" _ tRun _ "-D3-humidity-1") _ "|" _ ..IssuesOfKpi("OcuRushHumidity"), "1|0|0|1", "only the damp day's reading has an issue: the KPI's condition lets the readings of 82 through nowhere")
}

/// Plays one game to day 1 over HTTP and chooses the option at index <var>option</var> (<var>optionId</var>) of the humidity scene, keeping the day's expiry lot, so that the verb runs in a
/// game of its own. Asserts the ledger lines of the scene (<b>L&lt;n&gt;|account|units|amount</b>, one after another with a semicolon between), their verbs, the lot's
/// units afterwards as the units before less the units sold, and that of the fingerprint's tables only the ones the verb writes differ (the lines, verbs and units are worked out here from the
/// lot's part and units); then starts a new game and asserts that the fingerprint is the starting one and the ledger lines are gone. Returns 1 when the game ended in a new game answered 200.
Method AssertVerbInItsOwnGame(option As %Integer, optionId As %String, label As %String) As %Boolean
{
    If '..Advance(.tState) Return 0
    Set tScene = ..SceneOf(tState, "humidity")
    If '$$$AssertTrue($IsObject(tScene), label _ "day 1 has a humidity scene") Return 0
    Do $$$AssertEquals(tScene.options.%Get(option).id, optionId, label _ "the option at index " _ option _ " is " _ optionId)
    Set tLot = ..LeadLot(tState.game.date, .tItem, .tUnits)
    Set tWorth = ##class(OcuRush.Test.Scene).UnitValue(tItem, tUnits)
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), tUnits, label _ "the lot at stake holds its units before the choice")
    Set tBefore = ..Fingerprint()
    If '$IsObject(tBefore) Return 0
    If '..ChooseDay(tState, 0, "", 2, option) Return 0
    Set tAfter = ..Fingerprint()
    If '$IsObject(tAfter) Return 0
    Do $$$AssertEquals(..Get("/state", .tChosen), 200, label _ "the state is read after the choice")
    Set tDecided = $Select($IsObject($Get(tChosen)) && $IsObject(..SceneOf(tChosen, "humidity")): ..SceneOf(tChosen, "humidity").decision, 1: "")
    Set tWanted = $Case(optionId, "damp-air-wait": "Lot " _ tLot _ " stays where it is, and nothing is spent today.", "damp-air-dry": "The dehumidifiers run all day to keep lot " _ tLot _ " dry. Running them costs a fee.", "damp-air-sell": "Half of lot " _ tLot _ " is sold today at a lower price, before the damp gets to it. The rest stays in stock.", : "")
    Do $$$AssertEquals($Select($IsObject(tDecided): tDecided.option.id _ "|" _ tDecided.outcome, 1: "none"), optionId _ "|" _ tWanted, label _ "the decision's outcome is the ruled sentence of the option, with the lot's uid")
    Set tSold = (tUnits * 50 + 50) \ 100
    Set tLines = "", tVerbs = "", tTaken = 0, tChanged = ""
    If optionId = "damp-air-dry" {
        Set tLines = "L1|fees||" _ (-$Number(tWorth * 2 / 100, 2)), tVerbs = "dry-lot"
        Set tChanged = "SC_Data.RushLedger"
    } ElseIf optionId = "damp-air-sell" {
        Set tTaken = tSold
        Set tLines = "L1|stock|" _ (-tSold) _ "|" _ (-##class(OcuRush.Test.Scene).UnitValue(tItem, tSold)) _ ";L2|sales||" _ $Number(##class(OcuRush.Test.Scene).UnitValue(tItem, tSold) * 70 / 100, 2)
        Set tVerbs = "sell-damp-lot,sell-damp-lot", tChanged = "SC_Data.ProductInventory, SC_Data.RushLedger"
    }
    Do $$$AssertEquals(..Ledger(tScene.id), tLines, label _ "the scene's ledger lines are as the verb writes them")
    Do $$$AssertEquals(..Verbs(tScene.id), tVerbs, label _ "and are of the verb chosen")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), tUnits - tTaken, label _ "the lot holds its units less the units sold")
    Do $$$AssertEquals(##class(OcuRush.Test.ExpiryScene).Changed(tBefore, tAfter), tChanged, label _ "only the tables the verb writes differ")
    Do $$$AssertEquals(##class(OcuRush.Test.ExpiryScene).Delta(tBefore, tAfter, "SC_Data.ProductInventory", "units") _ "|" _ ##class(OcuRush.Test.ExpiryScene).Delta(tBefore, tAfter, "SC_Data.ProductInventory", "rows"), (-tTaken) _ "|0", label _ "the inventory lost the units sold and no row")
    Do $$$AssertEquals(##class(OcuRush.Test.ExpiryScene).Delta(tBefore, tAfter, "SC_Data.RushLedger", "rows"), $Select(tLines = "": 0, 1: $Length(tLines, ";")), label _ "the ledger gained one row for each line")
    Do ##class(OcuRush.Test.SupplierOnTimeGame).Settle()
    If '$$$AssertEquals(..Post("/game", .tNew), 200, label _ "a new game is answered 200") Return 0
    Set tSC = ##class(OcuRush.Engine.Snapshot).Fingerprint(.tNow)
    If '$$$AssertStatusOK(tSC, label _ "the fingerprint is read after the new game") Return 1
    Set tStarting = ##class(OcuRush.Engine.Snapshot).Starting()
    Do $$$AssertEquals(tNow.%ToJSON() = tStarting.%ToJSON(), 1, label _ "the new game's fingerprint is the starting one (differs in '" _ ##class(OcuRush.Engine.Snapshot).Differences(tNow, tStarting) _ "')")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LedgerRows(tScene.id).%Size(), 0, label _ "the ledger holds no line of the old game")
    Return 1
}

/// AC 3: each humidity verb in a game of its own, over HTTP, on day 1's lot at stake (the lot of 2,860 units of the part with the most stock): <b>damp-air-wait</b> writes no line and changes no table;
/// <b>damp-air-dry</b> (<b>dry-lot</b>, fee 2) writes one <b>fees</b> line of -2 percent of the lot's worth at cost with no units, and changes the ledger alone; <b>damp-air-sell</b> (<b>sell-damp-lot</b>, share 50, price 70) writes a
/// <b>stock</b> line of half the units at cost and a <b>sales</b> line of 70 percent of it, takes half the units off the lot, and changes the inventory and the ledger alone. A new game after each returns the starting fingerprint.
/// A game that stops before its new game ends the test, so the next verb never starts mid-season.
Method TestEachHumidityVerbWritesItsLedgerLines()
{
    If '..AssertVerbInItsOwnGame(1, "damp-air-dry", "dry-lot: ") Return
    If '..AssertVerbInItsOwnGame(2, "damp-air-sell", "sell-damp-lot: ") Return
    Do ..AssertVerbInItsOwnGame(0, "damp-air-wait", "wait: ")
}

/// Waits until every forecast call of run <var>run</var> has an outcome, at most <parameter>WAITSECONDS</parameter> seconds. Returns 1 when they do.
Method WaitForecasts(run As %Integer) As %Boolean
{
    Set tBegan = ..Elapsed()
    For {
        Set tPending = ##class(OcuRush.Test.WeatherAhead).Pending(run)
        If 'tPending Quit
        If ..Elapsed() - tBegan >= ..#WAITSECONDS Quit
        Hang 0.02
    }
    Return $$$AssertEquals(tPending, 0, "every forecast call of the run has an outcome within " _ ..#WAITSECONDS _ " seconds")
}

/// AC 4: the scene says which forecast it used, and a recorded sample is never called live. (a) In live mode with no stored address the new run's forecast call fails <b>no-url</b>, and day 1 uses the
/// recorded sample as a stand-in: the forecast reads "a recorded forecast standing in for the live one", with the sample's own fetch time and source, and the scene's <b>real.weather</b> and the state's
/// <b>weather</b> carry the mode <b>recorded</b> and the fallback <b>no-url</b>. (b) With a stub that serves two days of forecast, a new game keeps the series and day 1 reads from it: the forecast reads "the live
/// forecast", the fetch time and source are the series' (the stub's address, its host in the text), and the weather says <b>live</b> with no fallback. The stub is local; the real forecast service is never
/// reached.
Method TestTheSceneSaysWhichForecastItUsed()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", "", ##class(OcuRush.Test.Weather).#POINT), "(a) the weather mode is live, with no address")
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).Ahead(tRun, 0, 1), 1, "(a) the fetch is armed")
    If '..WaitForecasts(tRun) Return
    Set tRow = ##class(OcuRush.Store.WeatherCall).Forecasts(tRun).%Get(0)
    Do $$$AssertEquals(tRow.outcome _ "|" _ tRow.series.error, "failed|no-url", "(a) the forecast call failed for want of an address")
    If '..Play(.tState, .tReply) Return
    Set tScene = ..SceneOf(tState, "humidity")
    If '$$$AssertTrue($IsObject(tScene), "(a) day 1 has a humidity scene") Return
    Do ..AssertTheScene(tState, tScene, 1, "a recorded forecast standing in for the live one", ..#FETCHEDAT, ..#SOURCE, "api.weather.gov", "recorded", "no-url")
    Do $$$AssertEquals(tState.weather.fallback, "no-url", "(a) the state's weather names the fallback")
    If '..ChooseDay(tState, 0) Return
    Do ##class(OcuRush.Test.SupplierOnTimeGame).Settle()
    Set tFile = ##class(OcuRush.Test.WeatherStub).Body(##class(OcuRush.Test.WeatherAhead).Body48())
    If '$$$AssertStatusOK(##class(OcuRush.Test.WeatherStub).Start("ok", tFile, .tUrl), "(b) the stub is started") Return
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", tUrl, ##class(OcuRush.Test.Weather).#POINT), "(b) the weather mode is live, with the stub's address")
    If '$$$AssertEquals(..Post("/game", .tNew), 200, "(b) a new game is answered 200") Return
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    If '..WaitForecasts(tRun) Return
    Set tRow = ##class(OcuRush.Store.WeatherCall).Forecasts(tRun).%Get(0)
    If '$$$AssertEquals(tRow.outcome, "kept", "(b) the new game kept the forecast") Return
    If '..Play(.tState, .tReply) Return
    Set tScene = ..SceneOf(tState, "humidity")
    If '$$$AssertTrue($IsObject(tScene), "(b) day 1 has a humidity scene") Return
    Do ..AssertTheScene(tState, tScene, 1, "the live forecast", tRow.series.fetchedAt, tUrl, "127.0.0.1", "live", "")
    Do $$$AssertEquals(tState.weather.mode _ "|" _ tScene.real.weather.mode, "live|live", "(b) the weather says live")
    Do ..ChooseDay(tState, 0)
}

}
