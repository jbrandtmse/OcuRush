/// Pins the rules of the weather reading that need no instance (AD-14): the hours of a forecast text
/// (<method>OcuRush.Engine.Weather.Hours</method>), the peak of the hours (<method>OcuRush.Engine.Weather.Peak</method>), the
/// sample of a date (<method>OcuRush.Engine.Weather.SampleFor</method>) and the rounded point (<method>OcuRush.Engine.Weather.Point</method>). It reads only the texts it builds, makes no request and reads no clock.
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

}
