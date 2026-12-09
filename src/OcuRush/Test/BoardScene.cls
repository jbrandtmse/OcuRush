/// Pins the day's board and the season's result (Story 3.4b; AD-8, AD-14, DW-107, DW-108) with real HTTP as the unprivileged web user on an installed instance whose active season is
/// <b>fixture-3day</b>, in recorded weather mode: after each of days 1 to 3 is advanced, every scene is chosen and applied and <b>GET /state</b> is read, <b>board</b> is that day's, its nine figures equal an
/// independent read (the ledger KPI and the task-1 KPI through the gateway, and the run's ledger rows through the data API summed by account and by day), and on day 3 <b>result</b> holds the four ruled lines filled
/// from its figures. The board is made once, and a new game leaves no board. Each test plays real days, so it runs only on a throwaway stack.
Class OcuRush.Test.BoardScene Extends OcuRush.Test.SupplierSceneCase
{

/// The slots of a board, in order, with their ruled labels.
Parameter LABELS = "today=Ledger total today,sales=Sales so far,stock=Stock change at cost so far,fees=Fees so far,purchases=Purchases so far,score=Score,share=Supply shipments on time,onTime=On-time supply shipments,delivered=Delivered supply shipments";

/// The path of the ledger KPI's values.
Parameter LEDGER = "/api/SC/scbi/v1/kpi/values/OcuRushLedger";

/// The path of the task-1 KPI's values.
Parameter SUPPLIER = "/api/SC/scbi/v1/kpi/values/OcuRushSupplierOnTime";

/// The fixture's starting score.
Parameter START = 100000;

/// The run's ledger rows read through the data API: <var>total</var> is the sum of their amounts, <var>byAccount</var> (a dynamic object) their sums by account and <var>byDay</var> (a dynamic object keyed by
/// the day) by game day, each to the cent, and <var>count</var> their number.
ClassMethod Sums(run As %Integer, Output total, Output byAccount As %DynamicObject, Output byDay As %DynamicObject, Output count As %Integer)
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("rushledgers", .tRows, 1000, {"run": (run)}, {"run": (run)}))
    Set total = 0, byAccount = {}, byDay = {}, count = tRows.%Size()
    Set tIter = tRows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set total = $Number(total + tRow.amount, 2)
        Do byAccount.%Set(tRow.account, $Number(+byAccount.%Get(tRow.account) + tRow.amount, 2), "number")
        Do byDay.%Set(tRow.day, $Number(+byDay.%Get(tRow.day) + tRow.amount, 2), "number")
    }
}

/// A dollar amount as the board writes it, worked out here: the minus sign, the dollar sign, commas and two decimals.
ClassMethod Dollars(amount As %Numeric) As %String
{
    Return $Select(amount < 0: "-", 1: "") _ "$" _ $FNumber($ZAbs(amount), ",", 2)
}

/// A score as the board writes it, worked out here: commas and no currency sign, cents only when it has them.
ClassMethod ScoreText(score As %Numeric) As %String
{
    Return $FNumber(score, ",", $Select(score = (score \ 1): 0, 1: 2))
}

/// The figure of the slot <var>slot</var> of <var>figures</var> (a dynamic array of figures), "" when it has none.
ClassMethod Slot(figures As %DynamicArray, slot As %String) As %DynamicObject
{
    Set tIter = figures.%GetIterator()
    While tIter.%GetNext(, .tFigure) {
        If tFigure.slot = slot Return tFigure
    }
    Return ""
}

/// Asserts the board <var>board</var> of day <var>day</var> (read when the game date was <var>date</var>) against independent reads: its keys, the nine slots in order with their ruled labels, the
/// ledger figures against the data API's rows (today is the day's sum, each account the sum so far, 0 for an account with no row), the score as the start plus every row, the supplier figures against the
/// task-1 KPI's unexpanded read, the text of each figure, and each source (the KPI's path and field, or the rule over the ledger KPI's plain path).
Method AssertBoard(board As %DynamicObject, day As %Integer, date As %String, run As %Integer)
{
    If '$$$AssertTrue($IsObject(board), "day " _ day _ " has a board") Return
    Do $$$AssertEquals(..Keys(board), "day,date,figures", "day " _ day _ ": the board has its three members")
    Do $$$AssertEquals(board.day _ "|" _ board.date, day _ "|" _ date, "day " _ day _ ": the board is the day's, with its date")
    Set tSlots = "", tLabels = "", tIter = board.figures.%GetIterator()
    While tIter.%GetNext(, .tFigure) {
        Set tSlots = tSlots _ $Select(tSlots = "": "", 1: ",") _ tFigure.slot
        Set tLabels = tLabels _ $Select(tLabels = "": "", 1: ",") _ tFigure.slot _ "=" _ tFigure.label
        Do $$$AssertEquals(..Keys(tFigure), "slot,label,value,text,source", "day " _ day _ ": " _ tFigure.slot _ " has its five members")
    }
    Do $$$AssertEquals(tLabels, ..#LABELS, "day " _ day _ ": the nine slots are in order, each with its ruled label")
    Do ..Sums(run, .tTotal, .tByAccount, .tByDay, .tCount)
    Do $$$AssertTrue(tCount > 0, "day " _ day _ ": the run's ledger holds rows: " _ tCount)
    Set tWant = {"today": (+tByDay.%Get(day)), "sales": (+tByAccount.%Get("sales")), "stock": (+tByAccount.%Get("stock")), "fees": (+tByAccount.%Get("fees")), "purchases": (+tByAccount.%Get("purchases"))}
    Set tIter = tWant.%GetIterator()
    While tIter.%GetNext(.tSlot, .tValue) {
        Set tFigure = ..Slot(board.figures, tSlot)
        Do $$$AssertEquals($Number(tFigure.value, 2), $Number(tValue, 2), "day " _ day _ ": " _ tSlot _ " equals the sum of the data API's rows")
        Do $$$AssertEquals(tFigure.text, ..Dollars(tValue), "day " _ day _ ": " _ tSlot _ " is written in dollars")
        Do $$$AssertEquals(tFigure.%GetTypeOf("value"), "number", "day " _ day _ ": " _ tSlot _ " is a number")
    }
    Set tScore = $Number(..#START + tTotal, 2)
    Set tFigure = ..Slot(board.figures, "score")
    Do $$$AssertEquals($Number(tFigure.value, 2), tScore, "day " _ day _ ": the score is the start plus every row")
    Do $$$AssertEquals(tFigure.text, ..ScoreText(tScore), "day " _ day _ ": the score is written with commas and no currency sign")
    Do $$$AssertEquals(..SourceText(tFigure.source), "rule " _ ..#LEDGER, "day " _ day _ ": the score is a rule over the ledger KPI's plain read")
    Do $$$AssertEquals(tFigure.source.rule, "the season's score rule: its starting score plus the sum of the amounts of every ledger line of the game", "day " _ day _ ": the rule is named")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).KpiValue("OcuRushLedger", .tKpiTotal), "day " _ day _ ": the ledger KPI is read")
    Do $$$AssertEquals($Number(tKpiTotal, 2), tTotal, "day " _ day _ ": the KPI's total equals the rows' sum")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).KpiValues("OcuRushLedger", "account", .tAccounts), "day " _ day _ ": the ledger KPI is read by account")
    Set tKpiSum = 0, tIter = tAccounts.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If tEntry.label '= "" Set tKpiSum = $Number(tKpiSum + tEntry.value, 2)
    }
    Do $$$AssertEquals(tKpiSum, tTotal, "day " _ day _ ": the KPI's accounts sum to the rows' sum")
    Do $$$AssertEquals(..SourceText(..Slot(board.figures, "today").source), "GET " _ ..#LEDGER _ "?expandDimension=day value", "day " _ day _ ": today names the by-day read")
    For tSlot = "sales", "stock", "fees", "purchases" {
        Do $$$AssertEquals(..SourceText(..Slot(board.figures, tSlot).source), "GET " _ ..#LEDGER _ "?expandDimension=account value", "day " _ day _ ": " _ tSlot _ " names the by-account read")
    }
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).KpiValues("OcuRushSupplierOnTime", "", .tSupplier), "day " _ day _ ": the task-1 KPI is read unexpanded")
    Set tEntry = tSupplier.%Get(0)
    Do $$$AssertEquals(tEntry.label, "kpi", "day " _ day _ ": the read has the one entry labeled kpi")
    Set tHave = ""
    For tSlot = "share", "onTime", "delivered" {
        Set tFigure = ..Slot(board.figures, tSlot)
        Set tHave = tHave _ $Select(tHave = "": "", 1: ",") _ tFigure.value _ "|" _ tFigure.text
    }
    Set tShare = tEntry.value, tOnTime = tEntry.details.rawValue, tDelivered = tEntry.details.baseValue
    Do $$$AssertEquals(tHave, tShare _ "|" _ tShare _ "%," _ tOnTime _ "|" _ $FNumber(tOnTime, ",", 0) _ "," _ tDelivered _ "|" _ $FNumber(tDelivered, ",", 0), "day " _ day _ ": share, onTime and delivered are the task-1 KPI's value and counts")
    Do $$$AssertEquals(..SourceText(..Slot(board.figures, "share").source), "GET " _ ..#SUPPLIER _ " value", "day " _ day _ ": share names the KPI's value")
    Do $$$AssertEquals(..SourceText(..Slot(board.figures, "onTime").source), "GET " _ ..#SUPPLIER _ " details.rawValue", "day " _ day _ ": onTime names the KPI's on-time count")
    Do $$$AssertEquals(..SourceText(..Slot(board.figures, "delivered").source), "GET " _ ..#SUPPLIER _ " details.baseValue", "day " _ day _ ": delivered names the KPI's delivered count")
}

/// Asserts the result <var>result</var> of the season: its keys, the twelve slots in order with no label, the score the start plus every row of the run and the board's, the figures of the season
/// (three days, the first and last dates, the starting score written 100,000) and the four lines, filled from the figures' texts, word for word.
Method AssertResult(result As %DynamicObject, board As %DynamicObject, run As %Integer)
{
    If '$$$AssertTrue($IsObject(result), "the season has a result") Return
    Do $$$AssertEquals(..Keys(result), "season,lines,figures", "the result has its three members")
    Do $$$AssertEquals(result.season, ..#SEASON, "the result names the season")
    Set tSlots = "", tIter = result.figures.%GetIterator()
    While tIter.%GetNext(, .tFigure) {
        Set tSlots = tSlots _ $Select(tSlots = "": "", 1: ",") _ tFigure.slot
        Do $$$AssertEquals(..Keys(tFigure), "slot,value,text,source", "the result's " _ tFigure.slot _ " has no label")
    }
    Do $$$AssertEquals(tSlots, "days,first,last,start,score,sales,stock,fees,purchases,share,onTime,delivered", "the result's figures are in order")
    Do ..Sums(run, .tTotal, .tByAccount)
    Set tScore = ..Slot(result.figures, "score")
    Do $$$AssertEquals($Number(tScore.value, 2), $Number(..#START + tTotal, 2), "the result's score is the start plus every row of the run")
    Do $$$AssertEquals(tScore.value _ "|" _ tScore.text, ..Slot(board.figures, "score").value _ "|" _ ..Slot(board.figures, "score").text, "and the day-3 board's")
    Do $$$AssertEquals(..Slot(result.figures, "days").text _ "|" _ ..Slot(result.figures, "first").text _ "|" _ ..Slot(result.figures, "last").text, "3|December 14, 2026|December 16, 2026", "three days, from the first date to the last")
    Do $$$AssertEquals(..Slot(result.figures, "start").value _ "|" _ ..Slot(result.figures, "start").text, ..#START _ "|100,000", "the starting score is shown with a thousands separator and no currency sign")
    For tSlot = "sales", "stock", "fees", "purchases", "share", "onTime", "delivered" {
        Do $$$AssertEquals(..Slot(result.figures, tSlot).text _ "|" _ ..SourceText(..Slot(result.figures, tSlot).source), ..Slot(board.figures, tSlot).text _ "|" _ ..SourceText(..Slot(board.figures, tSlot).source), "the result's " _ tSlot _ " is the board's")
    }
    Set tIds = "", tIter = result.lines.%GetIterator()
    While tIter.%GetNext(, .tLine) {
        Set tIds = tIds _ $Select(tIds = "": "", 1: ",") _ tLine.id
        Set tText(tLine.id) = tLine.text
        Do $$$AssertEquals(..Keys(tLine), "id,text", "a line has an id and a text")
    }
    Do $$$AssertEquals(tIds, "end,score,madeOf,suppliers", "the four lines are in order")
    Set tT = ""
    For tSlot = "days", "first", "last", "start", "score", "sales", "stock", "fees", "purchases", "share", "onTime", "delivered" {
        Set tT(tSlot) = ..Slot(result.figures, tSlot).text
    }
    Do $$$AssertEquals($Get(tText("end")), "The season is over after " _ tT("days") _ " game days, from " _ tT("first") _ " to " _ tT("last") _ ".", "the end line is filled from the figures")
    Do $$$AssertEquals($Get(tText("score")), "Your score is " _ tT("score") _ ".", "the score line is filled from the figures")
    Do $$$AssertEquals($Get(tText("madeOf")), "It started at " _ tT("start") _ ", and every ledger line your choices wrote moved it: sales " _ tT("sales") _ ", stock change at cost " _ tT("stock") _ ", fees " _ tT("fees") _ " and purchases " _ tT("purchases") _ ".", "the made-of line is filled from the figures")
    Do $$$AssertEquals($Get(tText("suppliers")), "By the product's on-time KPI, " _ tT("share") _ " of delivered supply shipments arrived on time, " _ tT("onTime") _ " of " _ tT("delivered") _ ".", "the suppliers line is filled from the figures")
    Do $$$AssertTrue($Get(tText("madeOf")) [ "It started at 100,000, and", "the line shows the starting score as 100,000")
}

/// The call log's count of reads of the ledger KPI (any query) and of reads of the task-1 KPI with no query, as <b>ledger|supplier</b>.
ClassMethod KpiCalls() As %String
{
    Return ..Count("SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Path %STARTSWITH ?", ..#LEDGER) _ "|" _ ..Count("SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Path = ?", ..#SUPPLIER)
}

/// Plays day <var>day</var> of the fixture over HTTP as a player does and returns its state in <var>state</var>: advances the day, checks that the board and the result are null while the scenes are
/// ready, chooses every scene (the supplier scene's second option, and on day 1 the expiry scene's first and the humidity scene's drying option), waits for every decision to read applied and reads the state.
/// <var>before</var> returns <method>KpiCalls</method> as it was when the scenes were ready, before the first choice. Returns 1 when the day was played to its end.
Method PlayDay(day As %Integer, Output state, Output before As %String) As %Boolean
{
    If '..Advance(.tReady) Return 0
    Do $$$AssertEquals(tReady.%GetTypeOf("board") _ "|" _ tReady.%GetTypeOf("result"), "null|null", "day " _ day _ ": no board and no result while the scenes are ready")
    Set before = ..KpiCalls()
    If '..ChooseDay(tReady, 1, "", 0, 1) Return 0
    Do ..Read(.state)
    Return $IsObject(state)
}

/// AC 1 and AC 2: each of the fixture's three days ends with its board (nine figures equal to an independent read of the ledger KPI, the data API's ledger rows and the task-1 KPI, with their ruled labels,
/// texts and sources), the board is null at day 0 and while a day's scenes are ready, the state fits the shape file, the phase of the last day is <b>seasonEnd</b>, and then <b>result</b> holds the four ruled
/// lines filled from its figures, with the score equal to the day-3 board's and to the starting score 100,000 plus every ledger row of the run. A day-1 board is null of a result.
Method TestEachDayEndsWithItsBoardAndTheSeasonWithItsResult()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ..Read(.tZero)
    Do $$$AssertEquals(tZero.game.day _ "|" _ tZero.%GetTypeOf("board") _ "|" _ tZero.%GetTypeOf("result"), "0|null|null", "day 0 has no board and no result")
    For tDay = 1:1:3 {
        If '..PlayDay(tDay, .tState) Return
        Do $$$AssertEquals(tState.game.day _ "|" _ tState.game.phase, tDay _ "|" _ $Select(tDay = 3: "seasonEnd", 1: "outcome"), "day " _ tDay _ ": the day is settled")
        Do ..AssertBoard(tState.board, tDay, tState.game.date, tRun)
        If tDay < 3 {
            Do $$$AssertEquals(tState.%GetTypeOf("result"), "null", "day " _ tDay _ ": the result is null before the season's last day")
        }
    }
    Do ..AssertResult(tState.result, tState.board, tRun)
}

/// AC 3: the board is made once. After day 1 is settled, two more reads of the state hold the same board, byte for byte; the ledger cube's latest build row and the call log's KPI reads are the same
/// after the second read as after the first, and the read that made the board added exactly three reads of the ledger KPI and one of the task-1 KPI, each with the run in its call log row. A new game (<b>POST /game</b>) leaves no board row,
/// <b>board</b> and <b>result</b> are null, and the fingerprint is the starting one. Then (<method>AssertAFailedDayAndAFailedBoard</method>) a day whose scenes all failed has its board, and a board that fails
/// to be made is answered 200 with <b>board</b> null, keeps nothing, writes one <b>board-not-made</b> row and is made by the next read once the cause is gone.
Method TestTheBoardIsMadeOnceAndANewGameClearsIt()
{
    If '..PlayDay(1, .tFirst, .tBefore) Return
    Do $$$AssertEquals(tFirst.%GetTypeOf("board"), "object", "the first read after the day settled holds the board")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board"), 1, "the store holds one board row")
    Set tBuild = ##class(OcuRush.Product.Cubes).LatestCubeBuild("OcuRushLedgerCube", "build").id
    Set tKpiCalls = ..Count("SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Path %STARTSWITH ? OR Path %STARTSWITH ?", ..#LEDGER, ..#SUPPLIER)
    Set tMade = ..KpiCalls()
    Do $$$AssertEquals($Piece(tMade, "|", 1) - $Piece(tBefore, "|", 1), 3, "making the board read the ledger KPI three times")
    Do $$$AssertEquals($Piece(tMade, "|", 2) - $Piece(tBefore, "|", 2), 1, "and the task-1 KPI once")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Run = ? AND (Path %STARTSWITH ? OR Path = '" _ ..#SUPPLIER _ "')", ##class(OcuRush.Engine.Reset).Run(), ..#LEDGER), 4, "the four reads carry the run, so the reset clears their call log rows")
    Do ..Read(.tSecond)
    Do ..Read(.tThird)
    Do $$$AssertEquals(tSecond.board.%ToJSON(), tFirst.board.%ToJSON(), "a second read holds the same board")
    Do $$$AssertEquals(tThird.board.%ToJSON(), tFirst.board.%ToJSON(), "and a third")
    Do $$$AssertEquals(##class(OcuRush.Product.Cubes).LatestCubeBuild("OcuRushLedgerCube", "build").id, tBuild, "no new ledger cube build was made")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Path %STARTSWITH ? OR Path %STARTSWITH ?", ..#LEDGER, ..#SUPPLIER), tKpiCalls, "and no new read of the ledger KPI or the task-1 KPI")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board"), 1, "the store still holds one board row")
    Do ##class(OcuRush.Test.SupplierOnTimeGame).Settle()
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board"), 0, "no board row is left")
    Do ..Read(.tAfter)
    Do $$$AssertEquals(tAfter.game.day _ "|" _ tAfter.%GetTypeOf("board") _ "|" _ tAfter.%GetTypeOf("result"), "0|null|null", "the new game's state has no board and no result")
    Do $$$AssertEquals(..Unclean(), "", "the start is the starting fingerprint")
    Do ..AssertAFailedDayAndAFailedBoard()
}

/// On a new game's day 1 advanced over HTTP, every scene set <b>failed</b> by SQL counts as settled: the state is the phase <b>outcome</b> and holds the day's board, with <b>today</b> and the four
/// accounts at 0 ($0.00) and the <b>score</b> the fixture's starting score written 100,000 (the product's answer for an empty ledger). Then, with that board deleted, a ledger line of the run with
/// an account the board has no label for is written through <method>OcuRush.Product.World.InsertLedger</method> and the cubes are synchronized: the state read is answered 200 with <b>board</b>
/// null, the store holds no board for the run and day, one failure is counted and one <b>board-not-made</b> row is logged (no <b>server-error</b> row); once the line is deleted the next read is answered 200 with the day's board, kept, the same as the first.
Method AssertAFailedDayAndAFailedBoard()
{
    If '..Advance(.tReady) Return
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'failed', Message = ? WHERE Run = ? AND Day = 1", ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#FAILEDTEXT), tRun)
    Do $$$AssertEquals(tRS.%ROWCOUNT, tReady.scenes.%Size(), "every scene of day 1 is set failed")
    Do ..Read(.tFailed)
    Do $$$AssertEquals(tFailed.game.day _ "|" _ tFailed.game.phase, "1|outcome", "the day of failed scenes is an outcome")
    If '$$$AssertTrue($IsObject(tFailed.board), "a day whose scenes all failed is settled and has its board") Return
    For tSlot = "today", "sales", "stock", "fees", "purchases" {
        Do $$$AssertEquals(..Slot(tFailed.board.figures, tSlot).value _ "|" _ ..Slot(tFailed.board.figures, tSlot).text, "0|$0.00", "with nothing written " _ tSlot _ " is $0.00")
    }
    Set tScore = ..Slot(tFailed.board.figures, "score")
    Do $$$AssertEquals(tScore.value _ "|" _ tScore.text, ..#START _ "|100,000", "and the score is the starting score")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board WHERE Run = ? AND Day = ?", tRun, 1), 1, "the board of the failed day is kept")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.Board WHERE Run = ? AND Day = ?", tRun, 1)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the board is deleted")
    Set tUid = "OCR-" _ tRun _ "-D1-unlabeled-L1"
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).InsertLedger(tUid, tRun, 1, tFailed.game.date, tReady.scenes.%Get(0).id, "unlabeled", "unlabeled", "unlabeled", 1, "", "{}"), "a ledger line of an account the board has no label for is written")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes(), "the cubes are synchronized")
    Set tStatus = ..Get("/state", .tBody)
    Do $$$AssertEquals(tStatus _ "|" _ $Select($IsObject(tBody): tBody.%GetTypeOf("board"), 1: ""), "200|null", "the first read after the failure is answered 200 with no board")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board WHERE Run = ? AND Day = ?", tRun, 1), 0, "and no board is kept")
    Do $$$AssertEquals(##class(OcuRush.Store.BoardFailure).Count(tRun, 1), 1, "one failure is counted for the run and day")
    Set tRows = ..LogRows("OcuRush.Engine.Board:Close")
    Do $$$AssertEquals(..RowCodes(tRows), "1 row(s): failure:board-not-made", "and the engine log holds one board-not-made row of it")
    Do $$$AssertEquals(..RowCodes(..LogRows("", "server-error")), "0 row(s)", "and no server-error row")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("rushledgers", tUid, {"run": (tRun)}), "the line is deleted")
    Do ..Read(.tRetry)
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board WHERE Run = ? AND Day = ?", tRun, 1), 1, "the next read keeps the board")
    Do $$$AssertEquals($Select($IsObject(tRetry.board): tRetry.board.%ToJSON(), 1: ""), tFailed.board.%ToJSON(), "and it is the board of the day as it was")
    Do $$$AssertEquals(..RowCodes(..LogRows("OcuRush.Engine.Board:Close")), "1 row(s): failure:board-not-made", "the engine log still holds the one row")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).ClearWork(), "the processes of the scenes set failed no longer wait, so the clean-up waits on nothing")
}

}
