/// Pins the rules of the weather reading that need no instance (AD-14): the hours of a forecast text
/// (<method>OcuRush.Engine.Weather.Hours</method> and <method>OcuRush.Engine.Weather.Series</method>), the peak of the hours (<method>OcuRush.Engine.Weather.Peak</method>), the
/// sample of a date (<method>OcuRush.Engine.Weather.SampleFor</method>), the rounded point (<method>OcuRush.Engine.Weather.Point</method>), the hours of a day in a kept
/// forecast (<method>OcuRush.Engine.Weather.Covers</method>, <method>OcuRush.Engine.Weather.Slice</method>), the choice of the forecast that gives a day's reading
/// (<method>OcuRush.Engine.Weather.Choose</method>) and the need for a refresh (<method>OcuRush.Engine.Weather.Needs</method>). It reads only the texts and rows it builds, makes no request and reads no clock.
Class OcuRush.Test.WeatherRule Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The JSON text of a forecast of <var>count</var> hourly periods that start at 2026-12-07T00:00:00-05:00, one hour apart, each with the
/// humidity <var>value</var> (a number, or the text of a JSON value when <var>raw</var> is 1).
ClassMethod Forecast(count As %Integer, value As %String = 80, raw As %Boolean = 0) As %String
{
    Set tText = ""
    For i = 0:1:count - 1 {
        Set tDate = $Select(i < 24: "2026-12-07", 1: "2026-12-08"), tHour = i # 24
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ "{""number"": " _ (i + 1) _ ", ""startTime"": """ _ tDate _ "T" _ $Extract(100 + tHour, 2, 3) _ ":00:00-05:00"", ""relativeHumidity"": {""unitCode"": ""wmoUnit:percent"", ""value"": " _ $Select(raw: value, 1: +value) _ "}}"
    }
    Return "{""properties"": {""periods"": [" _ tText _ "]}}"
}

/// The first 24 periods of a forecast of 26, at -05:00, are the 24 hours, in order, each at its start time in UTC (the first at
/// 05:00:00Z), each with its humidity; the last two periods are left out. The hours a reading takes are the fewest periods the loader lets a
/// sample hold, so a sample the loader accepts is never too short for a reading.
Method TestTheHoursAreTheFirstTwentyFourInUtc()
{
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).#HOURS, ##class(OcuRush.Content.Loader).#SAMPLEHOURS, "a reading takes as many hours as the loader asks of a sample")
    Set tAnswer = {}.%FromJSON(##class(OcuRush.Engine.Weather).Hours(..Forecast(26, 77)))
    Do $$$AssertEquals(tAnswer.%Get("error"), "", "a forecast of 26 periods has hours")
    Set tHours = tAnswer.hours
    Do $$$AssertEquals(tHours.%Size(), 24, "the hours are 24")
    Do $$$AssertEquals(tHours.%Get(0).at _ "|" _ tHours.%Get(0).humidity, "2026-12-07T05:00:00Z|77", "the first hour is its start time in UTC, with its humidity")
    Do $$$AssertEquals(tHours.%Get(19).at, "2026-12-08T00:00:00Z", "the hours step an hour at a time (period 19 starts at 19:00 -05:00, midnight UTC)")
    Do $$$AssertEquals(tHours.%Get(23).at, "2026-12-08T04:00:00Z", "and the last of the 24 is the 24th period, past midnight UTC")
}

/// A text that is not a forecast with 24 periods of whole humidities from 0 to 100 is <b>bad-answer</b>, and never an error of the parser: an empty
/// object, 23 periods, a period with no humidity, a null, text, fractional, NaN, infinite or too large value, 101, a start time that has no UTC
/// time, and text that is not JSON.
Method TestABadAnswerIsRefused()
{
    Set tNoValue = ##class(OcuRush.Test.WeatherRule).Forecast(24)
    Set tNoValue = $Replace(tNoValue, """relativeHumidity"": {""unitCode"": ""wmoUnit:percent"", ""value"": 80}", """relativeHumidity"": {""unitCode"": ""wmoUnit:percent""}")
    Set tCases = [
        {"name": "an empty object", "text": "{}"},
        {"name": "23 periods", "text": (..Forecast(23))},
        {"name": "no humidity value", "text": (tNoValue)},
        {"name": "a null value", "text": (..Forecast(24, "null", 1))},
        {"name": "a value of 101", "text": (..Forecast(24, 101))},
        {"name": "a text value", "text": (..Forecast(24, """80""", 1))},
        {"name": "a fraction", "text": (..Forecast(24, "80.5", 1))},
        {"name": "a value of NaN", "text": (..Forecast(24, "NaN", 1))},
        {"name": "a value of Infinity", "text": (..Forecast(24, "Infinity", 1))},
        {"name": "a value of 1e999", "text": (..Forecast(24, "1e999", 1))},
        {"name": "a start time that overflows in UTC", "text": ($Replace(..Forecast(24), "2026-12-07T00:00:00-05:00", "9999-12-31T23:00:00-05:00"))},
        {"name": "text that is not JSON", "text": "not json at all"}
    ]
    Set tIter = tCases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tAnswer = {}.%FromJSON(##class(OcuRush.Engine.Weather).Hours(tCase.text))
        Do $$$AssertEquals(tAnswer.%Get("error"), "bad-answer", tCase.name _ " is a bad answer")
        Do $$$AssertTrue(tAnswer.%Get("detail") '= "", tCase.name _ " says what is wrong")
        Do $$$AssertEquals(tAnswer.%IsDefined("hours"), 0, tCase.name _ " has no hours")
    }
    Set tAnswer = {}.%FromJSON(##class(OcuRush.Engine.Weather).Hours(..Forecast(24, 0)))
    Do $$$AssertEquals(tAnswer.%Get("error") _ "|" _ tAnswer.hours.%Size(), "|24", "a humidity of 0 is a good answer")
    Set tAnswer = {}.%FromJSON(##class(OcuRush.Engine.Weather).Hours(..Forecast(24, 100)))
    Do $$$AssertEquals(tAnswer.%Get("error") _ "|" _ tAnswer.hours.%Size(), "|24", "a humidity of 100 is a good answer")
}

/// The peak is the highest humidity, and with ties the earliest hour that has it.
Method TestThePeakIsTheFirstHighestHour()
{
    Set tHours = [{"at": "2026-12-07T05:00:00Z", "humidity": 70}, {"at": "2026-12-07T06:00:00Z", "humidity": 91}, {"at": "2026-12-07T07:00:00Z", "humidity": 88}, {"at": "2026-12-07T08:00:00Z", "humidity": 91}]
    Set tPeak = ##class(OcuRush.Engine.Weather).Peak(tHours, .tAt)
    Do $$$AssertEquals(tPeak _ "|" _ tAt, "91|2026-12-07T06:00:00Z", "the first hour of the highest humidity wins a tie")
    Set tPeak = ##class(OcuRush.Engine.Weather).Peak([], .tAt)
    Do $$$AssertEquals(tPeak _ "|" _ tAt, "|", "no hours have no peak")
}

/// The sample of a date is the name <b>design.weather</b> gives that date; a date it does not list, and a design with an empty list, give "".
Method TestASampleIsFoundByItsDate()
{
    Set tSeason = ##class(OcuRush.Content.Season).%New()
    Set tSeason.design = ##class(OcuRush.Content.Design).%New()
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).SampleFor(tSeason, "2026-12-14"), "", "an empty list gives no sample")
    For tPair = $ListBuild("2026-12-14", "nws-one"), $ListBuild("2026-12-15", "nws-two") {
        Set tDay = ##class(OcuRush.Content.WeatherDay).%New()
        Set tDay.date = $List(tPair, 1), tDay.sample = $List(tPair, 2)
        Do tSeason.design.weather.Insert(tDay)
    }
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).SampleFor(tSeason, "2026-12-14"), "nws-one", "the first listed date has its sample")
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).SampleFor(tSeason, "2026-12-15"), "nws-two", "the second listed date has its sample")
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).SampleFor(tSeason, "2026-12-16"), "", "a date that is not listed gives no sample")
}

/// The warehouse's point is each number rounded to 4 places, in the canonical form, joined by a comma; text that is not two numbers is "".
Method TestTheWarehousePointIsRoundedToFourPlaces()
{
    Set tClass = "OcuRush.Engine.Weather"
    Do $$$AssertEquals($ClassMethod(tClass, "Point", "40.264070, -76.795410"), "40.2641,-76.7954", "the kit's coordinates are rounded to 4 places")
    Do $$$AssertEquals($ClassMethod(tClass, "Point", "40.26,-76.7"), "40.26,-76.7", "a short number keeps its digits")
    Do $$$AssertEquals($ClassMethod(tClass, "Point", "x"), "", "text that is not a point has none")
    Do $$$AssertEquals($ClassMethod(tClass, "Point", "40.2,x"), "", "a second part that is not a number has none")
    Do $$$AssertEquals($ClassMethod(tClass, "Point", ""), "", "no text has none")
}

/// The hours of a forecast of <var>count</var> hours as a dynamic array of <b>{at, humidity}</b>, the humidity of hour <i>n</i> being <var>base</var> + <i>n</i>.
ClassMethod Hours(count As %Integer, base As %Integer = 0) As %DynamicArray
{
    Set tHours = []
    For i = 0:1:count - 1 {
        Do tHours.%Push({"at": ("h" _ (base + i)), "humidity": (base + i)})
    }
    Return tHours
}

/// A forecast row as <method>OcuRush.Store.WeatherCall.Forecasts</method> gives it: a <b>kept</b> row with <var>count</var> hours (humidity <var>base</var> + <i>n</i>) and the
/// source <var>source</var>, kept on game day <var>day</var>, when <var>outcome</var> is <b>kept</b>; a <b>failed</b> row with the error code <var>source</var>; <b>pending</b> is a row with no outcome; any other outcome has no series. <var>armedAt</var> is the time the row was armed ("" for none).
ClassMethod Row(day As %Integer, outcome As %String, source As %String = "", count As %Integer = 0, base As %Integer = 0, armedAt As %String = "") As %DynamicObject
{
    Set tSeries = ""
    If outcome = "kept" Set tSeries = {"source": (source), "fetchedAt": "2026-12-14T10:00:00Z", "fetchMs": 120, "coordinates": "40.2641,-76.7954", "hours": (..Hours(count, base))}
    If outcome = "failed" Set tSeries = {"error": (source), "fetchMs": 15}
    Return {"id": (day + 1), "day": (day), "outcome": ($Select(outcome = "pending": "", 1: outcome)), "series": (tSeries), "armedAt": (armedAt)}
}

/// A forecast of 48 periods gives 48 hours, one of 200 gives <parameter>OcuRush.Engine.Weather.SERIESHOURS</parameter>, one of 23 is <b>bad-answer</b> (a series holds at least a day), and <b>Hours</b>
/// of the same 48 periods still gives the first 24: the series is the same parse with a cap, and its first 24 hours are the day's hours.
Method TestTheSeriesKeepsEveryHourUpToItsCap()
{
    Set tClass = "OcuRush.Engine.Weather"
    Set tAnswer = {}.%FromJSON($ClassMethod(tClass, "Series", ..Forecast(48, 71)))
    Do $$$AssertEquals(tAnswer.%Get("error") _ "|" _ tAnswer.hours.%Size(), "|48", "48 periods give 48 hours")
    Do $$$AssertEquals(tAnswer.hours.%Get(47).at, "2026-12-09T04:00:00Z", "the last hour is the 48th period, in UTC")
    Set tAnswer = {}.%FromJSON($ClassMethod(tClass, "Series", ..Forecast(200)))
    Do $$$AssertEquals(tAnswer.%Get("error") _ "|" _ tAnswer.hours.%Size(), "|" _ $Parameter(tClass, "SERIESHOURS"), "200 periods give the cap")
    Do $$$AssertEquals($Parameter(tClass, "SERIESHOURS"), 168, "the cap is 168 hours, a week")
    Set tAnswer = {}.%FromJSON($ClassMethod(tClass, "Series", ..Forecast(23)))
    Do $$$AssertEquals(tAnswer.%Get("error"), "bad-answer", "23 periods are a bad answer")
    Set tDay = {}.%FromJSON($ClassMethod(tClass, "Hours", ..Forecast(48, 71)))
    Set tSeries = {}.%FromJSON($ClassMethod(tClass, "Series", ..Forecast(48, 71)))
    Do $$$AssertEquals(tDay.hours.%Size(), 24, "Hours still gives the first 24 hours")
    Do $$$AssertEquals(tDay.hours.%ToJSON(), ..FirstOf(tSeries.hours, 24).%ToJSON(), "and they are the series' first 24")
}

/// The first <var>count</var> elements of <var>array</var>.
ClassMethod FirstOf(array As %DynamicArray, count As %Integer) As %DynamicArray
{
    Set tFirst = []
    For i = 0:1:count - 1 {
        Do tFirst.%Push(array.%Get(i))
    }
    Return tFirst
}

/// A series kept on game day 0 covers days 1 and 2 with 48 hours and not day 3: day 1 reads hours 0 to 23 and day 2 hours 24 to 47. A series kept on game day 1 does not cover day 1 (a
/// forecast is for the days after it) and covers day 2 from its first hour; one with fewer than 24 hours covers nothing.
Method TestADayReadsItsOwnHoursOfASeries()
{
    Set tClass = "OcuRush.Engine.Weather"
    Set tHours = ..Hours(48)
    Do $$$AssertEquals($ClassMethod(tClass, "Covers", 48, 0, 1) _ $ClassMethod(tClass, "Covers", 48, 0, 2) _ $ClassMethod(tClass, "Covers", 48, 0, 3), "110", "48 hours kept on day 0 cover days 1 and 2, not day 3")
    Do $$$AssertEquals($ClassMethod(tClass, "Covers", 48, 1, 1) _ $ClassMethod(tClass, "Covers", 48, 1, 2) _ $ClassMethod(tClass, "Covers", 48, 1, 3), "011", "48 hours kept on day 1 do not cover day 1 and cover days 2 and 3")
    Do $$$AssertEquals($ClassMethod(tClass, "Covers", 23, 0, 1), 0, "23 hours cover no day")
    Do $$$AssertEquals($ClassMethod(tClass, "Covers", 48, 0, 0), 0, "a series covers no day up to its own")
    Do $$$AssertEquals($ClassMethod(tClass, "Slice", tHours, 0, 1).%ToJSON(), ..Hours(24).%ToJSON(), "day 1 reads hours 0 to 23 of a series kept on day 0")
    Do $$$AssertEquals($ClassMethod(tClass, "Slice", tHours, 0, 2).%ToJSON(), ..Hours(24, 24).%ToJSON(), "day 2 reads hours 24 to 47 of it")
    Do $$$AssertEquals($ClassMethod(tClass, "Slice", tHours, 0, 3), "", "day 3 is not covered by 48 hours")
    Do $$$AssertEquals($ClassMethod(tClass, "Slice", tHours, 1, 1), "", "a series kept on day 1 does not cover day 1")
    Do $$$AssertEquals($ClassMethod(tClass, "Slice", tHours, 1, 2).%ToJSON(), ..Hours(24).%ToJSON(), "and day 2 reads its hours 0 to 23")
}

/// <b>Choose</b> takes the newest kept series that covers the day and otherwise an older one that does; its hours are the day's. With none: the error code of the newest finished row when
/// it <b>failed</b>, <b>no-series</b> when it was <b>kept</b> or <b>refused</b> (and covers nothing) and when there is no row or every row is pending.
Method TestTheNewestCoveringSeriesIsChosen()
{
    Set tClass = "OcuRush.Engine.Weather"
    Set tNewer = ..Row(2, "kept", "newer", 48, 100), tOlder = ..Row(0, "kept", "older", 48, 0)
    Set tPick = $ClassMethod(tClass, "Choose", [(tNewer), (tOlder)], 3, .tCode)
    Do $$$AssertEquals(tCode _ "|" _ tPick.source _ "|" _ tPick.hours.%ToJSON(), "|newer|" _ ..Hours(24, 100).%ToJSON(), "day 3 reads the newer series' first day")
    Set tPick = $ClassMethod(tClass, "Choose", [(tNewer), (tOlder)], 2, .tCode)
    Do $$$AssertEquals(tCode _ "|" _ tPick.source _ "|" _ tPick.hours.%ToJSON(), "|older|" _ ..Hours(24, 24).%ToJSON(), "day 2 is not covered by the newer series and is read from the older")
    Set tPick = $ClassMethod(tClass, "Choose", [(tNewer), (tOlder)], 1, .tCode)
    Do $$$AssertEquals(tPick.source _ "|" _ tPick.fetchedAt _ "|" _ tPick.fetchMs _ "|" _ tPick.coordinates, "older|2026-12-14T10:00:00Z|120|40.2641,-76.7954", "a pick carries the series' source, fetch time, fetch duration and point")
    Set tPick = $ClassMethod(tClass, "Choose", [(..Row(2, "failed", "http-503")), (tOlder)], 2, .tCode)
    Do $$$AssertEquals(tCode _ "|" _ tPick.source, "|older", "a newer failed row does not hide an older series that covers the day")
    Set tPick = $ClassMethod(tClass, "Choose", [(..Row(2, "failed", "http-503")), (tOlder)], 3, .tCode)
    Do $$$AssertEquals(tPick _ "|" _ tCode, "|http-503", "with none covering, the newest finished row failed: its error code")
    Set tPick = $ClassMethod(tClass, "Choose", [(..Row(3, "pending")), (..Row(2, "failed", "timeout")), (tOlder)], 4, .tCode)
    Do $$$AssertEquals(tPick _ "|" _ tCode, "|timeout", "a pending row is skipped: the newest finished row decides")
    Set tPick = $ClassMethod(tClass, "Choose", [(..Row(2, "kept", "short", 23, 0)), (tOlder)], 3, .tCode)
    Do $$$AssertEquals(tPick _ "|" _ tCode, "|no-series", "the newest finished row was kept and covers nothing: no-series")
    Set tPick = $ClassMethod(tClass, "Choose", [(..Row(2, "refused"))], 3, .tCode)
    Do $$$AssertEquals(tPick _ "|" _ tCode, "|no-series", "a refused row is no-series")
    Set tPick = $ClassMethod(tClass, "Choose", [], 1, .tCode)
    Do $$$AssertEquals(tPick _ "|" _ tCode, "|no-series", "no row is no-series")
    Set tPick = $ClassMethod(tClass, "Choose", [(..Row(0, "pending"))], 1, .tCode)
    Do $$$AssertEquals(tPick _ "|" _ tCode, "|no-series", "only a pending row is no-series")
}

/// <b>Needs</b> (a refresh for the next day) is 1 with no row, 0 while a row is pending, 0 when a kept series covers the day, 1 for a kept series that does not cover it, 1 for a failed row and for a
/// refused one, and 0 when there is no next day.
Method TestARefreshIsAskedOnlyWhenNothingCoversTheNextDay()
{
    Set tClass = "OcuRush.Engine.Weather"
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [], 1), 1, "no row asks for a forecast")
    Set tArmed = "2026-12-14T10:00:30.000Z", tNow = "2026-12-14T10:01:00.000Z"
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [(..Row(0, "pending", , , , tArmed))], 1, tNow), 0, "a pending row armed 30 seconds ago asks for none")
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [(..Row(0, "pending"))], 1), 0, "a pending row with no time asks for none")
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [(..Row(0, "kept", "s", 48))], 2), 0, "a kept series that covers the next day asks for none")
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [(..Row(0, "kept", "s", 48))], 3), 1, "a kept series that does not cover it asks for one")
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [(..Row(0, "failed", "timeout"))], 1), 1, "a failed row asks for one")
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [(..Row(0, "refused"))], 1), 1, "a refused row asks for one")
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [(..Row(2, "pending", , , , tArmed)), (..Row(0, "kept", "s", 48))], 3, tNow), 0, "a pending row asks for none, whatever is kept")
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [], ""), 0, "no next day asks for none")
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [(..Row(0, "kept", "s", 48))], ""), 0, "and a kept series with no next day asks for none")
}

/// A forecast call with no outcome that was armed more than 60 seconds ago (<parameter>OcuRush.Engine.Weather.CLAIMSECONDS</parameter>) has expired: <b>Needs</b> asks for a new fetch
/// where a fresh pending row asks for none (at 59 and 60 seconds the row still waits, at 61 it has expired), also with a kept series that does not cover the day behind it, and an expired row
/// does not hide a kept series that covers the next day. A row with no time never expires, and neither does one when no time is given.
Method TestAnExpiredClaimAsksForANewFetch()
{
    Set tClass = "OcuRush.Engine.Weather", tArmed = "2026-12-14T10:00:00.000Z"
    Set tSeconds = $Parameter(tClass, "CLAIMSECONDS")
    Do $$$AssertEquals(tSeconds, 60, "a claim expires after 60 seconds")
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [(..Row(0, "pending", , , , tArmed))], 1, "2026-12-14T10:00:59.000Z"), 0, "at 59 seconds the row still waits")
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [(..Row(0, "pending", , , , tArmed))], 1, "2026-12-14T10:01:00.000Z"), 0, "at 60 seconds it still waits")
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [(..Row(0, "pending", , , , tArmed))], 1, "2026-12-14T10:01:01.000Z"), 1, "at 61 seconds it has expired and a new fetch is asked for")
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [(..Row(1, "pending", , , , tArmed)), (..Row(0, "kept", "s", 48))], 3, "2026-12-14T10:05:00.000Z"), 1, "an expired row with a kept series that does not cover the day asks for a fetch")
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [(..Row(1, "pending", , , , tArmed)), (..Row(0, "kept", "s", 48))], 2, "2026-12-14T10:05:00.000Z"), 0, "and one that covers the day asks for none")
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [(..Row(0, "pending"))], 1, "2026-12-14T10:05:00.000Z"), 0, "a row with no time never expires")
    Do $$$AssertEquals($ClassMethod(tClass, "Needs", [(..Row(0, "pending", , , , tArmed))], 1), 0, "and no row expires when no time is given")
}

/// <b>Choose</b> names an expired claim <b>forecast-expired</b>, where a pending row is <b>no-series</b>: the newest row that has an outcome or has expired decides, a kept series that covers the
/// day is still taken whatever the claim, a failed row keeps its own code, and an expired row newer than a failed one is the one named.
Method TestAnExpiredClaimIsNamedForecastExpired()
{
    Set tClass = "OcuRush.Engine.Weather", tArmed = "2026-12-14T10:00:00.000Z", tLate = "2026-12-14T10:05:00.000Z"
    Set tPick = $ClassMethod(tClass, "Choose", [(..Row(0, "pending", , , , tArmed))], 1, .tCode, tLate)
    Do $$$AssertEquals(tPick _ "|" _ tCode, "|forecast-expired", "an expired claim with no series is forecast-expired")
    Set tPick = $ClassMethod(tClass, "Choose", [(..Row(0, "pending", , , , tArmed))], 1, .tCode, "2026-12-14T10:00:30.000Z")
    Do $$$AssertEquals(tPick _ "|" _ tCode, "|no-series", "a claim of 30 seconds is still no-series")
    Set tPick = $ClassMethod(tClass, "Choose", [(..Row(0, "pending", , , , tArmed))], 1, .tCode)
    Do $$$AssertEquals(tPick _ "|" _ tCode, "|no-series", "with no time given nothing expires")
    Set tPick = $ClassMethod(tClass, "Choose", [(..Row(2, "pending", , , , tArmed)), (..Row(0, "kept", "older", 48, 0))], 1, .tCode, tLate)
    Do $$$AssertEquals(tCode _ "|" _ tPick.source, "|older", "a kept series that covers the day is taken whatever the claim")
    Set tPick = $ClassMethod(tClass, "Choose", [(..Row(2, "pending", , , , tArmed)), (..Row(0, "failed", "timeout"))], 3, .tCode, tLate)
    Do $$$AssertEquals(tPick _ "|" _ tCode, "|forecast-expired", "an expired row newer than a failed one is the one named")
    Set tPick = $ClassMethod(tClass, "Choose", [(..Row(2, "failed", "timeout")), (..Row(0, "pending", , , , tArmed))], 3, .tCode, tLate)
    Do $$$AssertEquals(tPick _ "|" _ tCode, "|timeout", "a failed row newer than an expired one keeps its own code")
}

/// A kept forecast series as the call row keeps it: the address <var>source</var>, the fetch time <var>fetchedAt</var>, the point <var>coordinates</var> and <var>count</var> hours.
ClassMethod Kept(source As %String, fetchedAt As %String, coordinates As %String, count As %Integer) As %DynamicObject
{
    Set tHours = []
    For i = 1:1:count {
        Do tHours.%Push({"at": "2026-12-07T05:00:00Z", "humidity": 80})
    }
    Return {"source": (source), "fetchedAt": (fetchedAt), "fetchMs": 300, "coordinates": (coordinates), "hours": (tHours)}
}

/// A kept forecast is reused by a new game only within the hour (DW-135): <b>Fresh</b> is 1 for a series of 48 hours fetched 3,599 seconds ago and for one fetched just now, and 0 at 3,600 seconds,
/// at -1 second (a fetch time after now), for another address, for another point, for 23 hours and for a series with no hours; 24 hours fit. The age counts whole seconds of the times
/// it is given, and <b>Seconds</b> reads an ISO time with or without a fraction and a Z, and gives "" for text that is no time.
Method TestAKeptForecastIsReusedOnlyWithinTheHour()
{
    Set tClass = "OcuRush.Engine.Weather", tUrl = "http://127.0.0.1:1/forecast/hourly", tPoint = "40.2641,-76.7954"
    Set tThen = "2026-12-06T10:57:29Z"
    Set tBase = $ClassMethod(tClass, "Seconds", tThen)
    Do $$$AssertTrue(tBase > 0, "the fetch time is read as seconds")
    Do $$$AssertEquals($ClassMethod(tClass, "Seconds", "2026-12-06T10:57:30.123Z") - tBase, 1, "a later second is one more, and a fraction is not counted")
    Do $$$AssertEquals($ClassMethod(tClass, "Seconds", "2026-12-07T10:57:29Z") - tBase, 86400, "a day later is 86,400 seconds more")
    Do $$$AssertEquals($ClassMethod(tClass, "Seconds", "soon") _ "|" _ $ClassMethod(tClass, "Seconds", ""), "|", "text that is no time gives no seconds")
    Set tSeries = ..Kept(tUrl, tThen, tPoint, 48)
    Do $$$AssertEquals($ClassMethod(tClass, "Fresh", tSeries, "2026-12-06T10:57:29.500Z", tUrl, tPoint), 1, "a series just fetched is reused")
    Do $$$AssertEquals($ClassMethod(tClass, "Fresh", tSeries, "2026-12-06T11:57:28.900Z", tUrl, tPoint), 1, "one 3,599 seconds old is reused")
    Do $$$AssertEquals($ClassMethod(tClass, "Fresh", tSeries, "2026-12-06T11:57:29.000Z", tUrl, tPoint), 0, "one 3,600 seconds old is not")
    Do $$$AssertEquals($ClassMethod(tClass, "Fresh", tSeries, "2026-12-06T10:57:28.000Z", tUrl, tPoint), 0, "one fetched after now is not")
    Do $$$AssertEquals($ClassMethod(tClass, "Fresh", tSeries, "2026-12-06T11:57:28Z", tUrl _ "x", tPoint), 0, "a series of another address is not")
    Do $$$AssertEquals($ClassMethod(tClass, "Fresh", tSeries, "2026-12-06T11:57:28Z", tUrl, "40.2641,-76.7955"), 0, "a series of another point is not")
    Do $$$AssertEquals($ClassMethod(tClass, "Fresh", ..Kept(tUrl, tThen, tPoint, 23), "2026-12-06T10:58:00Z", tUrl, tPoint), 0, "a series of 23 hours is not")
    Do $$$AssertEquals($ClassMethod(tClass, "Fresh", ..Kept(tUrl, tThen, tPoint, 24), "2026-12-06T10:58:00Z", tUrl, tPoint), 1, "a series of 24 hours is")
    Do $$$AssertEquals($ClassMethod(tClass, "Fresh", {"source": (tUrl), "fetchedAt": (tThen), "coordinates": (tPoint)}, "2026-12-06T10:58:00Z", tUrl, tPoint), 0, "a series with no hours is not")
    Do $$$AssertEquals($ClassMethod(tClass, "Fresh", "", "2026-12-06T10:58:00Z", tUrl, tPoint), 0, "no series is not")
    Do $$$AssertEquals($ClassMethod(tClass, "Fresh", tSeries, "later", tUrl, tPoint), 0, "a now that is no time is not")
    Do $$$AssertEquals($ClassMethod(tClass, "%GetParameter", "REUSESECONDS"), 3600, "the window is one hour")
}

}
