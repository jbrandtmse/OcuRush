/// Pins the rules of the day's board and the season's result (Story 3.4b; <class>OcuRush.Engine.Board</class>, AD-8, AD-14, DW-108): the score is the season's starting score plus the sum of every ledger
/// line, to the cent; an empty ledger gives zeros and the starting score; an account with no line is $0.00 and an account the board has no label for is an error that names it; <b>today</b> is the
/// by-day entry of the day; the nine figures keep their order, labels and sources; the result is made on the season's last day alone; and every public text equals the ruled one word for word and fits its limit after it is filled (<class>OcuRush.Test.Boundary</class> checks that none holds a digit). It needs no installed instance and makes no product call: the KPI answers are given in memory, the season is built in memory and
/// the KPI's name is read from the definitions class.
Class OcuRush.Test.BoardRule Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The ledger KPI's answers for a game that wrote five lines (day 1: fees -171.60, stock -4,961.00; day 2: sales 1,234.56, stock -625.00, fees -0.05) and the task-1 KPI over all suppliers.
ClassMethod Answers() As %DynamicObject
{
    Return {"total": -4523.09, "byAccount": [{"label": "fees", "value": -171.65}, {"label": "sales", "value": 1234.56}, {"label": "stock", "value": -5586}], "byDay": [{"label": 1, "value": -5132.6}, {"label": 2, "value": 609.51}], "suppliers": {"value": 83, "onTime": 1381, "delivered": 1667}}
}

/// The answers for an empty ledger: the product answers an expanded read with one entry labeled "" and the value 0.
ClassMethod EmptyAnswers() As %DynamicObject
{
    Return {"total": 0, "byAccount": [{"label": "", "value": 0}], "byDay": [{"label": "", "value": 0}], "suppliers": {"value": 83, "onTime": 1381, "delivered": 1667}}
}

/// A season of the days <var>dates</var> (a $List of ISO dates) with the score rule <var>start</var>, built in memory.
ClassMethod Season(start As %Integer, dates As %List) As OcuRush.Content.Season
{
    Set tSeason = ##class(OcuRush.Content.Season).%New()
    Set tSeason.id = "fixture-3day"
    Set tSeason.rules = ##class(OcuRush.Content.Rules).%New()
    Set tSeason.rules.score = ##class(OcuRush.Content.Score).%New()
    Set tSeason.rules.score.start = start
    For i = 1:1:$ListLength(dates) {
        Set tDay = ##class(OcuRush.Content.Day).%New()
        Set tDay.date = $List(dates, i)
        Do tSeason.days.Insert(tDay)
    }
    Return tSeason
}

/// The three days of the fixture, as a $List.
ClassMethod ThreeDays() As %List
{
    Return $ListBuild("2026-12-14", "2026-12-15", "2026-12-16")
}

/// The figures of <var>board</var> as <b>slot=text</b>, comma separated, in the order the board holds them.
ClassMethod Texts(figures As %DynamicArray) As %String
{
    Set tText = "", tIter = figures.%GetIterator()
    While tIter.%GetNext(, .tFigure) {
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tFigure.slot _ "=" _ tFigure.text
    }
    Return tText
}

/// The score is the starting score plus the total, to the cent; an empty ledger gives zeros and the starting score; an account the ledger has no line for is $0.00; an account the board has no label for is
/// an error that names it, and nothing is made; <b>today</b> is the by-day entry whose number is the day, and 0 when there is none; an entry with no number is an error; the starting score is the season's own
/// (<b>rules.score.start</b>). The figure's value is the number the text shows.
Method TestTheScoreIsTheStartPlusEveryLedgerLine()
{
    Set tClass = "OcuRush.Engine.Board"
    Do $$$AssertEquals($ClassMethod(tClass, "Score", 100000, -4523.09), 95476.91, "the score is the start plus the total, to the cent")
    Do $$$AssertEquals($ClassMethod(tClass, "Score", 100000, 0), 100000, "an empty ledger leaves the start")
    Do $$$AssertEquals($ClassMethod(tClass, "Score", 0, 609.51), 609.51, "a start of zero is allowed")
    Do $$$AssertEquals($ClassMethod(tClass, "Score", 100000, -0.05), 99999.95, "cents are kept")
    Set tSeason = ..Season(100000, ..ThreeDays())
    Do $$$AssertStatusOK($ClassMethod(tClass, "Compose", 2, "2026-12-15", ..Answers(), tSeason, .tBoard, .tResult), "a board is composed")
    Do $$$AssertEquals(..Texts(tBoard.figures), "today=$609.51,sales=$1,234.56,stock=-$5,586.00,fees=-$171.65,purchases=$0.00,score=95,476.91,share=83%,onTime=1,381,delivered=1,667", "day 2: today is the day's entry, a missing account is $0.00, the score is the start plus the total")
    Do $$$AssertEquals(tBoard.day _ "|" _ tBoard.date, "2|2026-12-15", "the board is day 2's, with its date")
    Set tScore = tBoard.figures.%Get(5)
    Do $$$AssertEquals(tScore.slot _ "|" _ tScore.value _ "|" _ tScore.%GetTypeOf("value"), "score|95476.91|number", "the score's value is the number")
    Do $$$AssertEquals(tBoard.figures.%Get(1).value + tBoard.figures.%Get(2).value + tBoard.figures.%Get(3).value + tBoard.figures.%Get(4).value, -4523.09, "the four accounts sum to the total")
    Do $$$AssertStatusOK($ClassMethod(tClass, "Compose", 1, "2026-12-14", ..Answers(), tSeason, .tBoard, .tResult), "day 1 is composed")
    Do $$$AssertEquals(tBoard.figures.%Get(0).text, "-$5,132.60", "day 1: today is the entry of label 1")
    Do $$$AssertStatusOK($ClassMethod(tClass, "Compose", 3, "2026-12-16", ..Answers(), tSeason, .tBoard, .tResult), "day 3 is composed")
    Do $$$AssertEquals(tBoard.figures.%Get(0).text _ "|" _ tBoard.figures.%Get(0).value, "$0.00|0", "a day with no entry has a total of 0")
    Do $$$AssertStatusOK($ClassMethod(tClass, "Compose", 1, "2026-12-14", ..EmptyAnswers(), tSeason, .tBoard, .tResult), "an empty ledger is composed")
    Do $$$AssertEquals(..Texts(tBoard.figures), "today=$0.00,sales=$0.00,stock=$0.00,fees=$0.00,purchases=$0.00,score=100,000,share=83%,onTime=1,381,delivered=1,667", "an empty ledger gives zeros and the starting score")
    Set tAnswers = ..Answers()
    Do tAnswers.byAccount.%Push({"label": "refunds", "value": -5})
    Set tSC = $ClassMethod(tClass, "Compose", 2, "2026-12-15", tAnswers, tSeason, .tBoard, .tResult)
    Do $$$AssertStatusNotOK(tSC, "an account the board has no label for is an error")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "refunds", "the error names the account")
    Do $$$AssertEquals(tBoard _ "|" _ tResult, "|", "and nothing is made")
    Set tAnswers = ..Answers()
    Set tAnswers.byDay = [{"label": 2, "value": "x"}]
    Do $$$AssertStatusNotOK($ClassMethod(tClass, "Compose", 2, "2026-12-15", tAnswers, tSeason, .tBoard, .tResult), "an entry with no number is an error")
    Do $$$AssertStatusOK($ClassMethod(tClass, "Compose", 3, "2026-12-16", ..Answers(), ..Season(25000, ..ThreeDays()), .tBoard, .tResult), "a season with another starting score is composed")
    Do $$$AssertEquals(tBoard.figures.%Get(5).value _ "|" _ tBoard.figures.%Get(5).text _ "|" _ tResult.figures.%Get(3).text, "20476.91|20,476.91|25,000", "the score and the start come from the season's rule")
    Set tSeason.rules.score = ""
    Do $$$AssertStatusNotOK($ClassMethod(tClass, "Compose", 2, "2026-12-15", ..Answers(), tSeason, .tBoard, .tResult), "a season with no score rule is an error")
}

/// The board holds nine figures in the order <b>today</b>, <b>sales</b>, <b>stock</b>, <b>fees</b>, <b>purchases</b>, <b>score</b>, <b>share</b>, <b>onTime</b>, <b>delivered</b>, each <b>{slot, label, value,
/// text, source}</b> with the ruled label; the ledger figures name the KPI's path (the by-day read for <b>today</b>, the by-account read for each account) and the field <b>value</b>; the score names the rule and the
/// plain read of the KPI; the supplier figures name the unexpanded task-1 read and the fields <b>value</b>, <b>details.rawValue</b> and <b>details.baseValue</b>. No result is made before the season's last day.
Method TestTheBoardFiguresCarryTheirLabelsAndSources()
{
    Set tSeason = ..Season(100000, ..ThreeDays())
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Board).Compose(2, "2026-12-15", ..Answers(), tSeason, .tBoard, .tResult), "a board is composed")
    Do $$$AssertEquals(tBoard.%GetTypeOf("figures"), "array", "the figures are an array")
    Do $$$AssertEquals(tBoard.figures.%Size(), 9, "the board holds nine figures")
    Do $$$AssertEquals(tResult, "", "day 2 of 3 makes no result")
    Set tLabels = "today=Ledger total today,sales=Sales so far,stock=Stock change at cost so far,fees=Fees so far,purchases=Purchases so far,score=Score,share=Supply shipments on time,onTime=On-time supply shipments,delivered=Delivered supply shipments"
    Set tGot = "", tIter = tBoard.figures.%GetIterator()
    While tIter.%GetNext(, .tFigure) {
        Do $$$AssertEquals(tFigure.%Size(), 5, tFigure.slot _ " has its five members")
        Set tGot = tGot _ $Select(tGot = "": "", 1: ",") _ tFigure.slot _ "=" _ tFigure.label
    }
    Do $$$AssertEquals(tGot, tLabels, "the slots are in order, each with its ruled label")
    Set tLedger = "/api/SC/scbi/v1/kpi/values/OcuRushLedger"
    Set tSupplier = "/api/SC/scbi/v1/kpi/values/OcuRushSupplierOnTime"
    Set tWant = $ListBuild(
        "today|GET " _ tLedger _ "?expandDimension=day value",
        "sales|GET " _ tLedger _ "?expandDimension=account value",
        "stock|GET " _ tLedger _ "?expandDimension=account value",
        "fees|GET " _ tLedger _ "?expandDimension=account value",
        "purchases|GET " _ tLedger _ "?expandDimension=account value",
        "score|rule the season's score rule: its starting score plus the sum of the amounts of every ledger line of the game|" _ tLedger,
        "share|GET " _ tSupplier _ " value",
        "onTime|GET " _ tSupplier _ " details.rawValue",
        "delivered|GET " _ tSupplier _ " details.baseValue")
    For i = 1:1:9 {
        Set tFigure = tBoard.figures.%Get(i - 1), tSource = tFigure.source
        If tSource.%IsDefined("rule") {
            Set tText = tFigure.slot _ "|rule " _ tSource.rule _ "|" _ tSource.from.%Get(0) _ "|" _ tSource.from.%Size()
            Do $$$AssertEquals(tText, $List(tWant, i) _ "|1", tFigure.slot _ " is a rule over the ledger KPI's plain read")
        } Else {
            Do $$$AssertEquals(tFigure.slot _ "|" _ tSource.method _ " " _ tSource.path _ " " _ tSource.field, $List(tWant, i), tFigure.slot _ " names the KPI call and its field")
        }
    }
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Board).Compose(3, "2026-12-16", ..Answers(), tSeason, .tBoard, .tResult), "day 3 is composed")
    Do $$$AssertEquals(tResult.%GetTypeOf("lines"), "array", "the season's last day makes the result")
    Set tSeasonOne = ..Season(0, $ListBuild("2026-12-14"))
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Board).Compose(1, "2026-12-14", ..Answers(), tSeasonOne, .tBoard, .tResult), "a season of one day is composed")
    Do $$$AssertEquals(tResult.%GetTypeOf("figures"), "array", "the last day of a one-day season makes the result")
}

/// The result is <b>{season, lines, figures}</b>: its figures are <b>days</b>, <b>first</b>, <b>last</b>, <b>start</b>, <b>score</b>, <b>sales</b>, <b>stock</b>, <b>fees</b>, <b>purchases</b>, <b>share</b>, <b>onTime</b> and
/// <b>delivered</b> without a label, the rules of <b>days</b>, <b>first</b>, <b>last</b> and <b>start</b> read nothing, and its four lines are the ruled texts filled from them, word for word. The labels and lines are
/// the ruled texts; no template holds an ASCII digit; every line fits its limit with figures far wider than a game gives, and a line longer than the limit is an error that names it.
Method TestTheResultLinesAreFilledWordForWord()
{
    Set tSeason = ..Season(100000, ..ThreeDays())
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Board).Compose(3, "2026-12-16", ..Answers(), tSeason, .tBoard, .tResult), "the last day is composed")
    Do $$$AssertEquals(..Keys(tResult), "season,lines,figures", "the result has its three members")
    Do $$$AssertEquals(tResult.season, "fixture-3day", "it names the season")
    Do $$$AssertEquals(..Texts(tResult.figures), "days=3,first=December 14, 2026,last=December 16, 2026,start=100,000,score=95,476.91,sales=$1,234.56,stock=-$5,586.00,fees=-$171.65,purchases=$0.00,share=83%,onTime=1,381,delivered=1,667", "the figures are in order, with their texts")
    Set tIter = tResult.figures.%GetIterator()
    While tIter.%GetNext(, .tFigure) {
        Do $$$AssertEquals(..Keys(tFigure), "slot,value,text,source", tFigure.slot _ " has no label")
    }
    Set tByScore = tBoard.figures.%Get(5), tInResult = tResult.figures.%Get(4)
    Do $$$AssertEquals(tInResult.slot _ "|" _ tInResult.value, "score|" _ tByScore.value, "the result's score is the board's")
    Do $$$AssertEquals(tInResult.source.%ToJSON(), tByScore.source.%ToJSON(), "with the same source")
    Do $$$AssertEquals(tResult.figures.%Get(0).source.rule _ "|" _ tResult.figures.%Get(0).source.from.%Size(), "the number of game days in the season's content|0", "days is a game rule that reads nothing")
    Do $$$AssertEquals(tResult.figures.%Get(1).source.rule _ "|" _ tResult.figures.%Get(1).source.from.%Size(), "the date of the season's first game day, from its content|0", "first is a game rule that reads nothing")
    Do $$$AssertEquals(tResult.figures.%Get(2).source.rule _ "|" _ tResult.figures.%Get(2).source.from.%Size(), "the date of the season's last game day, from its content|0", "last is a game rule that reads nothing")
    Do $$$AssertEquals(tResult.figures.%Get(3).source.rule _ "|" _ tResult.figures.%Get(3).source.from.%Size(), "the season's starting score, a game rule from its content|0", "start is a game rule that reads nothing")
    Set tLines = "", tIds = ""
    Set tIter = tResult.lines.%GetIterator()
    While tIter.%GetNext(, .tLine) {
        Do $$$AssertEquals(..Keys(tLine), "id,text", "a line has an id and a text")
        Set tIds = tIds _ $Select(tIds = "": "", 1: ",") _ tLine.id
        Set tLines(tLine.id) = tLine.text
    }
    Do $$$AssertEquals(tIds, "end,score,madeOf,suppliers", "the four lines are in order")
    Do $$$AssertEquals($Get(tLines("end")), "The season is over after 3 game days, from December 14, 2026 to December 16, 2026.", "the end line")
    Do $$$AssertEquals($Get(tLines("score")), "Your score is 95,476.91.", "the score line")
    Do $$$AssertEquals($Get(tLines("madeOf")), "It started at 100,000, and every ledger line your choices wrote moved it: sales $1,234.56, stock change at cost -$5,586.00, fees -$171.65 and purchases $0.00.", "the made-of line")
    Do $$$AssertEquals($Get(tLines("suppliers")), "By the product's on-time KPI, 83% of delivered supply shipments arrived on time, 1,381 of 1,667.", "the suppliers line")
    Set tTexts = ##class(OcuRush.Engine.Board).Texts()
    Do $$$AssertEquals(tTexts.labels.%ToJSON(), "{""today"":""Ledger total today"",""sales"":""Sales so far"",""stock"":""Stock change at cost so far"",""fees"":""Fees so far"",""purchases"":""Purchases so far"",""score"":""Score"",""share"":""Supply shipments on time"",""onTime"":""On-time supply shipments"",""delivered"":""Delivered supply shipments""}", "the labels are the ruled ones")
    Do $$$AssertEquals(tTexts.lines.%ToJSON(), "[{""id"":""end"",""text"":""The season is over after {days} game days, from {first} to {last}.""},{""id"":""score"",""text"":""Your score is {score}.""},{""id"":""madeOf"",""text"":""It started at {start}, and every ledger line your choices wrote moved it: sales {sales}, stock change at cost {stock}, fees {fees} and purchases {purchases}.""},{""id"":""suppliers"",""text"":""By the product's on-time KPI, {share} of delivered supply shipments arrived on time, {onTime} of {delivered}.""}]", "the lines are the ruled ones")
    Set tWide = {"total": -99999999999.99, "byAccount": [{"label": "fees", "value": -99999999999.99}, {"label": "sales", "value": -99999999999.99}, {"label": "stock", "value": -99999999999.99}, {"label": "purchases", "value": -99999999999.99}], "byDay": [{"label": 3, "value": -99999999999.99}], "suppliers": {"value": 100, "onTime": 99999999, "delivered": 99999999}}
    Set tWideSeason = ..Season(99999999999, $ListBuild("2026-12-14", "2026-12-15", "2026-12-16"))
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Board).Compose(3, "2026-12-16", tWide, tWideSeason, .tWideBoard, .tWideResult), "wide figures are composed: every line fits its limit")
    Set tHuge = {"total": 0, "byAccount": [{"label": "fees", "value": -1E100}, {"label": "sales", "value": 1E100}, {"label": "stock", "value": -1E100}, {"label": "purchases", "value": 1E100}], "byDay": [], "suppliers": {"value": 100, "onTime": 1, "delivered": 1}}
    Set tSC = ##class(OcuRush.Engine.Board).Compose(3, "2026-12-16", tHuge, tWideSeason, .tWideBoard, .tWideResult)
    Do $$$AssertStatusNotOK(tSC, "a line longer than the limit is an error")
    Do $$$AssertTrue(($System.Status.GetOneStatusText(tSC) [ "madeOf") && (tWideBoard = "") && (tWideResult = ""), "the error names the line, and nothing is made")
}

/// <method>OcuRush.Install.KpiDefinitions.Require</method> gives the definition <b>ForTask</b> gives, for the ledger and the supplier on-time tasks, and throws a status whose text names the task for a task the list has none for;
/// the board's ledger KPI name is the list's.
Method TestRequireGivesTheTaskKpiOrNamesTheTask()
{
    Set tClass = "OcuRush.Install.KpiDefinitions"
    For tTask = "ledger", "supplier-on-time" {
        Do $$$AssertEquals($ClassMethod(tClass, "Require", tTask).%ToJSON(), $ClassMethod(tClass, "ForTask", tTask).%ToJSON(), "Require of " _ tTask _ " is the list's definition")
    }
    Set tText = ""
    Try {
        Do $ClassMethod(tClass, "Require", "nope")
    } Catch ex {
        Set tText = $System.Status.GetOneStatusText(ex.AsStatus())
    }
    Do $$$AssertEquals(tText, "OcuRush.Install.KpiDefinitions lists no business KPI for the task nope.", "an unknown task is a thrown status that names it")
    Do $$$AssertEquals(##class(OcuRush.Install.KpiDefinitions).ForTask("nope"), "", "while ForTask answers an empty string")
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

}
