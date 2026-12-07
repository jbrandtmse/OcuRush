/// Pins what the scene cap does to a damp day's reading (Story 3.3b, QA; ledger DW-137, AD-2, AD-14, AD-16) over real unauthenticated HTTP on an installed instance whose active season is
/// <b>fixture-3day</b>, in recorded mode. The season's record is made over for each test (and put back before the base classes put the production's items back): every day reads the damp sample (a peak of 93,
/// over the line of 88), no late truck slips, so a day's candidates are the expiry event, which the fixture's stock raises every day, and the humidity event, which ranks after it. With
/// <b>maxScenesPerDay</b> 1 the cap keeps the expiry event and drops the humidity one: the reading is still written, and the state still calls the day damp, but the day has no humidity event row and
/// no scene. The product's KPI raises an issue for <b>every</b> reading that meets its condition, whenever it is asked: at the next raise that asks for the humidity KPI, and also on the product's own
/// task, which raises the issues of every issue-raising KPI each minute. So a dropped reading gets an issue that no scene stands for, and these tests assert whether it has one only after a raise that
/// asks for the humidity KPI (measured, 2026-12-06). These records are written past the loader: it refuses a season whose day can produce more scene kinds than its cap
/// (<method>OcuRush.Test.ContentLoader.TestAHumiditySceneCountsTowardTheDailyLimit</method>), so a season it accepts never drops a humidity event. The pin records what the engine does
/// with a record that does; the reset removes that issue with the game's other issues (an impacted object that starts <b>OCR-</b>). Messages hold counts and codes only.
Class OcuRush.Test.HumidityCap Extends OcuRush.Test.SupplierSceneCase
{

/// The recorded sample whose peak is 93, the damp one.
Parameter DAMPSAMPLE = "nws-2026-12-07";

/// Puts the season's record back as the test found it before the base classes' clean-up, so that the production's items are put back for that season and not for the cap the test set.
Method OnAfterOneTest(testname As %String) As %Status
{
    If $Data(i%Season) {
        Kill ^OcuRush.Season
        Merge ^OcuRush.Season = i%Season
    }
    Return ##super(testname)
}

/// Makes the active season's record the one these tests play: a cap of <var>cap</var> scenes a day, no late truck and no slip rule, and the damp sample for every day. <method>OnAfterOneTest</method> puts the record back.
ClassMethod DampSeason(cap As %Integer)
{
    Set tSeason = {}.%FromJSON(^OcuRush.Season("season"))
    Set tSeason.rules.maxScenesPerDay = cap
    Do tSeason.design.%Remove("lateTrucks")
    Do tSeason.rules.%Remove("slip")
    Set tWeather = [], tIter = tSeason.days.%GetIterator()
    While tIter.%GetNext(, .tDay) {
        Do tWeather.%Push({"date": (tDay.date), "sample": (..#DAMPSAMPLE)})
    }
    Set tSeason.design.weather = tWeather
    Set ^OcuRush.Season("season") = tSeason.%ToJSON()
}

/// Changes only the cap of the active season's record to <var>cap</var>.
ClassMethod Cap(cap As %Integer)
{
    Set tSeason = {}.%FromJSON(^OcuRush.Season("season"))
    Set tSeason.rules.maxScenesPerDay = cap
    Set ^OcuRush.Season("season") = tSeason.%ToJSON()
}

/// The kinds of the scenes of <var>state</var>, comma separated, in order.
ClassMethod Kinds(state As %DynamicObject) As %String
{
    Set tKinds = "", tIter = state.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        Set tKinds = tKinds _ $Select(tKinds = "": "", 1: ",") _ tScene.kind
    }
    Return tKinds
}

/// The number of rows the store holds for the scene <var>sceneId</var>.
ClassMethod SceneRows(sceneId As %String) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.Scene WHERE SceneId = ?", sceneId)
    Return $Select(tRS.%Next(): +tRS.%GetData(1), 1: -1)
}

/// The number of event rows the product holds for the event <var>uid</var> (0 or 1).
ClassMethod EventRows(uid As %String) As %Integer
{
    Set tHttp = 0
    Do ##class(OcuRush.Product.Dataset).GetRecord("rushevents", uid, .tEvent, , .tHttp)
    Return $Select(tHttp = 200: 1, tHttp = 404: 0, 1: -tHttp)
}

/// The uid of the reading of day <var>day</var> of run <var>run</var>.
ClassMethod ReadingId(run As %Integer, day As %Integer) As %String
{
    Return "OCR-" _ run _ "-D" _ day _ "-humidity-1"
}

/// The damp reading of day <var>day</var> of run <var>run</var> as <b>peak|scenes|events</b>: its peak as the product holds it, the store's rows for its scene and the product's event rows for it.
ClassMethod Rows(run As %Integer, day As %Integer) As %String
{
    Set tId = ..ReadingId(run, day)
    Set tReading = ##class(OcuRush.Test.HumidityScene).Reading(tId)
    Return $Select($IsObject(tReading): tReading.peakHumidity, 1: "none") _ "|" _ ..SceneRows(tId) _ "|" _ ..EventRows(tId)
}

/// The damp reading of day <var>day</var> of run <var>run</var> as <b>peak|issues|scenes|events</b>: <method>Rows</method> with the issues the product holds on it after the peak.
ClassMethod Reading(run As %Integer, day As %Integer) As %String
{
    Set tRows = ..Rows(run, day)
    Return $Piece(tRows, "|", 1) _ "|" _ ##class(OcuRush.Test.HumidityScene).IssuesOf(..ReadingId(run, day)) _ "|" _ $Piece(tRows, "|", 2, 3)
}

/// The calls of the KPI raise (<b>POST kpiissues</b>) that the call log holds for day <var>day</var> of run <var>run</var>: one for each KPI a raise of the day asked.
ClassMethod RaiseCalls(run As %Integer, day As %Integer) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Run = ? AND Day = ? AND Method = 'POST' AND Path = ?", run, day, ##class(OcuRush.Product.Issues).#BIPATH _ "kpiissues")
    Return $Select(tRS.%Next(): +tRS.%GetData(1), 1: -1)
}

/// A cap of 1 on every day: the expiry event is kept and the damp reading's humidity event is dropped, on both days played. Each day the reading is written (a peak of 93) and the state calls the day damp with
/// no plain line, but the state lists the expiry scene alone, the store holds no scene for the reading and the product no event row, and the day's phase 2 asks one KPI to raise its issues, the expiry
/// KPI: the humidity KPI is not asked for a day that keeps no humidity scene.
Method TestACapDropsTheDampDaysScene()
{
    Do ..DampSeason(1)
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    For tDay = 1:1:2 {
        If '..Advance(.tState) Return
        Set tLabel = "day " _ tDay _ ": "
        Do $$$AssertEquals(..Kinds(tState), "expiry", tLabel _ "the cap keeps the expiry scene alone")
        Do $$$AssertEquals(tState.weather.damp _ "|" _ tState.weather.peakHumidity _ "|" _ tState.weather.%GetTypeOf("text"), "1|93|null", tLabel _ "the state still calls the day damp, with no plain line")
        Do $$$AssertEquals(..Rows(tRun, tDay), "93|0|0", tLabel _ "the reading is written and has no scene and no event row")
        Do $$$AssertEquals(..RaiseCalls(tRun, tDay), 1, tLabel _ "the day's phase 2 asked one KPI, the expiry KPI, to raise its issues")
        If '..ChooseDay(tState, 0) Return
    }
    Do $$$AssertEquals(..Rows(tRun, 1) _ ";" _ ..Rows(tRun, 2), "93|0|0;93|0|0", "after both days neither reading has a scene or an event row")
}

/// DW-137, measured: a damp reading the cap dropped has an issue once a raise has asked for the humidity KPI. Day 1 runs with a cap of 1, so its humidity event is dropped and its reading has no scene and no event
/// row; the cap is then 2, so day 2 keeps a humidity scene, and the day's phase 2 raises the humidity KPI, which raises an issue for every reading that meets its condition, the dropped one of day 1 included (the
/// KPI's own count is 2). Day 2's scene is still found by the one issue on its own reading. So the product holds an issue for day 1's reading and no scene or event row stands for it. A season the loader accepts
/// cannot reach this (see the class comment); the reset after the test removes that issue.
Method TestALaterRaiseAlsoRaisesAnIssueOnADroppedDampReading()
{
    Do ..DampSeason(1)
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    If '..Advance(.tState) Return
    Do $$$AssertEquals(..Kinds(tState) _ "|" _ ..Rows(tRun, 1), "expiry|93|0|0", "day 1 (cap 1): the humidity event is dropped, and its reading has no scene and no event row")
    If '..ChooseDay(tState, 0) Return
    Do ..Cap(2)
    If '..Advance(.tState) Return
    Do $$$AssertEquals(..Kinds(tState), "expiry,humidity", "day 2 (cap 2): the day keeps its humidity scene")
    Set tScene = ..SceneOf(tState, "humidity")
    If '$$$AssertTrue($IsObject(tScene), "day 2: the state lists a humidity scene") Return
    Do $$$AssertEquals(tScene.id _ "|" _ tScene.status, ..ReadingId(tRun, 2) _ "|ready", "day 2: it is the day's own reading's scene, and it is ready")
    Do $$$AssertEquals(..Reading(tRun, 2), "93|1|1|0", "day 2: its reading has one issue, its scene and no event row")
    Do $$$AssertEquals(..Reading(tRun, 1), "93|1|0|0", "day 2: DW-137: the dropped reading of day 1 has an issue, and still no scene and no event row")
    Do $$$AssertEquals(##class(OcuRush.Test.HumidityScene).IssuesOfKpi("OcuRushHumidity"), 2, "day 2: the humidity KPI has raised two issues, one for each damp reading")
    Do ..ChooseDay(tState, 0)
}

}
