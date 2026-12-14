/// Pins the pure rules of damp air (Story 3.3b, AD-2, AD-4, AD-8, AD-14) without a game: the detector of the humidity event
/// (<class>OcuRush.Engine.Humidity</class>.<method>Detect</method>: a reading at the season's line is damp and one under it is not, and the lot at stake is the largest good lot of the
/// rule's parts), the words that say which forecast a reading came from and the figures that state them, the condition of the humidity KPI built from the season's line
/// (and its definition through <method>OcuRush.Install.KpiDefinitions.ForKind</method>), and the day's plain line. It needs no installed instance and reads and writes nothing.
Class OcuRush.Test.HumidityRule Extends %UnitTest.TestCase
{

/// The address of the recorded samples' source.
Parameter SOURCE = "https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly";

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The season's damp-air rule for the line <var>threshold</var> and the parts <var>items</var> (a comma-separated list).
ClassMethod Rule(threshold As %Integer, items As %String) As OcuRush.Content.Humidity
{
    Set tRule = ##class(OcuRush.Content.Humidity).%New()
    Set tRule.threshold = threshold
    For i = 1:1:$Length(items, ",") {
        Do tRule.items.Insert($Piece(items, ",", i))
    }
    Return tRule
}

/// A reading as <method>OcuRush.Engine.Weather.Call</method> returns it, with the peak <var>peak</var>.
ClassMethod Reading(peak As %Integer) As %DynamicObject
{
    Return {"uid": "OCR-1-D1-humidity-1", "peakHumidity": (peak), "peakAt": "2026-12-07T05:00:00Z", "fetchedAt": "2026-12-06T10:57:29Z", "mode": "recorded", "source": (..#SOURCE), "payload": {"requested": "recorded"}}
}

/// A reading as the data API holds it (its payload is JSON text), with the peak <var>peak</var>, the mode <var>mode</var> and the fallback <var>fallback</var> ("" for none).
ClassMethod Record(peak As %Integer, mode As %String, fallback As %String = "") As %DynamicObject
{
    Set tPayload = {"requested": "live", "coordinates": "40.2641,-76.7954"}
    If fallback '= "" Set tPayload.fallback = fallback
    Return {"uid": "OCR-1-D2-humidity-1", "gameDate": "2026-12-15", "peakHumidity": (peak), "peakAt": "2026-12-09T03:00:00Z", "fetchedAt": "2026-12-06T10:57:29Z", "mode": (mode), "source": (..#SOURCE), "payload": (tPayload.%ToJSON())}
}

/// A lot as the data API lists it.
ClassMethod Lot(uid As %String, item As %String, quantity As %Integer, expires As %String) As %DynamicObject
{
    Return {"uid": (uid), "productId": (item), "siteLocationId": "LOC-WARE-001", "quantity": (quantity), "expirationDate": (expires _ "T11:24:00Z")}
}

/// The stock of the rule's two parts and a third: on the game date 2026-12-14 the good lots are those expiring after 2027-01-04.
ClassMethod Stock() As %DynamicArray
{
    Return [
        (..Lot("A-small", "PART001", 500, "2028-01-01")),
        (..Lot("B-big", "PART001", 900, "2028-02-01")),
        (..Lot("C-big-early", "PART002", 900, "2027-06-01")),
        (..Lot("D-short", "PART001", 9999, "2027-01-04")),
        (..Lot("E-empty", "PART002", 0, "2028-01-01")),
        (..Lot("F-other", "PART003", 5000, "2028-01-01"))
    ]
}

/// A reading at the line is damp and one under it is not: <b>Detect</b> with a peak of 88 and a line of 88 gives the facts, with 87 it gives "", and with no
/// rule or no reading it gives "". The facts of a damp day name the reading, its peak, the line and the lead lot.
Method TestTheLineIsReachedAtTheThreshold()
{
    Set tRule = ..Rule(88, "PART001,PART002"), tClass = "OcuRush.Engine.Humidity"
    Set tFacts = $ClassMethod(tClass, "Detect", ..Reading(88), tRule, ..Stock(), "2026-12-14")
    If '$$$AssertTrue($IsObject(tFacts), "a peak of 88 under a line of 88 is damp") Return
    Do $$$AssertEquals(tFacts.reading _ "|" _ tFacts.peak _ "|" _ tFacts.threshold, "OCR-1-D1-humidity-1|88|88", "the facts name the reading, its peak and the line")
    Do $$$AssertEquals($ClassMethod(tClass, "Detect", ..Reading(87), tRule, ..Stock(), "2026-12-14"), "", "a peak of 87 is not damp")
    Do $$$AssertTrue($IsObject($ClassMethod(tClass, "Detect", ..Reading(100), tRule, ..Stock(), "2026-12-14")), "a peak of 100 is damp")
    Do $$$AssertEquals($ClassMethod(tClass, "Detect", ..Reading(93), "", ..Stock(), "2026-12-14"), "", "a season with no damp-air rule has no damp day")
    Do $$$AssertEquals($ClassMethod(tClass, "Detect", "", tRule, ..Stock(), "2026-12-14"), "", "a day with no reading has no damp day")
    Do $$$AssertEquals($ClassMethod(tClass, "Detect", ..Reading(87), ..Rule(87, "PART001"), ..Stock(), "2026-12-14").peak, 87, "the line is the rule's own, not a number of the class")
}

/// The lot at stake of a damp day is the good lot of the rule's parts with the most units, then the earliest expiry, then the lowest uid: of the stock, the 900-unit lots
/// of two parts tie on units and the earlier expiry wins; a lot that is short-dated, empty or of a part the rule does not name is never the lead; with two lots tied on units and expiry the lower uid
/// wins; and a day with no good lot of the parts has the facts of the reading and no lot.
Method TestTheLotAtStakeIsTheLargestGoodLot()
{
    Set tRule = ..Rule(88, "PART001,PART002"), tClass = "OcuRush.Engine.Humidity"
    Set tFacts = $ClassMethod(tClass, "Detect", ..Reading(93), tRule, ..Stock(), "2026-12-14")
    Do $$$AssertEquals(tFacts.lot _ "|" _ tFacts.item _ "|" _ tFacts.units _ "|" _ tFacts.expiresOn _ "|" _ tFacts.location, "C-big-early|PART002|900|2027-06-01|LOC-WARE-001", "the lead is the largest good lot, the earlier of two that tie on units")
    Set tOnly = $ClassMethod(tClass, "Detect", ..Reading(93), ..Rule(88, "PART001"), ..Stock(), "2026-12-14")
    Do $$$AssertEquals(tOnly.lot _ "|" _ tOnly.units, "B-big|900", "with only the first part named, its largest good lot is the lead, not the short-dated 9,999")
    Set tTied = [(..Lot("Z-late", "PART001", 700, "2028-01-01")), (..Lot("M-mid", "PART002", 700, "2028-01-01"))]
    Set tLowest = $ClassMethod(tClass, "Detect", ..Reading(93), tRule, tTied, "2026-12-14")
    Do $$$AssertEquals(tLowest.lot, "M-mid", "lots tied on units and expiry are taken in order of their uid")
    Set tNone = $ClassMethod(tClass, "Detect", ..Reading(93), tRule, [(..Lot("D-short", "PART001", 9999, "2027-01-04")), (..Lot("E-empty", "PART002", 0, "2028-01-01")), (..Lot("F-other", "PART003", 5000, "2028-01-01"))], "2026-12-14")
    If $$$AssertTrue($IsObject(tNone), "a damp day with no good lot of the parts is still an event") {
        Do $$$AssertEquals(tNone.%IsDefined("lot") _ "|" _ tNone.peak _ "|" _ tNone.threshold, "0|93|88", "its facts hold the reading and no lot")
    }
}

/// Each forecast has its words, and a recorded reading is never called live: a live reading is "the live forecast"; a recorded one is "a recorded forecast"; a recorded one that stood
/// in for a live forecast (it names a fallback) is "a recorded forecast standing in for the live one". The figures state the phrase, the peak and the line as percents, the fetch time and the source's
/// host, and the weather block carries the reading's own mode, fetch time, source, peak hour and fallback (<b>null</b> for none).
Method TestEachForecastHasItsPhrase()
{
    Set tClass = "OcuRush.Engine.Humidity"
    Do $$$AssertEquals($ClassMethod(tClass, "Phrase", "live", ""), "the live forecast", "a live reading is the live forecast")
    Do $$$AssertEquals($ClassMethod(tClass, "Phrase", "recorded", ""), "a recorded forecast", "a recorded reading is a recorded forecast")
    Do $$$AssertEquals($ClassMethod(tClass, "Phrase", "recorded", "no-url"), "a recorded forecast standing in for the live one", "a sample that stood in says so")
    Do $$$AssertEquals($ClassMethod(tClass, "Phrase", "recorded", "no-series"), "a recorded forecast standing in for the live one", "whatever the fallback code")
    For tFallback = "", "no-url", "timeout" {
        Do $$$AssertTrue($ClassMethod(tClass, "Phrase", "recorded", tFallback) '[ "the live forecast", "a recorded reading is never called the live forecast (fallback '" _ tFallback _ "')")
    }
    Set tPath = "/api/SC/scdata/v1/humidityreadings/OCR-1-D2-humidity-1"
    Do $ClassMethod(tClass, "Figures", ..Record(93, "recorded", "no-url"), 88, tPath, .tBy)
    Do $$$AssertEquals(tBy("forecast").text, "a recorded forecast standing in for the live one", "the forecast figure says a sample stood in")
    Do $$$AssertEquals(tBy("peak").text _ "|" _ tBy("peak").value _ "|" _ tBy("threshold").text _ "|" _ tBy("threshold").value, "93%|93|88%|88", "the peak and the line are percents")
    Do $$$AssertEquals(tBy("fetchedAt").text _ "|" _ tBy("fetchedAt").value, "December 6, 2026 at 10:57 UTC|2026-12-06T10:57:29Z", "the fetch time is in words, with its ISO value")
    Do $$$AssertEquals(tBy("source").text _ "|" _ tBy("source").value, "api.weather.gov|" _ ..#SOURCE, "the source is the host, with the whole address as its value")
    Do $$$AssertEquals(tBy("peak").source.path _ "|" _ tBy("peak").source.field _ "|" _ tBy("fetchedAt").source.field _ "|" _ tBy("source").source.field, tPath _ "|peakHumidity|fetchedAt|source", "the reading's figures name the reading and its field")
    Do $ClassMethod(tClass, "Figures", ..Record(93, "live"), 88, tPath, .tLive)
    Do $$$AssertEquals(tLive("forecast").text, "the live forecast", "a live reading's figure says the live forecast")
    Set tBlock = $ClassMethod(tClass, "Weather", ..Record(93, "recorded", "no-url"))
    Do $$$AssertEquals(tBlock.%ToJSON(), "{""mode"":""recorded"",""fetchedAt"":""2026-12-06T10:57:29Z"",""source"":""" _ ..#SOURCE _ """,""peakAt"":""2026-12-09T03:00:00Z"",""fallback"":""no-url""}", "the weather block of a sample that stood in names its fallback")
    Set tBlock = $ClassMethod(tClass, "Weather", ..Record(93, "live"))
    Do $$$AssertEquals(tBlock.mode _ "|" _ tBlock.%GetTypeOf("fallback"), "live|null", "the weather block of a live reading has a null fallback")
}

/// The condition of the humidity KPI names every whole peak from the line to 100: a line of 88 gives the 13 members <b>[PeakHumidity].&amp;[88]</b> to <b>[PeakHumidity].&amp;[100]</b> in braces, 275
/// characters; the lowest line that fits the product's 512 characters is 77 (506 characters), and 76 is an error that says so; a line that is not a whole percent
/// is an error. <b>ForKind</b> of the humidity kind carries the condition of its season's line, gives no condition without the season's rules, and is an error for a season with no damp-air rule.
Method TestTheConditionNamesEveryPeakFromTheThreshold()
{
    Set tClass = "OcuRush.Engine.Humidity"
    Set tCondition = $ClassMethod(tClass, "Condition", 88)
    Do $$$AssertEquals($Length(tCondition, "],[") _ "|" _ $Length(tCondition), "13|275", "88 gives 13 members in 275 characters")
    Do $$$AssertEquals($Piece(tCondition, ",", 1) _ "..." _ $Piece(tCondition, ",", *), "{[PeakHumidity].&[88]...[PeakHumidity].&[100]}", "from the line to 100, in braces")
    Do $$$AssertEquals($Length($ClassMethod(tClass, "Condition", 77)), 506, "77 gives the longest set that fits: 506 characters")
    Do $$$AssertTrue($Length($ClassMethod(tClass, "Condition", 77)) <= $Parameter(tClass, "CONDITIONMAX"), "and it fits in the product's " _ $Parameter(tClass, "CONDITIONMAX"))
    Do $$$AssertEquals($ClassMethod(tClass, "Condition", 100), "{[PeakHumidity].&[100]}", "100 gives one member")
    For tBad = 76, 0, 88.5, "x", 101 {
        Set tText = ""
        Try {
            Do $ClassMethod(tClass, "Condition", tBad)
        } Catch ex {
            Set tText = $System.Status.GetOneStatusText(ex.AsStatus())
        }
        Do $$$AssertTrue(tText '= "", "a line of '" _ tBad _ "' is an error")
        If tBad = 76 Do $$$AssertTrue(tText [ "512", "76 is refused and the error names the product's limit")
    }
    Set tRules = ##class(OcuRush.Content.Rules).%New()
    Set tRules.humidity = ..Rule(88, "PART001")
    Set tDefinition = ##class(OcuRush.Install.KpiDefinitions).ForKind("humidity", tRules)
    Do $$$AssertEquals(tDefinition.name _ "|" _ tDefinition.baseObject _ "|" _ tDefinition.deepseeKpiSpec.cube, "OcuRushHumidity|HumidityReading|OcuRushHumidityCube", "the humidity definition is the KPI over the humidity cube")
    Do $$$AssertEquals(tDefinition.deepseeKpiSpec.kpiConditions.%ToJSON(), [(tCondition)].%ToJSON(), "its one condition is built from the season's line")
    Set tRules.humidity = ..Rule(90, "PART001")
    Do $$$AssertEquals(##class(OcuRush.Install.KpiDefinitions).ForKind("humidity", tRules).deepseeKpiSpec.kpiConditions.%Get(0), $ClassMethod(tClass, "Condition", 90), "a changed line changes the condition")
    Do $$$AssertEquals(##class(OcuRush.Install.KpiDefinitions).ForKind("humidity").deepseeKpiSpec.kpiConditions.%ToJSON(), "[]", "the list itself holds no condition")
    Do $$$AssertTrue(tDefinition.description [ "damp-air line", "the description names the season's line")
    Do $$$AssertTrue($Length(tDefinition.description) <= 128, "and fits the issue field: " _ $Length(tDefinition.description))
    Set tNoRule = ##class(OcuRush.Content.Rules).%New()
    Set tText = ""
    Try {
        Do ##class(OcuRush.Install.KpiDefinitions).ForKind("humidity", tNoRule)
    } Catch ex {
        Set tText = $System.Status.GetOneStatusText(ex.AsStatus())
    }
    Do $$$AssertTrue(tText [ "rules.humidity", "a season with no damp-air rule is an error that names it")
    Do $$$AssertEquals(##class(OcuRush.Install.KpiDefinitions).ForKind("expiry", tNoRule).name, "OcuRushExpiry", "another kind is returned as the list gives it")
}

/// The humidity KPI's public words are the ruled ones, word for word (QA, Design Notes item 1(b)): its name, its label "OcuRush damp-air readings" and its description "Raises one issue per daily humidity reading of an OcuRush game that
/// reaches the season's damp-air line.", and the rest of its definition that the product shows (it raises issues, from the first reading, through the scene process's analysis). The definition is the same for any season's line.
Method TestTheKpiCarriesItsRuledWords()
{
    Set tRules = ##class(OcuRush.Content.Rules).%New()
    Set tRules.humidity = ..Rule(88, "PART001")
    For tLine = 88, 95 {
        Set tRules.humidity.threshold = tLine
        Set tDefinition = ##class(OcuRush.Install.KpiDefinitions).ForKind("humidity", tRules)
        Do $$$AssertEquals(tDefinition.name, "OcuRushHumidity", "a line of " _ tLine _ ": the name")
        Do $$$AssertEquals(tDefinition.label, "OcuRush damp-air readings", "a line of " _ tLine _ ": the label is the ruled one")
        Do $$$AssertEquals(tDefinition.description, "Raises one issue per daily humidity reading of an OcuRush game that reaches the season's damp-air line.", "a line of " _ tLine _ ": the description is the ruled one")
        Do $$$AssertEquals(tDefinition.issueKpi _ "|" _ tDefinition.%GetTypeOf("issueKpi") _ "|" _ tDefinition.analysisService _ "|" _ tDefinition.watchingThreshold _ "|" _ tDefinition.warningThreshold, "1|boolean|OcuRush Scene|0|1", "a line of " _ tLine _ ": it raises issues of the scene process from the first reading")
        Do $$$AssertEquals(tDefinition.deepseeKpiSpec.kpiMeasure _ "|" _ tDefinition.deepseeKpiSpec.valueType _ "|" _ tDefinition.deepseeKpiSpec.namespace, "%COUNT|raw|SC", "a line of " _ tLine _ ": it counts readings in the SC namespace")
    }
}

/// The day's plain line is filled: a reading of 82 under a line of 88 gives <b>damp</b> false and the line "No damp-air issue today: a recorded forecast peaks at 82% humidity, under the 88% line this
/// season treats as damp."; a sample that stood in is named in it; a reading of 93 gives <b>damp</b> true and no text; a reading at the line is damp; a season with no rule gives no line and a null
/// line. The block carries the reading's date, peak, mode, source, fetch time, peak hour and fallback.
Method TestTheDryDayLineIsFilled()
{
    Set tClass = "OcuRush.Engine.Humidity", tRule = ..Rule(88, "PART001,PART002")
    Do $$$AssertStatusOK($ClassMethod(tClass, "Day", ..Record(82, "recorded"), tRule, .tWeather), "the dry day is worked out")
    Do $$$AssertEquals(tWeather.text, "No damp-air issue today: a recorded forecast peaks at 82% humidity, under the 88% line this season treats as damp.", "the line is the ruled sentence with the day's figures")
    Do $$$AssertEquals(tWeather.damp _ "|" _ tWeather.peakHumidity _ "|" _ tWeather.threshold _ "|" _ tWeather.date, "0|82|88|2026-12-15", "damp is false, with the peak, the line and the date")
    Do $$$AssertEquals(tWeather.mode _ "|" _ tWeather.source _ "|" _ tWeather.fetchedAt _ "|" _ tWeather.peakAt _ "|" _ tWeather.%GetTypeOf("fallback"), "recorded|" _ ..#SOURCE _ "|2026-12-06T10:57:29Z|2026-12-09T03:00:00Z|null", "the reading's own mode, source, fetch time, peak hour and no fallback")
    Do $$$AssertEquals(tWeather.%GetTypeOf("damp"), "boolean", "damp is a JSON boolean")
    Do $$$AssertStatusOK($ClassMethod(tClass, "Day", ..Record(82, "recorded", "no-series"), tRule, .tStood), "a day whose sample stood in is worked out")
    Do $$$AssertEquals(tStood.text, "No damp-air issue today: a recorded forecast standing in for the live one peaks at 82% humidity, under the 88% line this season treats as damp.", "the line names the sample that stood in")
    Do $$$AssertEquals(tStood.fallback, "no-series", "and the block carries the fallback")
    Do $$$AssertStatusOK($ClassMethod(tClass, "Day", ..Record(93, "recorded"), tRule, .tDamp), "the damp day is worked out")
    Do $$$AssertEquals(tDamp.damp _ "|" _ tDamp.%GetTypeOf("text"), "1|null", "at 93 the day is damp and has no line")
    Do $$$AssertStatusOK($ClassMethod(tClass, "Day", ..Record(88, "recorded"), tRule, .tLine), "a day at the line is worked out")
    Do $$$AssertEquals(tLine.damp _ "|" _ tLine.%GetTypeOf("text"), "1|null", "at the line the day is damp and has no line")
    Do $$$AssertStatusOK($ClassMethod(tClass, "Day", ..Record(87, "recorded"), tRule, .tUnder), "a day under the line is worked out")
    Do $$$AssertEquals(tUnder.damp, 0, "at 87 the day is not damp")
    Do $$$AssertStatusOK($ClassMethod(tClass, "Day", ..Record(93, "recorded"), "", .tNone), "a season with no rule is worked out")
    Do $$$AssertEquals(tNone.%GetTypeOf("threshold") _ "|" _ tNone.damp _ "|" _ tNone.%GetTypeOf("text") _ "|" _ tNone.peakHumidity, "null|0|null|93", "it has a null line, is not damp and has no text")
}

}
