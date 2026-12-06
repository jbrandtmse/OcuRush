/// Pins task 3's weather reading (Story 3.3, AD-14, AD-5, AD-19) over real HTTP as the unprivileged web user, on an installed instance whose active
/// season is <b>fixture-3day</b> and whose production runs <b>OcuRush Weather</b>. Each advance of the three days writes that day's one
/// <b>HumidityReading</b> row from the day's recorded sample (<b>fixture-3day</b> names the wet sample for day 1 and the dry one for days 2 and 3), which the
/// advance reads back through the gateway; live mode, with a local stub (<class>OcuRush.Test.WeatherStub</class>) as the forecast address, writes the
/// stub's forecast, and falls back to the day's sample when the stub fails or is slow; a request of an earlier run writes nothing; and the call is made after
/// the plan and before phase 1, with no world lock held; a call the item does not answer stops the advance before phase 1 and is armed again by the retry, and a
/// season that names no sample makes no call. No test reaches the real forecast service. Each test starts in recorded mode and its weather settings are put back after it (<class>OcuRush.Test.GameCase</class>).
Class OcuRush.Test.Weather Extends OcuRush.Test.SupplierSceneCase
{

/// The coordinates of every reading: the warehouse's, rounded to 4 places.
Parameter POINT = "40.2641,-76.7954";

/// The address of the recorded samples' source.
Parameter SOURCE = "https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly";

/// The data API name of the readings.
Parameter READINGS = "humidityreadings";

/// The UTC time, YYYY-MM-DDTHH:MM:SSZ, of <var>local</var>, a time written YYYY-MM-DDTHH:MM:SS+HH:MM or -HH:MM.
ClassMethod UtcOf(local As %String) As %String
{
    Set tH = $ZDateTimeH($Translate($Extract(local, 1, 19), "T", " "), 3)
    Set tOffset = ($Extract(local, 21, 22) * 3600) + ($Extract(local, 24, 25) * 60)
    Set tSeconds = ($Piece(tH, ",", 1) * 86400) + $Piece(tH, ",", 2) - $Select($Extract(local, 20) = "-": -tOffset, 1: tOffset)
    Return $Translate($ZDateTime((tSeconds \ 86400) _ "," _ (tSeconds # 86400), 3, 1), " ", "T") _ "Z"
}

/// The hours of the accepted season's sample <var>name</var>, converted here: a dynamic array of <b>{at, humidity}</b>, one for each of its first 24 periods.
ClassMethod SampleHours(name As %String) As %DynamicArray
{
    Do ##class(OcuRush.Season.Active).Copy(.tSeason)
    Set tPeriods = tSeason.sampleObjects.GetAt(name).properties.periods
    Set tHours = []
    For i = 1:1:24 {
        Set tPeriod = tPeriods.GetAt(i)
        Do tHours.%Push({"at": (..UtcOf(tPeriod.startTime)), "humidity": (tPeriod.relativeHumidity.value)})
    }
    Return tHours
}

/// The JSON text of the accepted season's sample <var>name</var>, the body of a forecast stub.
ClassMethod SampleText(name As %String) As %String
{
    Do ##class(OcuRush.Season.Active).Copy(.tSeason)
    Do tSeason.sampleObjects.GetAt(name).%JSONExportToString(.tText)
    Return tText
}

/// The reading of day <var>day</var> of run <var>run</var> as the product holds it, with its payload parsed; "" when there is none.
ClassMethod Reading(run As %Integer, day As %Integer) As %DynamicObject
{
    Set tSC = ##class(OcuRush.Product.Dataset).GetRecord(..#READINGS, "OCR-" _ run _ "-D" _ day _ "-humidity-1", .tRecord, , .tHttp)
    If (tHttp '= 200) || '$IsObject(tRecord) Return ""
    Set tRecord.payload = {}.%FromJSON(tRecord.payload)
    Return tRecord
}

/// The keys of <var>object</var>, comma separated, in the order it holds them.
ClassMethod Keys(object As %DynamicObject) As %String
{
    Set tKeys = "", tIter = object.%GetIterator()
    While tIter.%GetNext(.tKey) {
        Set tKeys = tKeys _ $Select(tKeys = "": "", 1: ",") _ tKey
    }
    Return tKeys
}

/// The number of readings of run <var>run</var> in the product.
ClassMethod Readings(run As %Integer) As %Integer
{
    Do ##class(OcuRush.Product.Dataset).ListRecords(..#READINGS, .tRows, 1000, "", {"run": (run)})
    Return $Select($IsObject($Get(tRows)): tRows.%Size(), 1: -1)
}

/// Advances the game one day over HTTP, checks the answer's keys, and reads the state until its scenes are ready; <var>state</var> returns the state and
/// <var>reply</var> the answer. Returns 1 when the day reached its scenes.
Method Play(Output state, Output reply) As %Boolean
{
    Do $$$AssertEquals(..AdvanceDay(.reply), 200, "the day is advanced")
    Do $$$AssertEquals(..Keys(reply), "run,game,events", "the advance's answer keeps its keys")
    Do ..ReadUntilScenes(.state)
    Return $IsObject($Get(state)) && $IsObject(state.%Get("game")) && (state.game.phase = "scenes")
}

/// Asserts the reading <var>reading</var> of day <var>day</var> of run <var>run</var> as a recorded reading of the sample <var>sample</var>: its columns
/// against the literals the sample's recording gives (<var>peak</var> at <var>peakAt</var>), and its payload against the sample's own periods.
Method AssertRecorded(reading As %DynamicObject, run As %Integer, day As %Integer, date As %String, sample As %String, peak As %Integer, peakAt As %String, label As %String)
{
    If '$$$AssertTrue($IsObject(reading), label _ "the day has a reading") Return
    Do $$$AssertEquals(reading.uid _ "|" _ reading.run _ "|" _ reading.day _ "|" _ reading.gameDate, "OCR-" _ run _ "-D" _ day _ "-humidity-1|" _ run _ "|" _ day _ "|" _ date, label _ "its uid, run, day and game date")
    Do $$$AssertEquals(reading.mode _ "|" _ reading.source _ "|" _ reading.fetchedAt, "recorded|" _ ..#SOURCE _ "|2026-12-06T10:57:29Z", label _ "it is recorded, from the sample's source, fetched when the sample was")
    Do $$$AssertEquals(reading.peakHumidity _ "|" _ reading.peakAt, peak _ "|" _ peakAt, label _ "its peak and the hour of it")
    Set tPayload = reading.payload
    Do $$$AssertEquals(..Keys(tPayload), "requested,coordinates,sample,hours", label _ "its payload holds the request, the point, the sample and the hours, and no fallback")
    Do $$$AssertEquals(tPayload.requested _ "|" _ tPayload.coordinates _ "|" _ tPayload.sample, "recorded|" _ ..#POINT _ "|" _ sample, label _ "the request, the point and the sample")
    Do $$$AssertEquals(tPayload.hours.%Size(), 24, label _ "24 hours")
    Do $$$AssertEquals(tPayload.hours.%ToJSON(), ..SampleHours(sample).%ToJSON(), label _ "the hours are the sample's periods")
}

/// AC 1, AC 7 (the Integration AC): each advance of the three days writes the day's one reading in recorded mode, as the matrix says, and the advance reads it
/// back through the gateway with the run, the day and the uid. The wet sample is day 1's (peak 93) and the dry one days 2 and 3 (peak 82); each of the three readings has
/// the sample's real fetch time and source and its 24 hours. A new game then leaves no reading of the old run and no weather call, and the fingerprint is the starting one.
Method TestEachAdvanceWritesTheDaysRecordedReading()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertEquals(##class(OcuRush.Engine.Config).WeatherMode(), "recorded", "the stack plays in recorded mode")
    Set tDays = $ListBuild($ListBuild("nws-2026-12-07", 93, "2026-12-07T05:00:00Z"), $ListBuild("nws-2026-12-08", 82, "2026-12-09T03:00:00Z"), $ListBuild("nws-2026-12-08", 82, "2026-12-09T03:00:00Z"))
    For tDay = 1:1:3 {
        Set tPlan = $List(tDays, tDay)
        If '..Play(.tState, .tReply) Return
        Set tUid = "OCR-" _ tRun _ "-D" _ tDay _ "-humidity-1"
        Do ..AssertRecorded(..Reading(tRun, tDay), tRun, tDay, tState.game.date, $List(tPlan, 1), $List(tPlan, 2), $List(tPlan, 3), "day " _ tDay _ ": ")
        Do $$$AssertEquals(..Readings(tRun), tDay, "day " _ tDay _ ": the run has " _ tDay _ " reading(s), one for each day played")
        Set tReads = [].%FromJSON(..CallRows(tRun, tDay, tUid)), tGets = 0
        Set tIter = tReads.%GetIterator()
        While tIter.%GetNext(, .tRead) {
            If (tRead.method = "GET") && (tRead.path = (..#DATAPATH _ ..#READINGS _ "/" _ tUid)) Set tGets = tGets + 1
        }
        Do $$$AssertEquals(tGets, 1, "day " _ tDay _ ": the call log holds one GET of the reading with the run, the day and the uid")
        If '..ChooseDay(tState, 0) Return
    }
    Do ##class(OcuRush.Test.SupplierOnTimeGame).Settle()
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200")
    Do $$$AssertEquals(..Readings(tRun), 0, "no reading of the old run is left")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.WeatherCall"), 0, "no weather call is left in the store")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tNow), "the fingerprint is read")
    Set tStarting = ##class(OcuRush.Engine.Snapshot).Starting()
    Do $$$AssertEquals(##class(OcuRush.Engine.Snapshot).Differences(tNow, tStarting), "", "the new game's fingerprint is the starting one")
}

/// AC 2: in live mode with a stub that answers the dry sample (not day 1's own wet one, so the served hours differ from the day's recorded ones), the reading is live: its
/// source is the stub's address, its fetch time is the real time of the fetch to the second (between the stamps before and after the advance), its peak is the served
/// forecast's, its payload says it was asked live with the time the fetch took, the stub's hours, and holds no sample and no fallback.
Method TestALiveForecastIsUsedWhenItAnswers()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tBody = ##class(OcuRush.Test.WeatherStub).Body(..SampleText("nws-2026-12-08"))
    If '$$$AssertStatusOK(##class(OcuRush.Test.WeatherStub).Start("ok", tBody, .tUrl), "the stub is started") Return
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", tUrl, ..#POINT), "the weather mode is live, with the stub's address")
    Set tBefore = $Extract(##class(OcuRush.Store.CallLog).Stamp(), 1, 19) _ "Z"
    If '..Play(.tState, .tReply) Return
    Set tAfter = $Extract(##class(OcuRush.Store.CallLog).Stamp(), 1, 19) _ "Z"
    Set tReading = ..Reading(tRun, 1)
    If '$$$AssertTrue($IsObject(tReading), "day 1 has a reading") Return
    Do $$$AssertEquals(tReading.mode _ "|" _ tReading.source, "live|" _ tUrl, "the reading is live, from the stub's address")
    Do $$$AssertTrue((tReading.fetchedAt '] tAfter) && (tBefore '] tReading.fetchedAt), "its fetch time is between the stamps before and after the advance: " _ tBefore _ " <= " _ tReading.fetchedAt _ " <= " _ tAfter)
    Do $$$AssertEquals(tReading.peakHumidity _ "|" _ tReading.peakAt, "82|2026-12-09T03:00:00Z", "its peak is the served forecast's, not day 1's recorded one")
    Set tPayload = tReading.payload
    Do $$$AssertEquals(..Keys(tPayload), "requested,coordinates,fetchMs,hours", "its payload holds the request, the point, the fetch time and the hours: no sample, no fallback")
    Do $$$AssertEquals(tPayload.requested _ "|" _ tPayload.coordinates, "live|" _ ..#POINT, "it was asked live, for the warehouse's point")
    Do $$$AssertTrue((tPayload.fetchMs >= 0) && (tPayload.fetchMs < 3000), "the fetch took under 3 seconds: " _ tPayload.fetchMs)
    Do $$$AssertEquals(tPayload.hours.%ToJSON(), ..SampleHours("nws-2026-12-08").%ToJSON(), "the hours are the ones the stub served")
    Do $$$AssertEquals(..LogRows("OcuRush.Engine.Weather:Take").%Size(), 0, "nothing was logged")
    Set tSeen = ##class(OcuRush.Test.WeatherStub).Seen()
    Do $$$AssertEquals(tSeen.path _ "|" _ tSeen.userAgent _ "|" _ tSeen.accept, "/forecast/hourly|OcuRush|application/geo+json", "the one request asked for the stored address, as OcuRush, for geo+json")
    Do ..ChooseDay(tState, 0)
}

/// The asserts of a reading that fell back to the day-1 sample after a live attempt that ended with <var>code</var>: it is recorded, with the sample's source,
/// fetch time and hours, its payload names the request, the sample, the fallback, and the time the fetch took when a fetch was made
/// (<var>fetched</var> 1; the code <b>no-url</b> makes none), and the engine log holds one <b>weather-fallback</b> failure whose subject is the reading's uid.
Method AssertFallback(run As %Integer, code As %String, Output fetchMs As %Integer, fetched As %Boolean = 1)
{
    Set tReading = ..Reading(run, 1)
    If '$$$AssertTrue($IsObject(tReading), code _ ": day 1 has a reading") Return
    Do $$$AssertEquals(tReading.mode _ "|" _ tReading.source _ "|" _ tReading.fetchedAt, "recorded|" _ ..#SOURCE _ "|2026-12-06T10:57:29Z", code _ ": the reading is the sample's, with its source and fetch time")
    Do $$$AssertEquals(tReading.peakHumidity _ "|" _ tReading.peakAt, "93|2026-12-07T05:00:00Z", code _ ": its peak is the sample's")
    Set tPayload = tReading.payload
    Do $$$AssertEquals(..Keys(tPayload), "requested,coordinates,sample,fallback," _ $Select(fetched: "fetchMs,", 1: "") _ "hours", code _ ": its payload holds the request, the point, the sample, the fallback, the fetch time when there was a fetch, and the hours")
    Do $$$AssertEquals(tPayload.requested _ "|" _ tPayload.sample _ "|" _ tPayload.fallback, "live|nws-2026-12-07|" _ code, code _ ": it was asked live, used the sample, and says why")
    Do $$$AssertEquals(tPayload.hours.%ToJSON(), ..SampleHours("nws-2026-12-07").%ToJSON(), code _ ": the hours are the sample's")
    Set fetchMs = tPayload.%Get("fetchMs")
    Set tRows = ..LogRows("OcuRush.Engine.Weather:Take", "weather-fallback")
    Do $$$AssertEquals(tRows.%Size(), 1, code _ ": one weather-fallback row: " _ ..RowCodes(tRows))
    If tRows.%Size() = 1 Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).run _ "|" _ tRows.%Get(0).day _ "|" _ tRows.%Get(0).subject, "failure|" _ run _ "|1|" _ tReading.uid, code _ ": it is a failure of the day, whose subject is the reading's uid")
    Do ..AssertLogHoldsNoPassword()
}

/// AC 2: a live attempt that fails gives the day's sample, with the reason in the payload and in the engine log, and the day goes on: a stub that answers 503
/// (<b>http-503</b>, at once), no stored address (<b>no-url</b>, no fetch), a stub whose answer is not a forecast (<b>bad-answer</b>) and an address on this machine
/// that nothing listens at (<b>not-reached</b>, at once), each in its own game.
Method TestAFailedLiveFetchFallsBackToTheSample()
{
    Set tCases = $ListBuild("http-503", "no-url", "bad-answer", "not-reached")
    For i = 1:1:$ListLength(tCases) {
        Set tCode = $List(tCases, i), tRun = ##class(OcuRush.Engine.Reset).Run(), tUrl = ""
        Do ..MarkEngineLog()
        If tCode = "http-503" {
            If '$$$AssertStatusOK(##class(OcuRush.Test.WeatherStub).Start("fail", 503, .tUrl), tCode _ ": the stub is started") Return
        } ElseIf tCode = "bad-answer" {
            If '$$$AssertStatusOK(##class(OcuRush.Test.WeatherStub).Start("ok", ##class(OcuRush.Test.WeatherStub).Body("{}"), .tUrl), tCode _ ": the stub is started") Return
        } ElseIf tCode = "not-reached" {
            Set tUrl = ##class(OcuRush.Test.PlayThroughRun).#CLOSED
        }
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", tUrl, ..#POINT), tCode _ ": the weather mode is live, with " _ $Select(tUrl = "": "no address", tCode = "not-reached": "an address nothing listens at", 1: "the stub's address"))
        If '..Play(.tState, .tReply) Return
        Do ..AssertFallback(tRun, tCode, .tMs, tCode '= "no-url")
        If tCode '= "no-url" Do $$$AssertTrue((tMs >= 0) && (tMs < 3000), tCode _ ": the attempt ended at once: " _ tMs)
        If '..ChooseDay(tState, 0) Return
        Do ##class(OcuRush.Test.SupplierOnTimeGame).Settle()
        If i < $ListLength(tCases) Do $$$AssertEquals(..Post("/game", .tNew), 200, tCode _ ": a new game is answered 200")
    }
}

/// AC 2: a stub that waits 10 seconds gives the day's sample after 3 seconds, not 10: the fallback is <b>timeout</b>, the fetch took from 2900 to 3500 milliseconds,
/// and the advance is answered 200.
Method TestASlowLiveFetchFallsBackWithinThreeSeconds()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    If '$$$AssertStatusOK(##class(OcuRush.Test.WeatherStub).Start("slow", 10, .tUrl), "the stub is started") Return
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", tUrl, ..#POINT), "the weather mode is live, with the stub's address")
    If '..Play(.tState, .tReply) Return
    Do ..AssertFallback(tRun, "timeout", .tMs)
    Do $$$AssertTrue((tMs >= 2900) && (tMs <= 3500), "the fetch gave up after 3 seconds, within 2900 to 3500 milliseconds: " _ tMs)
    Do ..ChooseDay(tState, 0)
}

/// AC 3: a call of run - 1 that the item takes is refused: its outcome is <b>refused</b> within 6 seconds, the product holds no reading of that run (404), and
/// the engine log holds one <b>stale-run</b> refusal from <b>OcuRush.Engine.Weather:Take</b>. The call row is deleted after. A request of the current run that
/// <b>Take</b> gets while a reset is in progress is refused the same way: the outcome is <b>refused</b>, no reading is written (404) and the log holds one
/// <b>resetting</b> refusal; the game row is put back after.
Method TestAStaleRequestWritesNoReading()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tOld = tRun - 1
    Set tId = ##class(OcuRush.Store.WeatherCall).Arm(tOld, 1, "2026-12-14", "recorded", "nws-2026-12-07")
    Set tOutcome = ""
    For i = 1:1:300 {
        Set tOutcome = ##class(OcuRush.Store.WeatherCall).OutcomeOf(tId)
        If tOutcome '= "" Quit
        Hang 0.02
    }
    Do $$$AssertEquals(tOutcome, "refused", "the item refuses the call of the earlier run")
    Set tSC = ##class(OcuRush.Product.Dataset).GetRecord(..#READINGS, "OCR-" _ tOld _ "-D1-humidity-1", .tRecord, , .tHttp)
    Do $$$AssertEquals(tHttp, 404, "the product holds no reading of the earlier run")
    Set tRows = ..LogRows("OcuRush.Engine.Weather:Take")
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one row of the item: " _ ..RowCodes(tRows))
    If tRows.%Size() = 1 Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).code _ "|" _ tRows.%Get(0).run _ "|" _ tRows.%Get(0).day, "refusal|stale-run|" _ tOld _ "|1", "it is a stale-run refusal of the earlier run's day 1")
    Set tDelete = ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.WeatherCall WHERE ID = ?", tId)
    Do $$$AssertEquals(tDelete.%SQLCODE, 0, "the call row is deleted")
    Do ..MarkEngineLog()
    Set tUid = "OCR-" _ tRun _ "-D1-humidity-1"
    Set tMark = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    Do $$$AssertEquals(tMark.%ROWCOUNT, 1, "the game is marked resetting")
    Set tSC = ##class(OcuRush.Engine.Weather).Take(tRun, 1, "2026-12-14", "recorded", "nws-2026-12-07", .tOutcome)
    Do $$$AssertEquals(tSC _ "|" _ tOutcome, "1|refused", "Take refuses a request of the current run during a reset")
    Set tSC = ##class(OcuRush.Product.Dataset).GetRecord(..#READINGS, tUid, .tRecord, , .tHttp)
    Do $$$AssertEquals(tHttp _ "|" _ ..Readings(tRun), "404|0", "the product holds no reading of the run")
    Set tRows = ..LogRows("OcuRush.Engine.Weather:Take")
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one row of Take: " _ ..RowCodes(tRows))
    If tRows.%Size() = 1 Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).code _ "|" _ tRows.%Get(0).run _ "|" _ tRows.%Get(0).day _ "|" _ tRows.%Get(0).subject, "refusal|resetting|" _ tRun _ "|1|" _ tUid, "it is a resetting refusal of day 1 of the current run")
    Set tBack = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'ready'")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 0, "the game is ready again")
}

/// AC 3 (DW-3): day 1, advanced in this process through a double of the advance whose weather step records what it finds, calls the weather before phase 1 and outside the
/// world lock: this process holds no world lock, the game is not <b>raising</b>, the day has no scene row yet, and the summary's weather is the day's reading.
Method TestTheCallComesBeforePhaseOneOutsideTheLock()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ##class(OcuRush.Test.WeatherProbeDouble).Clear()
    Set tSC = ##class(OcuRush.Test.AdvanceWeatherDouble).Advance(.tSummary)
    Do $$$AssertStatusOK(tSC, "the day is advanced")
    Do ##class(OcuRush.Engine.Reset).SyncCubes()
    Set tProbe = ##class(OcuRush.Test.WeatherProbeDouble).Probe()
    Do $$$AssertEquals(tProbe.calls _ "|" _ tProbe.day, "1|1", "the weather was called once, for day 1")
    Do $$$AssertEquals(tProbe.held, 0, "this process held no world lock when it was called")
    Do $$$AssertEquals(tProbe.status, "ready", "the game was not raising: phase 1 had not begun")
    Do $$$AssertEquals(tProbe.scenes, 0, "the day had no scene row yet")
    Do $$$AssertEquals(tSummary.day _ "|" _ tSummary.weather.uid, "1|OCR-" _ tRun _ "-D1-humidity-1", "the summary holds the day's reading")
    Do $$$AssertEquals(tSummary.weather.peakHumidity, 93, "the summary holds the wet day's peak")
}

/// The counts of the rows a day of run <var>run</var> would leave, as <b>events/scenes/readings</b>: the event rows of the product, the store's scenes and the
/// run's readings.
Method DayRows(run As %Integer) As %String
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("rushevents", .tEvents), "the event rows are read")
    Return tEvents.%Size() _ "/" _ ..Count("SELECT COUNT(*) FROM OcuRush_Store.Scene") _ "/" _ ..Readings(run)
}

/// Matrix "No answer" (AC 3): when the item does not answer within the 6 seconds (the probe double's <b>Quiet</b> mark keeps the polling job from claiming the call), the
/// advance returns an error before phase 1, with no refusal and no day in its summary; it writes no event, scene or reading, and the game stays on day 0. The call is armed and
/// unsent. A retried advance, after the call was lost as if claimed, arms it again, the item answers, and the day is played: the one call row is written and the reading is read.
Method TestAnUnansweredCallStopsTheAdvanceBeforePhaseOne()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tUid = "OCR-" _ tRun _ "-D1-humidity-1"
    Do ##class(OcuRush.Test.WeatherProbeDouble).Clear()
    Do ##class(OcuRush.Test.WeatherProbeDouble).Quiet(1)
    Set tSC = ##class(OcuRush.Test.AdvanceWeatherDouble).Advance(.tSummary)
    Do ##class(OcuRush.Test.WeatherProbeDouble).Quiet(0)
    Do $$$AssertStatusNotOK(tSC, "the advance returns an error")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "no answer within 6 seconds", "the error says the call had no answer within 6 seconds")
    Do $$$AssertEquals(tSummary.refusal _ "|" _ tSummary.day _ "|" _ tSummary.weather, "||", "the summary has no refusal, no day and no reading")
    Do $$$AssertEquals(##class(OcuRush.Test.WeatherProbeDouble).Probe().calls, 1, "the weather was called once")
    Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Day, 0, "the game stays on day 0")
    Do $$$AssertEquals(..DayRows(tRun), "0/0/0", "no event, scene or reading was written")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.WeatherCall WHERE Run = ? AND Day = 1 AND Sent = 0 AND (Outcome IS NULL OR Outcome = '')", tRun), 1, "the one call is armed, unsent and has no outcome")
    Do ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.WeatherCall SET Sent = 1 WHERE Run = ? AND Day = 1", tRun)
    Set tBack = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'ready'")
    Do $$$AssertEquals(tBack.%ROWCOUNT, 1, "the game row is put back")
    Set tSC = ##class(OcuRush.Engine.Advance).Advance(.tRetry)
    Do $$$AssertStatusOK(tSC, "the retried advance plays the day")
    Do ##class(OcuRush.Engine.Reset).SyncCubes()
    Do $$$AssertEquals(tRetry.day _ "|" _ tRetry.weather.uid, "1|" _ tUid, "the day is 1 and its reading is the day's")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.WeatherCall WHERE Run = ? AND Outcome = 'written'", tRun) _ "/" _ ..Count("SELECT COUNT(*) FROM OcuRush_Store.WeatherCall WHERE Run = ?", tRun), "1/1", "the day's one call row is written")
    Do $$$AssertEquals(..Readings(tRun), 1, "the day has its one reading")
}

/// Matrix "No samples" (AC 3): a season whose design names no weather (the active season's copy without <b>design.weather</b>, kept for this test only) makes no weather call: the
/// double's weather step is not reached, no <b>WeatherCall</b> row and no reading is written, and the summary's weather is "". The day is played.
Method TestASeasonWithNoWeatherMakesNoCall()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the accepted copy is read")
    Do $$$AssertStatusOK(tSeason.%JSONExportToString(.tJSON), "the season is exported")
    Set tObject = {}.%FromJSON(tJSON)
    Do tObject.design.%Remove("weather")
    Set ^OcuRush.Season("season") = tObject.%ToJSON()
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).SampleFor(tSeason, "2026-12-14"), "nws-2026-12-07", "the season as it was named a sample for day 1")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tNone), "the season without weather is read")
    Do $$$AssertEquals(tNone.design.weather.Count(), 0, "it names no weather")
    Do ##class(OcuRush.Test.WeatherProbeDouble).Clear()
    Set tSC = ##class(OcuRush.Test.AdvanceWeatherDouble).Advance(.tSummary)
    Do ##class(OcuRush.Engine.Reset).SyncCubes()
    Do $$$AssertStatusOK(tSC, "the day is advanced")
    Do $$$AssertEquals(tSummary.day _ "|" _ tSummary.weather, "1|", "the day is 1 and the summary holds no weather")
    Do $$$AssertEquals(##class(OcuRush.Test.WeatherProbeDouble).Probe().calls, 0, "the weather step made no call")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.WeatherCall"), 0, "no weather call row was written")
    Do $$$AssertEquals(..Readings(tRun), 0, "no reading was written")
}

/// DW-129: <b>Take</b> of a day whose reading the product already holds (an earlier request wrote it, and this one's insert fails on the uid) is not a failure: the
/// outcome is <b>written</b>, the status is OK, the day still has its one reading and the engine log holds no <b>weather-error</b> row. A day whose insert fails and whose
/// reading the product does not hold (a game date that is not a date) is a failure: the outcome is <b>failed</b>, the status is an error, no reading is written and the log holds one
/// <b>weather-error</b> row of the reading's uid.
Method TestATakeOfADayWhoseReadingIsAlreadyHeldIsWritten()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tUid = "OCR-" _ tRun _ "-D1-humidity-1"
    Set tSC = ##class(OcuRush.Engine.Weather).Take(tRun, 1, "2026-12-14", "recorded", "nws-2026-12-07", .tOutcome)
    Do $$$AssertEquals(tSC _ "|" _ tOutcome _ "|" _ ..Readings(tRun), "1|written|1", "the first request writes the day's reading")
    Do ..MarkEngineLog()
    Set tSC = ##class(OcuRush.Engine.Weather).Take(tRun, 1, "2026-12-14", "recorded", "nws-2026-12-07", .tOutcome)
    Do $$$AssertEquals(tSC _ "|" _ tOutcome _ "|" _ ..Readings(tRun), "1|written|1", "a second request for the held reading is written, and adds no row")
    Do $$$AssertEquals(..LogRows("OcuRush.Engine.Weather:Take", "weather-error").%Size(), 0, "the engine log holds no weather-error row")
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "the world lock is released")
    Set tSC = ##class(OcuRush.Engine.Weather).Take(tRun, 2, "not-a-date", "recorded", "nws-2026-12-08", .tOutcome)
    Do $$$AssertStatusNotOK(tSC, "a failed insert of a reading the product does not hold is an error")
    Do $$$AssertEquals(tOutcome _ "|" _ ..Readings(tRun), "failed|1", "its outcome is failed and no reading is written")
    Set tRows = ..LogRows("OcuRush.Engine.Weather:Take", "weather-error")
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one weather-error row: " _ ..RowCodes(tRows))
    If tRows.%Size() = 1 Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).run _ "|" _ tRows.%Get(0).day _ "|" _ tRows.%Get(0).subject, "failure|" _ tRun _ "|2|OCR-" _ tRun _ "-D2-humidity-1", "it is a failure of day 2's reading")
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "the world lock is released")
}

}
