/// Pins the live forecast that is fetched ahead of the advance (Story 3.3c, AD-14, AD-5, AD-19, AD-17) on an installed instance whose active season is <b>fixture-3day</b> and
/// whose production runs <b>OcuRush Weather</b> with two jobs. A new game and the activation of a season arm a <b>forecast</b> call (<class>OcuRush.Store.WeatherCall</class>),
/// which <b>OcuRush Entry</b> hands to the item; the item fetches the forecast from a local stub (<class>OcuRush.Test.WeatherStub</class>, never the real service), keeps the
/// series on the call's row, and the advance, over real HTTP as the unprivileged web user, writes each day's reading from the kept series; a stalled forecast does not hold the
/// advance; one forecast is fetched at a time and a reading is answered meanwhile; a failed fetch is named in the fallback; the series and the fetch of an earlier run are never
/// used. Each test starts in recorded mode (<class>OcuRush.Test.GameCase</class>), stores live with a stub, and waits for every forecast call it armed to have an outcome before it ends.
/// <i>Body48</i> is one forecast whose 48 periods are the 24 of <b>nws-2026-12-07</b> followed by the 24 of <b>nws-2026-12-08</b>.
Class OcuRush.Test.WeatherAhead Extends OcuRush.Test.SupplierSceneCase
{

/// The most seconds a test waits for the forecast calls it armed to have an outcome.
Parameter WAITSECONDS = 8;

/// The seconds within which a forecast call armed by a new game or an activation is kept, from the stub (the matrix's 5 s).
Parameter KEPTSECONDS = 5;

/// The class whose <b>Now</b> is the elapsed-time counter (AD-19), called by name.
Parameter COUNTER = "OcuRush.Engine.Advance";

/// The seconds of the elapsed-time counter (AD-19).
ClassMethod Elapsed() As %Numeric
{
    Return $ClassMethod(..#COUNTER, "Now")
}

/// The provenance time as <b>YYYY-MM-DDTHH:MM:SSZ</b>, cut to whole seconds as a fetch time is.
ClassMethod Stamped() As %String
{
    Return $Extract(##class(OcuRush.Store.CallLog).Stamp(), 1, 19) _ "Z"
}

/// The JSON text of Body48.
ClassMethod Body48() As %String
{
    Set tOne = {}.%FromJSON(##class(OcuRush.Test.Weather).SampleText("nws-2026-12-07"))
    Set tTwo = {}.%FromJSON(##class(OcuRush.Test.Weather).SampleText("nws-2026-12-08"))
    Set tIter = tTwo.properties.periods.%GetIterator()
    While tIter.%GetNext(, .tPeriod) {
        Do tOne.properties.periods.%Push(tPeriod)
    }
    Return tOne.%ToJSON()
}

/// The 48 hours of Body48 as the series keeps them, as JSON text.
ClassMethod Hours48() As %String
{
    Set tHours = ##class(OcuRush.Test.Weather).SampleHours("nws-2026-12-07")
    Set tIter = ##class(OcuRush.Test.Weather).SampleHours("nws-2026-12-08").%GetIterator()
    While tIter.%GetNext(, .tHour) {
        Do tHours.%Push(tHour)
    }
    Return tHours.%ToJSON()
}

/// Starts a stub in <var>mode</var> with <var>arg</var> (for <b>ok</b>, the text of the body) and stores the weather mode <b>live</b> with its address, which <var>url</var> returns. The
/// settings are put back after the test. Returns 1 when the stub started.
Method StartLive(mode As %String, arg As %String, Output url As %String) As %Boolean
{
    Set tArg = $Select(mode = "ok": ##class(OcuRush.Test.WeatherStub).Body(arg), 1: arg)
    If '$$$AssertStatusOK(##class(OcuRush.Test.WeatherStub).Start(mode, tArg, .url), "the stub is started") Return 0
    Return $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", url, ##class(OcuRush.Test.Weather).#POINT), "the weather mode is live, with the stub's address")
}

/// The number of forecast calls of run <var>run</var>.
ClassMethod ForecastCount(run As %Integer) As %Integer
{
    Return ..Count("SELECT COUNT(*) FROM OcuRush_Store.WeatherCall WHERE Run = ? AND Kind = 'forecast'", run)
}

/// The forecast calls of run <var>run</var> that have no outcome yet.
ClassMethod Pending(run As %Integer) As %Integer
{
    Set tPending = 0, tIter = ##class(OcuRush.Store.WeatherCall).Forecasts(run).%GetIterator()
    While tIter.%GetNext(, .tRow) {
        If tRow.outcome = "" Set tPending = tPending + 1
    }
    Return tPending
}

/// Waits until every forecast call of run <var>run</var> has an outcome, at most <parameter>WAITSECONDS</parameter> seconds; <var>took</var> returns the seconds waited. Returns 1 when they do.
Method WaitRows(run As %Integer, Output took As %Numeric) As %Boolean
{
    Set tBegan = ..Elapsed()
    For {
        Set tPending = ..Pending(run)
        If 'tPending Quit
        If ..Elapsed() - tBegan >= ..#WAITSECONDS Quit
        Hang 0.02
    }
    Set took = ..Elapsed() - tBegan
    Return $$$AssertEquals(tPending, 0, "every forecast call of the run has an outcome within " _ ..#WAITSECONDS _ " seconds")
}

/// Asserts the forecast call <var>row</var> (of <method>OcuRush.Store.WeatherCall.Forecasts</method>) of the day <var>day</var> as kept from the stub at <var>url</var> with Body48: its
/// series has the stub's address, a fetch time between <var>before</var> and <var>after</var>, a fetch duration under 3 seconds, the warehouse's point and the 48 hours; and the stub saw
/// one request, for the stored address, as OcuRush, for geo+json. <var>label</var> starts each message.
Method AssertKept(row As %DynamicObject, day As %Integer, url As %String, before As %String, after As %String, label As %String)
{
    If '$$$AssertTrue($IsObject(row), label _ "the call is there") Return
    Do $$$AssertEquals(row.day _ "|" _ row.outcome, day _ "|kept", label _ "the call of game day " _ day _ " is kept")
    Set tSeries = row.series
    If '$$$AssertTrue($IsObject(tSeries), label _ "the call holds its series") Return
    Do $$$AssertEquals(tSeries.source _ "|" _ tSeries.coordinates, url _ "|" _ ##class(OcuRush.Test.Weather).#POINT, label _ "the series has the stub's address and the warehouse's point")
    Do $$$AssertTrue((tSeries.fetchedAt '] after) && (before '] tSeries.fetchedAt), label _ "its fetch time is between the stamps around the new game: " _ before _ " " _ tSeries.fetchedAt _ " " _ after)
    Do $$$AssertTrue((tSeries.fetchMs >= 0) && (tSeries.fetchMs < 3000), label _ "the fetch took under 3 seconds: " _ tSeries.fetchMs)
    Do $$$AssertEquals(tSeries.hours.%Size(), 48, label _ "the series holds 48 hours")
    Do $$$AssertEquals(tSeries.hours.%ToJSON(), ..Hours48(), label _ "the hours are the 48 the stub served")
    Set tSeen = ##class(OcuRush.Test.WeatherStub).Seen()
    Do $$$AssertEquals(tSeen.path _ "|" _ tSeen.userAgent _ "|" _ tSeen.accept, "/forecast/hourly|OcuRush|application/geo+json", label _ "the stub saw one request, for the stored address, as OcuRush, for geo+json")
}

/// Asserts the reading <var>reading</var> as the live reading of a game day from the kept series <var>series</var>: mode <b>live</b>, the series' address and fetch time,
/// the payload keys <b>requested,coordinates,fetchMs,hours</b>, the series' fetch duration, the day's hours (<var>hours</var>, JSON text) and the peak <var>peak</var> at
/// <var>peakAt</var>. <var>label</var> starts each message.
Method AssertFromSeries(reading As %DynamicObject, series As %DynamicObject, hours As %String, peak As %Integer, peakAt As %String, label As %String)
{
    If '$$$AssertTrue($IsObject(reading), label _ "the day has a reading") Return
    Do $$$AssertEquals(reading.mode _ "|" _ reading.source _ "|" _ reading.fetchedAt, "live|" _ series.source _ "|" _ series.fetchedAt, label _ "the reading is live, with the series' address and fetch time")
    Do $$$AssertEquals(reading.peakHumidity _ "|" _ reading.peakAt, peak _ "|" _ peakAt, label _ "its peak and the hour of it")
    Set tPayload = reading.payload
    Do $$$AssertEquals(..Keys(tPayload), "requested,coordinates,fetchMs,hours", label _ "its payload holds the request, the point, the fetch time and the hours: no sample, no fallback")
    Do $$$AssertEquals(tPayload.requested _ "|" _ tPayload.coordinates _ "|" _ tPayload.fetchMs, "live|" _ series.coordinates _ "|" _ series.fetchMs, label _ "it was asked live, for the series' point, with the series' fetch time")
    Do $$$AssertEquals(tPayload.hours.%ToJSON(), hours, label _ "the hours are the day's hours of the series")
}

/// Asserts the reading <var>reading</var> of a game day as the sample reading that says why: recorded, the sample's source and fetch time, the payload keys
/// <b>requested,coordinates,sample,fallback,hours</b> with <b>fallback</b> <var>code</var>, and the hours of the day's sample <var>sample</var>. <var>label</var> starts each message.
Method AssertSample(reading As %DynamicObject, sample As %String, code As %String, label As %String)
{
    If '$$$AssertTrue($IsObject(reading), label _ "the day has a reading") Return
    Do $$$AssertEquals(reading.mode _ "|" _ reading.source _ "|" _ reading.fetchedAt, "recorded|" _ ##class(OcuRush.Test.Weather).#SOURCE _ "|2026-12-06T10:57:29Z", label _ "the reading is the sample's, with its source and fetch time")
    Set tPayload = reading.payload
    Do $$$AssertEquals(..Keys(tPayload), "requested,coordinates,sample,fallback,hours", label _ "its payload holds the request, the point, the sample, the fallback and the hours: no fetch time")
    Do $$$AssertEquals(tPayload.requested _ "|" _ tPayload.sample _ "|" _ tPayload.fallback, "live|" _ sample _ "|" _ code, label _ "it was asked live, used the sample, and says why")
    Do $$$AssertEquals(tPayload.hours.%ToJSON(), ##class(OcuRush.Test.Weather).SampleHours(sample).%ToJSON(), label _ "the hours are the sample's")
}

/// The engine log rows after the mark of <var>source</var> and <var>code</var> as an assertion's count: <var>count</var> row(s).
Method AssertLogged(source As %String, code As %String, count As %Integer, label As %String)
{
    Set tRows = ..LogRows(source, code)
    Do $$$AssertEquals(tRows.%Size(), count, label _ ..RowCodes(tRows))
}

/// Matrix "Prefetch at new game", "Live day from the series" and "Refresh" (AC 1, 2, 3; the Integration AC): with a stub that serves Body48, a new game over HTTP arms one forecast call of the
/// new run on day 0, which ends <b>kept</b> within 5 seconds with the series (the stub's address, a fetch time around the new game, a duration under 3 seconds, the point, 48 hours), after one request
/// with the generic headers. Day 1 and day 2, advanced over HTTP afterwards, write live readings from hours 0 to 23 and 24 to 47 of the series (peaks 93 and 82), with the series' address, fetch time and
/// duration, no engine log row of the reading (day 1 logs nothing at all), and no second forecast call after day 1; after day 2, which day 3 is not covered by, one more call is armed, and it ends <b>failed</b> <b>not-reached</b> because the stub
/// has exited, which day 3's reading names as its fallback. The run has exactly two forecast calls, on days 0 and 2.
Method TestANewGameKeepsTheForecastAndTheAdvanceReadsIt()
{
    If '..StartLive("ok", ..Body48(), .tUrl) Return
    Set tBefore = ..Stamped()
    If '$$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200") Return
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    If '..WaitRows(tRun, .tTook) Return
    Set tAfter = ..Stamped()
    Do $$$AssertTrue(tTook <= ..#KEPTSECONDS, "the new game's forecast call had its outcome within " _ ..#KEPTSECONDS _ " seconds: " _ tTook)
    Do $$$AssertEquals(..ForecastCount(tRun), 1, "the new game armed one forecast call")
    Set tRows = ##class(OcuRush.Store.WeatherCall).Forecasts(tRun)
    Do ..AssertKept(tRows.%Get(0), 0, tUrl, tBefore, tAfter, "the new game: ")
    If $IsObject(tRows.%Get(0)) Set tSeries = tRows.%Get(0).series
    If '$IsObject($Get(tSeries)) Return
    Set tDayOne = ##class(OcuRush.Test.Weather).SampleHours("nws-2026-12-07").%ToJSON(), tDayTwo = ##class(OcuRush.Test.Weather).SampleHours("nws-2026-12-08").%ToJSON()
    Do ..MarkEngineLog()
    If '..Play(.tState, .tReply) Return
    Do ..AssertFromSeries(##class(OcuRush.Test.Weather).Reading(tRun, 1), tSeries, tDayOne, 93, "2026-12-07T05:00:00Z", "day 1: ")
    Do $$$AssertEquals(..LogRows().%Size(), 0, "day 1: no engine log row: the advance made no request")
    Do $$$AssertEquals(..ForecastCount(tRun), 1, "after day 1 no forecast call is armed: the series covers day 2")
    If '..ChooseDay(tState, 0) Return
    If '..Play(.tState, .tReply) Return
    Do ..AssertFromSeries(##class(OcuRush.Test.Weather).Reading(tRun, 2), tSeries, tDayTwo, 82, "2026-12-09T03:00:00Z", "day 2: ")
    Do ..AssertLogged("OcuRush.Engine.Weather:Take", "", 0, "day 2: the advance logged nothing of its own reading: ")
    Do $$$AssertEquals(..ForecastCount(tRun), 2, "after day 2 one forecast call is armed: the series does not cover day 3")
    If '..ChooseDay(tState, 0) Return
    If '..WaitRows(tRun) Return
    Set tRows = ##class(OcuRush.Store.WeatherCall).Forecasts(tRun)
    Do $$$AssertEquals(tRows.%Get(0).day _ "|" _ tRows.%Get(0).outcome _ "|" _ tRows.%Get(0).series.error, "2|failed|not-reached", "the call armed after day 2 failed: the stub has exited")
    Do ..AssertLogged("OcuRush.Engine.Weather:Prefetch", "forecast-failed", 1, "one forecast-failed row: ")
    If '..Play(.tState, .tReply) Return
    Do ..AssertSample(##class(OcuRush.Test.Weather).Reading(tRun, 3), "nws-2026-12-08", "not-reached", "day 3: ")
    Do ..AssertLogged("OcuRush.Engine.Weather:Take", "weather-fallback", 1, "day 3: one weather-fallback row: ")
    Do $$$AssertEquals(..ForecastCount(tRun), 2, "after day 3 no forecast call is armed: it is the last day")
    Do ..ChooseDay(tState, 0)
}

/// Matrix "Prefetch at activation" (AC 1): with a game at day 0 and a stub that serves Body48, activating the season arms one forecast call of the current run on day 0, which ends
/// <b>kept</b> within 5 seconds, as the new game's does.
Method TestActivatingASeasonKeepsTheForecast()
{
    If '..StartLive("ok", ..Body48(), .tUrl) Return
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertEquals(..ForecastCount(tRun), 0, "no forecast call exists before the activation")
    Set tBefore = ..Stamped()
    Do $$$AssertStatusOK(..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON), "the season is activated")
    If '..WaitRows(tRun, .tTook) Return
    Set tAfter = ..Stamped()
    Do $$$AssertTrue(tTook <= ..#KEPTSECONDS, "the activation's forecast call had its outcome within " _ ..#KEPTSECONDS _ " seconds: " _ tTook)
    Do $$$AssertEquals(..ForecastCount(tRun), 1, "the activation armed one forecast call")
    Do ..AssertKept(##class(OcuRush.Store.WeatherCall).Forecasts(tRun).%Get(0), 0, tUrl, tBefore, tAfter, "the activation: ")
}

/// Matrix "Stalled service" (AC 3, AC 4; Rule 3): with a stub that waits 10 seconds, a new game and then day 1 at once, over HTTP, reach every scene within the content gate's limit
/// (the play-through's advance target times its limit factor) while the forecast fetch still has no outcome; the reading is the sample's with the fallback <b>no-series</b>, and no refresh is armed. The fetch then
/// gives up as <b>timeout</b> after 2900 to 3500 milliseconds, with one <b>forecast-failed</b> row, and the day's one <b>weather-fallback</b> row was written while it ran.
Method TestAStalledForecastDoesNotHoldTheAdvance()
{
    If '..StartLive("slow", 10, .tUrl) Return
    If '$$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200") Return
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tLimit = ##class(OcuRush.Engine.PlayThrough).#ADVANCETARGET * ##class(OcuRush.Engine.PlayThrough).#LIMITFACTOR
    Set tBegan = ..Elapsed()
    If '$$$AssertEquals(..AdvanceDay(.tReply), 200, "the day is advanced") Return
    Set tAnswered = ..Pending(tRun)
    Do ..ReadUntilScenes(.tState)
    Set tElapsed = ..Elapsed() - tBegan
    If '$IsObject($Get(tState)) || '$IsObject(tState.%Get("game")) Return
    Do $$$AssertEquals(tState.game.phase, "scenes", "the day reaches its scenes")
    Do $$$AssertTrue(tElapsed <= tLimit, "the advance reached its scenes within " _ tLimit _ " seconds: " _ tElapsed)
    Do $$$AssertEquals(tAnswered, 1, "the advance was answered while the forecast fetch had no outcome")
    Do $$$AssertEquals(..ForecastCount(tRun), 1, "no refresh was armed at day 1: a fetch was pending")
    Do ..AssertSample(##class(OcuRush.Test.Weather).Reading(tRun, 1), "nws-2026-12-07", "no-series", "day 1: ")
    If '..WaitRows(tRun) Return
    Set tRow = ##class(OcuRush.Store.WeatherCall).Forecasts(tRun).%Get(0)
    Do $$$AssertEquals(tRow.outcome _ "|" _ tRow.series.error, "failed|timeout", "the fetch gave up as a timeout")
    Do $$$AssertTrue((tRow.series.fetchMs >= 2900) && (tRow.series.fetchMs <= 3500), "after 2900 to 3500 milliseconds: " _ tRow.series.fetchMs)
    Do $$$AssertEquals(..ForecastCount(tRun), 1, "the run still has its one forecast call")
    Do ..AssertLogged("OcuRush.Engine.Weather:Prefetch", "forecast-failed", 1, "one forecast-failed row: ")
    Do ..AssertLogged("OcuRush.Engine.Weather:Take", "weather-fallback", 1, "one weather-fallback row: ")
    Do ..ChooseDay(tState, 0)
}

/// Matrix "Two fetches requested" (AC 4): with a stub that waits 10 seconds, two forecast calls (days 0 and 1) are armed and a reading is taken for day 1 at once: only one job fetches at a
/// time, so the reading is answered, with the sample, while both calls still have no outcome, and the second fetch ends at least 2 seconds after the first (its request went back unsent and was sent
/// again). Each outcome time is read with the elapsed-time counter.
Method TestOneForecastIsFetchedAtATime()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    If '..StartLive("slow", 10, .tUrl) Return
    Set tBegan = ..Elapsed()
    Do $$$AssertEquals(##class(OcuRush.Store.WeatherCall).Ahead(tRun, 0) _ ##class(OcuRush.Store.WeatherCall).Ahead(tRun, 1), "11", "two forecast calls are armed")
    Do $$$AssertEquals(##class(OcuRush.Store.WeatherCall).Ahead(tRun, 0) _ ##class(OcuRush.Store.WeatherCall).Ahead(tRun, 1), "00", "a second call for the same run and day is not armed")
    Set tSC = ##class(OcuRush.Engine.Weather).Call(tRun, 1, "2026-12-14", "nws-2026-12-07", .tReading)
    Do $$$AssertStatusOK(tSC, "the reading is answered")
    Do $$$AssertEquals(..Pending(tRun), 2, "the reading was answered while both forecast calls still had no outcome")
    Set tFirst = "", tSecond = ""
    For {
        Set tPending = ..Pending(tRun), tNow = ..Elapsed()
        If (tPending < 2) && (tFirst = "") Set tFirst = tNow
        If 'tPending {
            Set tSecond = tNow
            Quit
        }
        If tNow - tBegan >= ..#WAITSECONDS Quit
        Hang 0.02
    }
    Do $$$AssertTrue(tSecond '= "", "both fetches ended within " _ ..#WAITSECONDS _ " seconds")
    If tSecond '= "" Do $$$AssertTrue(tSecond - tFirst >= 2, "the second fetch ended at least 2 seconds after the first: " _ (tSecond - tFirst))
    Set tIter = ##class(OcuRush.Store.WeatherCall).Forecasts(tRun).%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Do $$$AssertEquals(tRow.outcome _ "|" _ tRow.series.error, "failed|timeout", "the fetch of day " _ tRow.day _ " gave up as a timeout")
    }
    Do $$$AssertEquals(##class(OcuRush.Test.Weather).Reading(tRun, 1).payload.fallback, "no-series", "the reading used the sample")
}

/// Matrix "Failed prefetch" and "No series covers" (AC 2): for each of <b>http-503</b> (a stub that answers 503), <b>no-url</b> (no stored address), <b>bad-answer</b> (a stub whose answer is not a
/// forecast) and <b>not-reached</b> (an address nothing listens at), in process, <b>Ahead</b> arms the fetch, the call ends <b>failed</b> with its series <b>{error, fetchMs}</b> (no <b>fetchMs</b> for
/// <b>no-url</b>), one <b>forecast-failed</b> row is logged, and the day's reading, taken with <b>Take</b>, is the sample's with the fallback naming the code and one <b>weather-fallback</b> row. Each case ends with a reset.
Method TestAFailedForecastIsNamedInTheFallback()
{
    Set tCases = $ListBuild("http-503", "no-url", "bad-answer", "not-reached")
    For i = 1:1:$ListLength(tCases) {
        Set tCode = $List(tCases, i), tRun = ##class(OcuRush.Engine.Reset).Run(), tUrl = "", tLabel = tCode _ ": "
        Do ..MarkEngineLog()
        If tCode = "http-503" {
            If '..StartLive("fail", 503, .tUrl) Return
        } ElseIf tCode = "bad-answer" {
            If '..StartLive("ok", "{}", .tUrl) Return
        } Else {
            Set tUrl = $Select(tCode = "not-reached": ##class(OcuRush.Test.PlayThroughRun).#CLOSED, 1: "")
            Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", tUrl, ##class(OcuRush.Test.Weather).#POINT), tLabel _ "the weather mode is live")
        }
        Do $$$AssertEquals(##class(OcuRush.Engine.Weather).Ahead(tRun, 0, 1), 1, tLabel _ "the fetch is armed")
        If '..WaitRows(tRun) Return
        Set tRow = ##class(OcuRush.Store.WeatherCall).Forecasts(tRun).%Get(0)
        Do $$$AssertEquals(tRow.day _ "|" _ tRow.outcome _ "|" _ tRow.series.error, "0|failed|" _ tCode, tLabel _ "the call failed with its code")
        If tCode = "no-url" {
            Do $$$AssertEquals(tRow.series.%IsDefined("fetchMs"), 0, tLabel _ "no fetch was made, so the series has no fetch duration")
        } Else {
            Do $$$AssertTrue((tRow.series.fetchMs >= 0) && (tRow.series.fetchMs < 3000), tLabel _ "the attempt ended at once: " _ tRow.series.fetchMs)
        }
        Set tRows = ..LogRows("OcuRush.Engine.Weather:Prefetch", "forecast-failed")
        Do $$$AssertEquals(tRows.%Size(), 1, tLabel _ "one forecast-failed row: " _ ..RowCodes(tRows))
        If tRows.%Size() = 1 Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).run _ "|" _ tRows.%Get(0).day _ "|" _ tRows.%Get(0).subject, "failure|" _ tRun _ "|0|OCR-" _ tRun _ "-D0-forecast", tLabel _ "it is a failure of the run's day 0, whose subject is the forecast's")
        Set tSC = ##class(OcuRush.Engine.Weather).Take(tRun, 1, "2026-12-14", "live", "nws-2026-12-07", .tOutcome)
        Do $$$AssertEquals(tSC _ "|" _ tOutcome, "1|written", tLabel _ "the day's reading is written")
        Set tReading = ##class(OcuRush.Test.Weather).Reading(tRun, 1)
        Do ..AssertSample(tReading, "nws-2026-12-07", tCode, tLabel)
        If $IsObject(tReading) Do $$$AssertEquals(tReading.peakHumidity _ "|" _ tReading.peakAt, "93|2026-12-07T05:00:00Z", tLabel _ "its peak is the sample's")
        Set tRows = ..LogRows("OcuRush.Engine.Weather:Take", "weather-fallback")
        Do $$$AssertEquals(tRows.%Size(), 1, tLabel _ "one weather-fallback row: " _ ..RowCodes(tRows))
        If tRows.%Size() = 1 Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).run _ "|" _ tRows.%Get(0).day _ "|" _ tRows.%Get(0).subject, "failure|" _ tRun _ "|1|OCR-" _ tRun _ "-D1-humidity-1", tLabel _ "it is a failure of day 1, whose subject is the reading's uid")
        Do ..AssertLogHoldsNoPassword(tLabel)
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), tLabel _ "the game is reset")
    }
}

/// A forecast call that has no outcome blocks a new fetch only while it is younger than <b>CLAIMSECONDS</b> (DW-157): a call armed by a new game carries the time it was armed; with its outcome removed
/// and that time 0 seconds old, <b>Ahead</b> arms nothing; with the time 2 minutes old, <b>Ahead</b> arms it again, the row keeps its one place for the day, carries a newer time and gets a new outcome (<b>failed</b> <b>not-reached</b>, because the stub that served the new game's fetch has exited).
Method TestAClaimWithNoOutcomeExpiresAndIsArmedAgain()
{
    If '..StartLive("ok", ..Body48(), .tUrl) Return
    Set tBefore = ..Stamped()
    If '$$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200") Return
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    If '..WaitRows(tRun) Return
    Set tArmed = $Extract(##class(OcuRush.Store.WeatherCall).Forecasts(tRun).%Get(0).armedAt, 1, 19) _ "Z"
    Do $$$AssertTrue(('(tBefore ] tArmed)) && ('(tArmed ] ..Stamped())), "the call carries the time it was armed: " _ tArmed _ " (not before " _ tBefore _ ")")
    Set tFresh = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.WeatherCall SET Outcome = NULL, Series = NULL, Sent = 1, ArmedAt = ? WHERE Run = ? AND Kind = 'forecast'", ##class(OcuRush.Store.CallLog).Stamp(), tRun)
    Do $$$AssertEquals(tFresh.%SQLCODE, 0, "the call is made a claim that has no outcome, armed just now")
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).Ahead(tRun, 0, 1), 0, "a claim 0 seconds old blocks a new fetch")
    Do $$$AssertEquals(..Pending(tRun) _ "|" _ ..ForecastCount(tRun), "1|1", "and it is still the one pending call")
    Set tOld = ..MinutesAgo(2)
    Set tStale = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.WeatherCall SET ArmedAt = ? WHERE Run = ? AND Kind = 'forecast'", tOld, tRun)
    Do $$$AssertEquals(tStale.%SQLCODE, 0, "the claim is made 2 minutes old")
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).Ahead(tRun, 0, 1), 1, "a claim 2 minutes old is armed again")
    If '..WaitRows(tRun) Return
    Set tRow = ##class(OcuRush.Store.WeatherCall).Forecasts(tRun).%Get(0)
    Do $$$AssertEquals(..ForecastCount(tRun) _ "|" _ tRow.outcome _ "|" _ tRow.series.error, "1|failed|not-reached", "the day still has its one call, and a fetch was made again: it ends failed, as the stub that served the new game's fetch has exited")
    Do $$$AssertTrue(($Extract(tRow.armedAt, 1, 19) _ "Z") ] tOld, "its armed time is newer than the old claim's: " _ tRow.armedAt)
}

/// AC 5 (Rule 3): a series of an earlier run is never used. (a) A <b>kept</b> Body48 series of run - 1 is in the store, and live mode has no address: day 1, over HTTP, falls back
/// <b>no-series</b>; the row is deleted after. (b) With a stub that serves Body48, a new game keeps the series; then with an address nothing listens at a new game leaves no row of the
/// earlier run, its own call fails <b>not-reached</b>, and day 1 over HTTP falls back <b>not-reached</b>.
Method TestASeriesOfAnEarlierRunIsNeverUsed()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tOld = tRun - 1
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", "", ##class(OcuRush.Test.Weather).#POINT), "the weather mode is live, with no address")
    Set tSeries = {"source": "http://127.0.0.1:1/forecast/hourly", "fetchedAt": "2026-12-14T10:00:00Z", "fetchMs": 50, "coordinates": (##class(OcuRush.Test.Weather).#POINT), "hours": ([].%FromJSON(..Hours48()))}
    Set tInsert = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO OcuRush_Store.WeatherCall (Run, Day, Mode, Kind, Sent, Outcome, Series) VALUES (?, 0, 'live', 'forecast', 1, 'kept', ?)", tOld, tSeries.%ToJSON())
    Do $$$AssertEquals(tInsert.%SQLCODE, 0, "a kept series of the earlier run is in the store")
    Set tOldId = tInsert.%ROWID
    Do $$$AssertEquals(##class(OcuRush.Store.WeatherCall).Forecasts(tRun).%Size(), 0, "the current run has no forecast call")
    Do $$$AssertEquals(##class(OcuRush.Store.WeatherCall).Forecasts(tOld).%Size(), 1, "the earlier run has its one")
    If '..Play(.tState, .tReply) Return
    Do ..AssertSample(##class(OcuRush.Test.Weather).Reading(tRun, 1), "nws-2026-12-07", "no-series", "the earlier run's series: ")
    If '..WaitRows(tRun) Return
    Set tDelete = ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.WeatherCall WHERE ID = ?", tOldId)
    Do $$$AssertEquals(tDelete.%SQLCODE, 0, "the earlier run's row is deleted")
    Do ..ChooseDay(tState, 0)
    Do ##class(OcuRush.Test.SupplierOnTimeGame).Settle()
    If '..StartLive("ok", ..Body48(), .tUrl) Return
    If '$$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200") Return
    Set tFirst = ##class(OcuRush.Engine.Reset).Run()
    If '..WaitRows(tFirst) Return
    Do $$$AssertEquals(##class(OcuRush.Store.WeatherCall).Forecasts(tFirst).%Get(0).outcome, "kept", "the new game kept the forecast")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", ##class(OcuRush.Test.PlayThroughRun).#CLOSED, ##class(OcuRush.Test.Weather).#POINT), "the weather mode is live, with an address nothing listens at")
    If '$$$AssertEquals(..Post("/game", .tNew), 200, "a second new game is answered 200") Return
    Set tSecond = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertEquals(tSecond, tFirst + 1, "the run moved on")
    If '..WaitRows(tSecond) Return
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.WeatherCall WHERE Run <> ?", tSecond), 0, "no call of an earlier run is left")
    Set tRow = ##class(OcuRush.Store.WeatherCall).Forecasts(tSecond).%Get(0)
    Do $$$AssertEquals(##class(OcuRush.Store.WeatherCall).Forecasts(tSecond).%Size() _ "|" _ tRow.outcome _ "|" _ tRow.series.error, "1|failed|not-reached", "the new run's own call failed")
    If '..Play(.tState, .tReply) Return
    Do ..AssertSample(##class(OcuRush.Test.Weather).Reading(tSecond, 1), "nws-2026-12-07", "not-reached", "the new run: ")
    If '..WaitRows(tSecond) Return
    Do ..ChooseDay(tState, 0)
}

/// Matrix "Stale fetch" and "Reset during a fetch" (AC 4, AC 5). (a) A forecast call of run - 1, with a stub at the stored address, ends <b>refused</b> with no series and no request (the stub saw none),
/// and one <b>stale-run</b> refusal is logged from <b>Prefetch</b>. (b) <b>Prefetch</b> of a call of the current run while the game is marked <b>resetting</b> is <b>refused</b>, with one <b>resetting</b>
/// refusal and no request; the game is put back after. (c) With a stub that waits 10 seconds and a fetch in flight (the fetch lock is held), a reset is OK within the gate's reset limit, does not wait for the fetch,
/// and the fetch then finds its call gone: no forecast call is left, no <b>forecast-failed</b> row is written, any refusal is <b>resetting</b>, and the lock is free within 4 seconds.
Method TestAForecastOfAnEarlierRunIsRefused()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tOld = tRun - 1
    If '..StartLive("ok", ..Body48(), .tUrl) Return
    Set tInsert = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO OcuRush_Store.WeatherCall (Run, Day, Mode, Kind, Sent) VALUES (?, 0, 'live', 'forecast', 0)", tOld)
    Do $$$AssertEquals(tInsert.%SQLCODE, 0, "(a) a forecast call of the earlier run is armed")
    Set tId = tInsert.%ROWID, tOutcome = ""
    Set tBegan = ..Elapsed()
    While (tOutcome = "") && (..Elapsed() - tBegan < ..#WAITSECONDS) {
        Hang 0.02
        Set tOutcome = ##class(OcuRush.Store.WeatherCall).OutcomeOf(tId)
    }
    Do $$$AssertEquals(tOutcome, "refused", "(a) the item refuses it")
    Set tRow = ##class(OcuRush.Store.WeatherCall).Forecasts(tOld).%Get(0)
    Do $$$AssertEquals(tRow.series, "", "(a) it has no series")
    Do $$$AssertEquals(##class(OcuRush.Test.WeatherStub).Seen().path, "", "(a) the stub saw no request")
    Do ..AssertLogged("OcuRush.Engine.Weather:Prefetch", "stale-run", 1, "(a) one stale-run refusal: ")
    Do ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.WeatherCall WHERE ID = ?", tId)
    Do ..MarkEngineLog()
    Set tMark = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    Do $$$AssertEquals(tMark.%ROWCOUNT, 1, "(b) the game is marked resetting")
    Set tArm = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO OcuRush_Store.WeatherCall (Run, Day, Mode, Kind, Sent) VALUES (?, 0, 'live', 'forecast', 1)", tRun)
    Set tId = tArm.%ROWID
    Set tSC = ##class(OcuRush.Engine.Weather).Prefetch(tId, tRun, 0, .tOutcome)
    Do $$$AssertEquals(tSC _ "|" _ tOutcome, "1|refused", "(b) Prefetch refuses a call of the current run during a reset")
    Do $$$AssertEquals(##class(OcuRush.Store.WeatherCall).OutcomeOf(tId), "refused", "(b) the call ends refused")
    Do $$$AssertEquals(##class(OcuRush.Test.WeatherStub).Seen().path, "", "(b) the stub saw no request")
    Do ..AssertLogged("OcuRush.Engine.Weather:Prefetch", "resetting", 1, "(b) one resetting refusal: ")
    Do ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.WeatherCall WHERE ID = ?", tId)
    Do ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'ready'")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 0, "(b) the game is ready again")
    Do ..MarkEngineLog()
    If '..StartLive("slow", 10, .tSlow) Return
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).Ahead(tRun, 0, 1), 1, "(c) the fetch is armed")
    Set tName = ##class(OcuRush.Engine.Weather).#FETCHLOCK, tHeld = 0, tBegan = ..Elapsed()
    While 'tHeld && (..Elapsed() - tBegan < ..#WAITSECONDS) {
        Set tHeld = ($Get(^$LOCK(tName, "OWNER")) '= "")
        If 'tHeld Hang 0.02
    }
    If '$$$AssertTrue(tHeld, "(c) a fetch is in flight: the fetch lock is held") Return
    Set tReset = ..Elapsed()
    Set tSC = ##class(OcuRush.Engine.Reset).Reset()
    Set tTook = ..Elapsed() - tReset
    Do $$$AssertStatusOK(tSC, "(c) the reset is OK")
    Set tLimit = ##class(OcuRush.Engine.PlayThrough).#RESETTARGET * ##class(OcuRush.Engine.PlayThrough).#LIMITFACTOR
    Do $$$AssertTrue(tTook <= tLimit, "(c) the reset did not wait for the fetch: " _ tTook _ " of " _ tLimit _ " seconds")
    Set tFree = 0, tBegan = ..Elapsed()
    While 'tFree && (..Elapsed() - tBegan < 4) {
        Set tFree = ($Get(^$LOCK(tName, "OWNER")) = "")
        If 'tFree Hang 0.02
    }
    Do $$$AssertTrue(tFree, "(c) the fetch lock is free within 4 seconds")
    // The job keeps or refuses and logs after it lets the fetch lock go: let it finish before the log is read.
    Hang 0.5
    Do $$$AssertEquals(..ForecastCount(tRun), 0, "(c) no forecast call is left")
    Do ..AssertLogged("OcuRush.Engine.Weather:Prefetch", "forecast-failed", 0, "(c) no forecast-failed row: ")
    Set tRows = ..LogRows("OcuRush.Engine.Weather:Prefetch"), tOther = 0, tIter = tRows.%GetIterator()
    While tIter.%GetNext(, .tLogged) {
        If tLogged.code '= "resetting" Set tOther = tOther + 1
    }
    Do $$$AssertEquals(tOther, 0, "(c) any refusal of the fetch is resetting: " _ ..RowCodes(tRows))
}

/// The provenance time <var>minutes</var> minutes ago as <b>YYYY-MM-DDTHH:MM:SSZ</b>, cut to whole seconds as a fetch time is.
ClassMethod MinutesAgo(minutes As %Integer) As %String
{
    Set tNow = $ZDateTimeH($Translate($Extract(##class(OcuRush.Store.CallLog).Stamp(), 1, 19), "T", " "), 3)
    Set tSeconds = ($Piece(tNow, ",", 1) * 86400) + $Piece(tNow, ",", 2) - (minutes * 60)
    Return $Translate($ZDateTime((tSeconds \ 86400) _ "," _ (tSeconds # 86400), 3, 1), " ", "T") _ "Z"
}

/// Matrix "Reuse" (AC 7, DW-135, U-57): with a stub that serves Body48 once and exits, a new game over HTTP keeps the series; a second new game within the hour, for the same address and point, gives the new
/// run one forecast call, on day 0, <b>kept</b> and already sent (it is not armed), that holds the first series verbatim (the same fetch time, address, point and 48 hours), with no outcome pending and no
/// forecast-failed row, since no second request was made (the stub is gone, and a second request would have failed not-reached). Day 1 of the new run, advanced over HTTP, reads <b>live</b> from that
/// series. The first run's row is gone, as every reset clears the store.
Method TestTwoNewGamesInsideTheHourMakeOneRequest()
{
    If '..StartLive("ok", ..Body48(), .tUrl) Return
    If '$$$AssertEquals(..Post("/game", .tNew), 200, "the first new game is answered 200") Return
    Set tFirst = ##class(OcuRush.Engine.Reset).Run()
    If '..WaitRows(tFirst) Return
    Set tRow = ##class(OcuRush.Store.WeatherCall).Forecasts(tFirst).%Get(0)
    If '$$$AssertEquals(tRow.outcome, "kept", "the first new game kept the forecast") Return
    Set tSeries = tRow.series
    Do $$$AssertEquals(##class(OcuRush.Test.WeatherStub).Seen().path, "/forecast/hourly", "the stub saw its one request")
    Do ..MarkEngineLog()
    If '$$$AssertEquals(..Post("/game", .tNewAgain), 200, "the second new game is answered 200") Return
    Set tSecond = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertEquals(tSecond, tFirst + 1, "the run moved on")
    Do $$$AssertEquals(..Pending(tSecond), 0, "no forecast call of the new run waits for an outcome: none was armed")
    Do $$$AssertEquals(..ForecastCount(tSecond), 1, "the new run has one forecast call")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.WeatherCall WHERE Run <> ?", tSecond), 0, "no call of the first run is left")
    Set tCopy = ##class(OcuRush.Store.WeatherCall).Forecasts(tSecond).%Get(0)
    If '$$$AssertTrue($IsObject(tCopy), "the new run's call is there") Return
    Do $$$AssertEquals(tCopy.day _ "|" _ tCopy.outcome, "0|kept", "it is the day-0 call of the new run, kept")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Run, Mode, Sent, Kind FROM OcuRush_Store.WeatherCall WHERE ID = ?", tCopy.id)
    Do tRS.%Next()
    Do $$$AssertEquals(tRS.%GetData(1) _ "|" _ tRS.%GetData(2) _ "|" _ tRS.%GetData(3) _ "|" _ tRS.%GetData(4), tSecond _ "|live|1|forecast", "it is the new run's own live forecast row, already sent")
    Do $$$AssertEquals(tCopy.series.%ToJSON(), tSeries.%ToJSON(), "it holds the first series verbatim")
    Do $$$AssertEquals(tCopy.series.fetchedAt _ "|" _ tCopy.series.source _ "|" _ tCopy.series.coordinates _ "|" _ tCopy.series.hours.%Size(), tSeries.fetchedAt _ "|" _ tUrl _ "|" _ ##class(OcuRush.Test.Weather).#POINT _ "|48", "with the first fetch's time, the stub's address, the point and 48 hours")
    Do ..AssertLogged("OcuRush.Engine.Weather:Prefetch", "forecast-failed", 0, "no forecast-failed row: no second request was made: ")
    Set tDayOne = ##class(OcuRush.Test.Weather).SampleHours("nws-2026-12-07").%ToJSON()
    If '..Play(.tState, .tReply) Return
    Do ..AssertFromSeries(##class(OcuRush.Test.Weather).Reading(tSecond, 1), tCopy.series, tDayOne, 93, "2026-12-07T05:00:00Z", "day 1: ")
    Do $$$AssertEquals(..ForecastCount(tSecond), 1, "after day 1 the new run still has its one forecast call")
    // Matrix "Earlier run": a fetch of the run before is refused as stale, and the new run's copy stays as it was.
    Do ..MarkEngineLog()
    Set tOldId = ..PutKept(tFirst, tUrl)
    Set tSC = ##class(OcuRush.Engine.Weather).Prefetch(tOldId, tFirst, 0, .tOutcome)
    Do $$$AssertEquals(tSC _ "|" _ tOutcome, "1|refused", "an earlier run's fetch is refused")
    Do ..AssertLogged("OcuRush.Engine.Weather:Prefetch", "stale-run", 1, "one stale-run refusal: ")
    Set tAfterCopy = ##class(OcuRush.Store.WeatherCall).Forecasts(tSecond).%Get(0)
    Do $$$AssertEquals(..ForecastCount(tSecond) _ "|" _ tAfterCopy.id _ "|" _ tAfterCopy.outcome _ "|" _ (tAfterCopy.series.%ToJSON() = tSeries.%ToJSON()), "1|" _ tCopy.id _ "|kept|1", "the new run's copy is the same row, kept, with the first series")
    Do ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.WeatherCall WHERE ID = ?", tOldId)
    Do ..ChooseDay(tState, 0)
}

/// Puts a kept forecast call of run <var>run</var> into the store, already sent, so that no background job claims it: a series fetched <var>minutes</var> minutes ago for the address <var>url</var> and the
/// warehouse's point, with the 48 hours of Body48. Returns its id.
ClassMethod PutKept(run As %Integer, url As %String, minutes As %Integer = 0) As %Integer
{
    Set tSeries = {"source": (url), "fetchedAt": (..MinutesAgo(minutes)), "fetchMs": 50, "coordinates": (##class(OcuRush.Test.Weather).#POINT), "hours": ([].%FromJSON(..Hours48()))}
    Set tInsert = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO OcuRush_Store.WeatherCall (Run, Day, Mode, Kind, Sent, Outcome, Series) VALUES (?, 0, 'live', 'forecast', 1, 'kept', ?)", run, tSeries.%ToJSON())
    Return $Select(tInsert.%SQLCODE = 0: tInsert.%ROWID, 1: "")
}

/// The gates of the copy (DW-135): a fresh kept forecast for the stored address and point is copied only by a new game in live mode. (a) In live mode, <b>Reusable</b> gives the series, and a plain
/// <b>Reset</b>, which is not a new game, leaves the run with no forecast call. (b) In recorded mode, with the same address and point stored and the same fresh series, <b>Reusable</b> gives none and
/// <b>POST /game</b> leaves the new run with no forecast call.
Method TestOnlyALiveNewGameCopiesTheForecast()
{
    Set tClosed = ##class(OcuRush.Test.PlayThroughRun).#CLOSED, tPoint = ##class(OcuRush.Test.Weather).#POINT
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", tClosed, tPoint), "(a) the weather mode is live, with an address nothing listens at")
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertTrue(..PutKept(tRun, tClosed) > 0, "(a) a fresh kept series is put in")
    Do $$$AssertTrue($IsObject(##class(OcuRush.Engine.Weather).Reusable()), "(a) it is reusable")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "(a) the game is reset, not started anew")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "(a) the run did not move")
    Do $$$AssertEquals(..ForecastCount(tRun), 0, "(a) a plain reset copies no forecast")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("recorded", tClosed, tPoint), "(b) the weather mode is recorded, with the same address and point")
    Do $$$AssertTrue(..PutKept(tRun, tClosed) > 0, "(b) a fresh kept series is put in")
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).Reusable(), "", "(b) in recorded mode no series is reusable")
    If '$$$AssertEquals(..Post("/game", .tNew), 200, "(b) a new game is answered 200") Return
    Set tNext = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertEquals(tNext, tRun + 1, "(b) the run moved on")
    Do $$$AssertEquals(..ForecastCount(tNext), 0, "(b) a recorded-mode new game copies no forecast")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.WeatherCall WHERE Kind = 'forecast'"), 0, "(b) no forecast call is left")
}

/// Matrix "No reuse" (AC 7): a kept series that is not good for a new game is not copied, and the new game arms its own fetch, which fails not-reached at the closed address: (a) a series fetched 61 minutes
/// ago, for the stored address and point; (b) a series fetched just now for another address. Each is a kept forecast call of the run before the new game, put in already sent (<method>PutKept</method>),
/// so that no background job claims it: just before the new game it is still the newest kept series, and it is not reusable.
/// After the new game the new run has one call, which ends <b>failed</b> with <b>not-reached</b>, and no call of the run before is left.
Method TestAnOldForecastIsNotReused()
{
    Set tClosed = ##class(OcuRush.Test.PlayThroughRun).#CLOSED, tPoint = ##class(OcuRush.Test.Weather).#POINT
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", tClosed, tPoint), "the weather mode is live, with an address nothing listens at")
    For tCase = 1, 2 {
        Set tLabel = $Select(tCase = 1: "an old series: ", 1: "a series of another address: ")
        If tCase = 2 Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), tLabel _ "the game is reset, which clears the first case's calls")
        Set tRun = ##class(OcuRush.Engine.Reset).Run()
        Set tSource = $Select(tCase = 1: tClosed, 1: "http://127.0.0.1:1/other/forecast/hourly")
        Do $$$AssertTrue(..PutKept(tRun, tSource, $Select(tCase = 1: 61, 1: 0)) > 0, tLabel _ "a kept forecast call of the run is put in, already sent")
        Set tNewest = ##class(OcuRush.Store.WeatherCall).Newest()
        Do $$$AssertEquals($Select($IsObject(tNewest): tNewest.source, 1: ""), tSource, tLabel _ "it is the newest kept series")
        Do $$$AssertNotTrue($IsObject(##class(OcuRush.Engine.Weather).Reusable()), tLabel _ "it is not reusable")
        If '$$$AssertEquals(..Post("/game", .tNew), 200, tLabel _ "a new game is answered 200") Return
        Set tNext = ##class(OcuRush.Engine.Reset).Run()
        Do $$$AssertEquals(tNext, tRun + 1, tLabel _ "the run moved on")
        If '..WaitRows(tNext) Return
        Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.WeatherCall WHERE Run <> ?", tNext), 0, tLabel _ "no call of the earlier run is left")
        Set tRows = ##class(OcuRush.Store.WeatherCall).Forecasts(tNext)
        Set tCall = tRows.%Get(0)
        Do $$$AssertEquals(tRows.%Size() _ "|" _ tCall.day _ "|" _ tCall.outcome _ "|" _ tCall.series.error, "1|0|failed|not-reached", tLabel _ "the new run armed its own fetch, which failed: the series was not copied")
    }
}

}
