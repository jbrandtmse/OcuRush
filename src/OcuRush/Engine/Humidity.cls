/// The damp-air reads (AD-2, AD-4, AD-8, AD-14): the detector of the humidity event, the words that say which forecast a reading came from, the
/// figures and the weather block that state it, the condition of the humidity KPI, and the day's plain line. The event is the day's
/// <b>HumidityReading</b> row itself, so the detector proposes only its facts and no event row is written for it (AD-2). Everything here is pure: it reads
/// only the values it is given and no clock.
/// <p>A reading is <b>damp</b> when its peak is at or above the season's line (<class>OcuRush.Content.Humidity</class>, <b>rules.humidity</b>). The
/// lot at stake of a damp day is the good lot (<class>OcuRush.Engine.Lots</class>.<method>Good</method>) of the rule's parts with the most units,
/// then the earliest expiry, then the lowest uid.</p>
Class OcuRush.Engine.Humidity Extends %RegisteredObject
{

/// The words for a reading taken from a kept live forecast.
Parameter LIVETEXT = "the live forecast";

/// The words for a reading taken from the day's recorded sample in recorded mode.
Parameter RECORDEDTEXT = "a recorded forecast";

/// The words for a reading taken from the day's recorded sample because the live forecast was missing or failed.
Parameter STANDINTEXT = "a recorded forecast standing in for the live one";

/// The plain line of a day with no damp air, with the slots <b>{forecast}</b>, <b>{peak}</b> and <b>{threshold}</b>.
Parameter DRYTEXT = "No damp-air issue today: {forecast} peaks at {peak} humidity, under the {threshold} line this season treats as damp.";

/// The most characters of a KPI condition that the product accepts.
Parameter CONDITIONMAX = 512;

/// The highest peak humidity there is, a percent.
Parameter TOP = 100;

/// The facts of the day's humidity event, or "" when the day is not damp. <var>reading</var> is the day's reading as
/// <method>OcuRush.Engine.Weather.Call</method> returns it (with <b>uid</b> and <b>peakHumidity</b>), <var>rule</var> the season's
/// <b>rules.humidity</b> (an <class>OcuRush.Content.Humidity</class>; "" when the season has none), <var>stock</var> the stock as the day's world step
/// leaves it (a dynamic array of lots as the data API lists them) and <var>date</var> the ISO date of the day. With no reading or no rule the day is not damp. A damp day's facts are
/// <b>{reading, peak, threshold, item, lot, location, units, expiresOn}</b>: the lot at stake is the lead of the good lots of the rule's parts, and a day
/// with no good lot of them has the facts <b>{reading, peak, threshold}</b>, with no <b>lot</b>.
ClassMethod Detect(reading, rule, stock As %DynamicArray, date As %String) As %DynamicObject
{
    If '$IsObject(reading) || '$IsObject(rule) Return ""
    If +reading.peakHumidity < rule.threshold Return ""
    Set tFacts = {"reading": (reading.uid)}
    Do tFacts.%Set("peak", +reading.peakHumidity, "number")
    Do tFacts.%Set("threshold", +rule.threshold, "number")
    Kill tOrder
    For i = 1:1:rule.items.Count() {
        Set tIter = ##class(OcuRush.Engine.Lots).Good(stock, rule.items.GetAt(i), date).%GetIterator()
        While tIter.%GetNext(, .tLot) {
            Set tOrder(-tLot.quantity, $Extract(tLot.expirationDate, 1, 10), "u" _ tLot.uid) = tLot
        }
    }
    Set tUnits = $Order(tOrder(""))
    If tUnits = "" Return tFacts
    Set tExpires = $Order(tOrder(tUnits, ""))
    Set tKey = $Order(tOrder(tUnits, tExpires, ""), 1, tLead)
    Set tFacts.item = tLead.productId, tFacts.lot = tLead.uid, tFacts.location = tLead.siteLocationId
    Do tFacts.%Set("units", +tLead.quantity, "number")
    Set tFacts.expiresOn = tExpires
    Return tFacts
}

/// The words for a forecast of the mode <var>mode</var> (<b>live</b> or <b>recorded</b>) whose reading names the fallback code <var>fallback</var> ("" for none): a
/// live reading is <parameter>LIVETEXT</parameter>; a recorded one is <parameter>STANDINTEXT</parameter> when it has a fallback, since a sample stood in for the live
/// forecast, and <parameter>RECORDEDTEXT</parameter> otherwise. A recorded reading is never called live. Pure.
ClassMethod Phrase(mode As %String, fallback As %String) As %String
{
    If mode = "live" Return ..#LIVETEXT
    Return $Select(fallback '= "": ..#STANDINTEXT, 1: ..#RECORDEDTEXT)
}

/// The fallback code of <var>reading</var> (a reading record of the data API, whose <b>payload</b> is JSON text, or a reading as
/// <method>OcuRush.Engine.Weather.Call</method> returns it, whose payload is parsed), "" when its payload names none.
ClassMethod Fallback(reading As %DynamicObject) As %String
{
    Set tPayload = reading.payload
    If '$IsObject(tPayload) Set tPayload = $Select(tPayload = "": {}, 1: {}.%FromJSON(tPayload))
    Return tPayload.%Get("fallback")
}

/// The weather block of <var>reading</var> (see <method>Fallback</method>): <b>{mode, fetchedAt, source, peakAt, fallback}</b>, with <b>fallback</b> the
/// code or <b>null</b>. The block both the scene's <b>real.weather</b> and the state's <b>weather</b> carry. Pure.
ClassMethod Weather(reading As %DynamicObject) As %DynamicObject
{
    Set tWeather = {"mode": (reading.mode), "fetchedAt": (reading.fetchedAt), "source": (reading.source), "peakAt": (reading.peakAt)}
    Set tFallback = ..Fallback(reading)
    If tFallback = "" {
        Do tWeather.%Set("fallback", "", "null")
    } Else {
        Set tWeather.fallback = tFallback
    }
    Return tWeather
}

/// The figures of a humidity scene that come from the reading <var>reading</var> (a record of the data API at <var>readingPath</var>) and the season's line
/// <var>threshold</var>, by slot name in <var>by</var>: <b>peak</b> and <b>threshold</b> (a percent, as <method>OcuRush.Engine.Composer.FormatPercent</method> writes it),
/// <b>forecast</b> (<method>Phrase</method> of the reading's own mode and fallback), <b>fetchedAt</b> (as <method>OcuRush.Engine.Composer.FormatTime</method> writes the reading's
/// fetch time) and <b>source</b> (the host of the reading's source; the figure's value is the whole address). Each is a figure of
/// <method>OcuRush.Engine.Composer.Figure</method>. Pure.
ClassMethod Figures(reading As %DynamicObject, threshold As %Integer, readingPath As %String, Output by)
{
    Kill by
    Set tPhrase = ..Phrase(reading.mode, ..Fallback(reading))
    Set tPeak = +reading.peakHumidity
    Set by("peak") = ##class(OcuRush.Engine.Composer).Figure("peak", tPeak, ##class(OcuRush.Engine.Composer).FormatPercent(tPeak), ##class(OcuRush.Engine.Composer).Record(readingPath, "peakHumidity"), "number")
    Set by("threshold") = ##class(OcuRush.Engine.Composer).Figure("threshold", threshold, ##class(OcuRush.Engine.Composer).FormatPercent(threshold), {"rule": "the season's damp-air line: the peak humidity at which a day is damp", "from": []}, "number")
    Set by("forecast") = ##class(OcuRush.Engine.Composer).Figure("forecast", tPhrase, tPhrase, {"rule": "which forecast the reading came from, by the reading's mode and fallback", "from": [(readingPath)]})
    Set by("fetchedAt") = ##class(OcuRush.Engine.Composer).Figure("fetchedAt", reading.fetchedAt, ##class(OcuRush.Engine.Composer).FormatTime(reading.fetchedAt), ##class(OcuRush.Engine.Composer).Record(readingPath, "fetchedAt"))
    Set by("source") = ##class(OcuRush.Engine.Composer).Figure("source", reading.source, ..Host(reading.source), ##class(OcuRush.Engine.Composer).Record(readingPath, "source"))
}

/// The host of the address <var>url</var>: <b>https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly</b> is <b>api.weather.gov</b>; an address with no
/// scheme is read from its start, and the text up to the first <b>/</b> or <b>:</b> is the host. Pure.
ClassMethod Host(url As %String) As %String
{
    Set tRest = $Piece(url, "://", $Length(url, "://"))
    Return $Piece($Piece(tRest, "/", 1), ":", 1)
}

/// The day's weather for the state, in <var>weather</var>: <b>{date, peakHumidity, threshold, damp, mode, source, fetchedAt, peakAt, fallback, text}</b> of the day's
/// reading <var>reading</var> (a record of the data API) under <var>rule</var> (the season's <b>rules.humidity</b>, "" for none). <b>damp</b> is
/// whether the peak is at or above the line; <b>text</b> is <parameter>DRYTEXT</parameter> filled with the day's figures when the day is not damp, and <b>null</b> on a damp
/// day. With no rule, <b>threshold</b> is <b>null</b>, <b>damp</b> is false and <b>text</b> is <b>null</b>. Returns an error, with <var>weather</var> "", when the
/// text cannot be filled. Pure.
ClassMethod Day(reading As %DynamicObject, rule, Output weather As %DynamicObject) As %Status
{
    Set weather = ""
    Try {
        Set tPeak = +reading.peakHumidity
        Set tBlock = ..Weather(reading)
        Set tWeather = {"date": ($Extract(reading.gameDate, 1, 10))}
        Do tWeather.%Set("peakHumidity", tPeak, "number")
        If '$IsObject(rule) {
            Do tWeather.%Set("threshold", "", "null")
            Do tWeather.%Set("damp", 0, "boolean")
        } Else {
            Do tWeather.%Set("threshold", +rule.threshold, "number")
            Do tWeather.%Set("damp", (tPeak >= rule.threshold), "boolean")
        }
        Set tWeather.mode = tBlock.mode, tWeather.source = tBlock.source, tWeather.fetchedAt = tBlock.fetchedAt, tWeather.peakAt = tBlock.peakAt
        Do tWeather.%Set("fallback", tBlock.%Get("fallback"), tBlock.%GetTypeOf("fallback"))
        Set tLine = ""
        If $IsObject(rule) && (tPeak < rule.threshold) {
            Do ..Figures(reading, +rule.threshold, "", .tBy)
            Kill tWords, tKnown
            For tSlot = "forecast", "peak", "threshold" {
                Set tWords(tSlot) = tBy(tSlot).text, tKnown(tSlot) = ""
            }
            Set tLine = ##class(OcuRush.Engine.Composer).Filled("the dry day", "text", ..#DRYTEXT, .tWords, .tKnown, ##class(OcuRush.Engine.Composer).#SITUATIONMAX)
        }
        If tLine = "" {
            Do tWeather.%Set("text", "", "null")
        } Else {
            Set tWeather.text = tLine
        }
        Set weather = tWeather
    } Catch ex {
        Set weather = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The condition of the humidity KPI for the damp-air line <var>threshold</var>: the set of every whole peak from <var>threshold</var> to
/// <parameter>TOP</parameter>, <b>{[PeakHumidity].&amp;[88],...,[PeakHumidity].&amp;[100]}</b> for 88. The product refuses a condition over
/// <parameter>CONDITIONMAX</parameter> characters and fails the raise of a range, so the line is a member set, and the lowest line that fits is 77. Throws a status
/// that says so for a line that is not a whole number up to <parameter>TOP</parameter>, or whose set is too long. Pure.
ClassMethod Condition(threshold As %Integer) As %String
{
    If (threshold '= +threshold) || (threshold '= (threshold \ 1)) || (threshold < 1) || (threshold > ..#TOP) {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "The damp-air line is a whole percent from 1 to " _ ..#TOP _ "; " _ threshold _ " is not."))
    }
    Set tSet = ""
    For tPeak = threshold:1:..#TOP {
        Set tSet = tSet _ $Select(tSet = "": "", 1: ",") _ "[PeakHumidity].&[" _ tPeak _ "]"
    }
    Set tSet = "{" _ tSet _ "}"
    If $Length(tSet) > ..#CONDITIONMAX {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "The damp-air line " _ threshold _ " makes a KPI condition of " _ $Length(tSet) _ " characters, and the product accepts " _ ..#CONDITIONMAX _ " at most."))
    }
    Return tSet
}

}
