/// Pins the bound on the day's board (Story 4.0, R-1, AD-5) with real HTTP as the unprivileged web user on an installed instance whose active season is <b>fixture-3day</b>, in recorded weather
/// mode: when a ledger line of an account the board has no label for makes every attempt to make the board fail, each of the first three reads of the state is answered 200 with <b>board</b> null
/// and tries once (the failure is counted after each read: 1, 2 and 3), a fourth and a fifth try nothing (no cube build and no read of the ledger KPI), the engine log holds exactly one <b>board-not-made</b> row and no
/// <b>server-error</b> row, and the day can still be advanced; once the line is gone and the next day is settled, that day has its board. The test plays real days, so it runs only on a throwaway stack.
Class OcuRush.Test.BoardBound Extends OcuRush.Test.SupplierSceneCase
{

/// The path of the ledger KPI's values.
Parameter LEDGER = "/api/SC/scbi/v1/kpi/values/OcuRushLedger";

/// The call log's count of reads of the ledger KPI (any query).
ClassMethod LedgerCalls() As %Integer
{
    Return ..Count("SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Path %STARTSWITH ?", ..#LEDGER)
}

/// The id of the latest build of the ledger cube.
ClassMethod LedgerBuild() As %String
{
    Return ##class(OcuRush.Product.Cubes).LatestCubeBuild("OcuRushLedgerCube", "build").id
}

/// Sets every scene of day <var>day</var> of the current run <b>failed</b> by SQL, so that the day counts as settled. Returns the number of scenes.
ClassMethod SettleDay(day As %Integer) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'failed', Message = ? WHERE Run = ? AND Day = ?", ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#FAILEDTEXT), ##class(OcuRush.Engine.Reset).Run(), day)
    Return tRS.%ROWCOUNT
}

/// AC 1: with day 1 advanced over HTTP, its scenes settled and a ledger line of the run with an account the board has no label for, five reads of the state are each answered 200 in the phase
/// <b>outcome</b> with <b>board</b> null; the store counts 3 failures for the run and day; the ledger cube's latest build and the call log's reads of the ledger KPI are the same after the fifth read as
/// after the third; the engine log holds one row of the source <b>OcuRush.Engine.Board:Close</b> (a <b>failure</b> of the code <b>board-not-made</b>) and no <b>server-error</b> row; the advance is answered 200 at day 2; and, with the line
/// deleted and day 2 settled, the state holds day 2's board. It ends with a new game at the starting state.
Method TestARepeatingBoardFailureEndsWithNoBoardAndTheDayPlaysOn()
{
    If '..Advance(.tReady) Return
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertEquals(..SettleDay(1), tReady.scenes.%Size(), "every scene of day 1 is settled")
    Set tUid = "OCR-" _ tRun _ "-D1-unlabeled-L1"
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).InsertLedger(tUid, tRun, 1, tReady.game.date, tReady.scenes.%Get(0).id, "unlabeled", "unlabeled", "unlabeled", 1, "", "{}"), "a ledger line of an account the board has no label for is written")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes(), "the cubes are synchronized")
    For i = 1:1:5 {
        Set tStatus = ..Get("/state", .tState)
        Do $$$AssertEquals(tStatus _ "|" _ tState.game.phase _ "|" _ tState.%GetTypeOf("board"), "200|outcome|null", "read " _ i _ " is answered 200 in the phase outcome with no board")
        Do $$$AssertEquals(##class(OcuRush.Store.BoardFailure).Count(tRun, 1), $Select(i < 3: i, 1: 3), "after read " _ i _ " the failures counted are one for each read, up to three")
        If i = 3 {
            Set tBuild = ..LedgerBuild(), tCalls = ..LedgerCalls()
            Do $$$AssertTrue((tBuild '= "") && (tCalls > 0), "the tries of reads 1 to 3 built the ledger cube and read the ledger KPI")
        }
    }
    Do $$$AssertEquals(##class(OcuRush.Store.BoardFailure).Count(tRun, 1), 3, "and three after the fifth: the bound stopped the tries")
    Do $$$AssertEquals(..LedgerBuild(), tBuild, "the fourth and fifth reads built no cube")
    Do $$$AssertEquals(..LedgerCalls(), tCalls, "and read no ledger KPI")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board"), 0, "no board is kept")
    Set tRows = ..LogRows("OcuRush.Engine.Board:Close")
    Do $$$AssertEquals(..RowCodes(tRows), "1 row(s): failure:board-not-made", "the engine log holds one board-not-made row")
    Do $$$AssertEquals(tRows.%Get(0).run _ "|" _ tRows.%Get(0).day, tRun _ "|1", "of the run and day 1")
    Do $$$AssertEquals(..RowCodes(..LogRows("", "server-error")), "0 row(s)", "and no server-error row")
    If '..Advance(.tDay2) Return
    Do $$$AssertEquals(tDay2.game.day, 2, "the day can be advanced: the game is at day 2")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("rushledgers", tUid, {"run": (tRun)}), "the line is deleted")
    Do $$$AssertEquals(..SettleDay(2), tDay2.scenes.%Size(), "every scene of day 2 is settled")
    Do ..Read(.tAfter)
    Do $$$AssertEquals(tAfter.game.day _ "|" _ $Select($IsObject(tAfter.board): tAfter.board.day, 1: ""), "2|2", "the state holds day 2's board")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board WHERE Run = ? AND Day = 2", tRun), 1, "and the store keeps it")
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.BoardFailure"), 0, "and the new game clears the failures")
    Do $$$AssertEquals(..Unclean(), "", "the start is the starting state")
}

}
