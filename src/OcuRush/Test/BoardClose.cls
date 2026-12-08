/// Pins the guards of <method>OcuRush.Engine.Board.Close</method> and the store <class>OcuRush.Store.Board</class> (Story 3.4b, QA; AD-5, AD-8) on an installed instance whose active season is <b>fixture-3day</b>, in
/// the test's own process: <b>Close</b> keeps nothing at day 0, while a scene of the day is <b>ready</b> and while the game is <b>resetting</b>, makes the day's board once the scenes read <b>applied</b> and the game is
/// <b>open</b> (and for a day with no scene), and makes nothing a second time (no new read of the ledger KPI); the store keeps one row for each run and day, answers <b>Has</b> and <b>Read</b> for that run and day alone, refuses a second row for
/// the same run and day and a board over its limit without keeping either. Story 4.0 (QA) adds the two guards of <b>Close</b> its run check did not reach: a reset that began while the board was made (<b>resetting</b> refusal), and an error of counting the failure itself (returned); the review adds a keep of <b>Close</b> that is refused (counted as a failure, OK). Each test starts from a reset game and the reset clears what it kept. It resets, so it runs only on a throwaway stack.
Class OcuRush.Test.BoardClose Extends OcuRush.Test.ApiCase
{

/// The path of the ledger KPI's values.
Parameter LEDGER = "/api/SC/scbi/v1/kpi/values/OcuRushLedger";

/// The call log's count of reads of the ledger KPI (any query).
ClassMethod LedgerCalls() As %Integer
{
    Return ..Count("SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Path %STARTSWITH ?", ..#LEDGER)
}

/// <b>Close</b> at day 0 makes no board; after day 1 is advanced over HTTP it makes none while the day's scenes are <b>ready</b>; with the scenes set <b>applied</b> by SQL it makes none while the game's status is
/// <b>resetting</b>; with the game <b>open</b> again it makes the board of day 1 (nine figures, the day and its date) and no result; and a second call keeps the same row and reads the ledger KPI no more
/// (the board is made once); with the board and the day's scene rows deleted, a close keeps the board again (a day with no scene counts as settled). Every call answers OK.
Method TestACloseMakesTheBoardOnlyForAnOpenSettledDayAndOnlyOnce()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Board).Close(), "a close at day 0 is OK")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board"), 0, "and makes no board")
    Do ..ReadyScene(.tReady)
    Do $$$AssertEquals(tReady.scenes.%Size(), 2, "day 1 holds its two scenes, ready")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Board).Close(), "a close while the scenes are ready is OK")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board"), 0, "and makes no board")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'applied' WHERE Run = ? AND Day = 1", tRun)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 2, "both scenes of day 1 are set applied")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is marked resetting")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Board).Close(), "a close while the game is resetting is OK")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board"), 0, "and makes no board")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'open'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is open again")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Board).Close(), "a close of the settled day is OK")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board WHERE Run = ? AND Day = ?", tRun, 1), 1, "and keeps the board of day 1")
    Do ##class(OcuRush.Store.Board).Read(tRun, 1, .tBoard, .tResult)
    Do $$$AssertEquals($Select($IsObject(tBoard): tBoard.day _ "|" _ tBoard.date _ "|" _ tBoard.figures.%Size(), 1: ""), "1|2026-12-14|9", "it is day 1's, with its date and nine figures")
    Do $$$AssertEquals($IsObject(tResult), 0, "and holds no result before the season's last day")
    Set tCalls = ..LedgerCalls()
    Do $$$AssertTrue(tCalls > 0, "making it read the ledger KPI")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Board).Close(), "a second close is OK")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board"), 1, "and keeps no second row")
    Do $$$AssertEquals(..LedgerCalls(), tCalls, "and reads the ledger KPI no more")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.Board WHERE Run = ?", tRun)
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.Scene WHERE Run = ? AND Day = 1", tRun)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 2, "with the board deleted, the scene rows of day 1 are deleted")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Board).Close(), "a close of a day with no scene is OK")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board WHERE Run = ? AND Day = ?", tRun, 1), 1, "and keeps its board: a day with no scene counts as settled")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).ClearWork(), "the work of the scenes set applied by SQL is cleared")
}

/// AC 2: with day 1 settled, a close through <class>OcuRush.Test.BoardRunDouble</class>, whose reads end with a new game, keeps no board for either run and counts no failure, returns OK, and
/// writes one <b>refusal</b> row of the source <b>OcuRush.Engine.Board:Close</b> and the code <b>stale-run</b> that names the old run. It ends with the new game's start.
Method TestACloseKeepsNothingWhenTheRunChangedBeforeItsKeep()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ..ReadyScene(.tReady)
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'applied' WHERE Run = ? AND Day = 1", tRun)
    Do $$$AssertEquals(tRS.%ROWCOUNT, tReady.scenes.%Size(), "every scene of day 1 is set applied")
    Do $$$AssertStatusOK(##class(OcuRush.Test.BoardRunDouble).Close(), "a close during which the game moved on is OK")
    Do $$$AssertTrue(##class(OcuRush.Engine.Reset).Run() > tRun, "the double started a new game")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board"), 0, "no board is kept for either run")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.BoardFailure"), 0, "and no failure is counted")
    Set tRows = ..LogRows("OcuRush.Engine.Board:Close")
    Do $$$AssertEquals(..RowCodes(tRows), "1 row(s): refusal:stale-run", "one stale-run refusal is logged")
    Do $$$AssertEquals(tRows.%Get(0).run _ "|" _ tRows.%Get(0).day, tRun _ "|1", "and it names the old run and day 1")
    Do $$$AssertEquals(..Unclean(), "", "the new game is the starting state")
}

/// DW-162 (Story 4.0, QA): with day 1 settled, a close through <class>OcuRush.Test.BoardFaultDouble</class> in the mode <b>reset</b>, whose reads end with the game marked <b>resetting</b> (a reset began while the
/// board was made, the run unchanged), keeps no board, counts no failure, returns OK, and writes one <b>refusal</b> row of the source <b>OcuRush.Engine.Board:Close</b> and the code <b>resetting</b> that names the run and day 1.
/// The game is marked <b>open</b> again at the end.
Method TestACloseKeepsNothingWhenAResetBeganBeforeItsKeep()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ..ReadyScene(.tReady)
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'applied' WHERE Run = ? AND Day = 1", tRun)
    Do $$$AssertEquals(tRS.%ROWCOUNT, tReady.scenes.%Size(), "every scene of day 1 is set applied")
    Do $$$AssertStatusOK(##class(OcuRush.Test.BoardFaultDouble).CloseWith("reset"), "a close during which a reset began is OK")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run() _ "|" _ ##class(OcuRush.Engine.Reset).InProgress(), tRun _ "|1", "the run is the same and the game is marked resetting")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board"), 0, "no board is kept")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.BoardFailure"), 0, "and no failure is counted")
    Set tRows = ..LogRows("OcuRush.Engine.Board:Close")
    Do $$$AssertEquals(..RowCodes(tRows), "1 row(s): refusal:resetting", "one resetting refusal is logged")
    Do $$$AssertEquals(tRows.%Get(0).run _ "|" _ tRows.%Get(0).day, tRun _ "|1", "and it names the run and day 1")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'open'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is open again")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).ClearWork(), "the work of the scenes set applied by SQL is cleared")
}

/// DW-162 (Story 4.0, QA): with day 1 settled and the reads of its board failing (<class>OcuRush.Test.BoardFaultDouble</class>, mode <b>fail</b>), when counting the failure itself fails
/// (an entry of the unique index <b>RunDayIdx</b> that points at no row, so the count's update meets nothing and its insert is refused as a duplicate), <b>Close</b> returns the error of the count, keeps no
/// board, leaves no failure row, and writes no <b>board-not-made</b> row. The test checks that the run has no index entry before it makes its own, and removes exactly that entry right after the close,
/// also when the close throws.
Method TestACloseReturnsTheErrorOfCountingAFailure()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ..ReadyScene(.tReady)
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'applied' WHERE Run = ? AND Day = 1", tRun)
    Do $$$AssertEquals(tRS.%ROWCOUNT, tReady.scenes.%Size(), "every scene of day 1 is set applied")
    Do $$$AssertEquals($Data(^OcuRush.Store.BoardFailureI("RunDayIdx", tRun)), 0, "the run has no failure index entry before the test makes one")
    Set ^OcuRush.Store.BoardFailureI("RunDayIdx", tRun, 1, 9999999) = ""
    Try {
        Set tSC = ##class(OcuRush.Test.BoardFaultDouble).CloseWith("fail")
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Kill ^OcuRush.Store.BoardFailureI("RunDayIdx", tRun, 1, 9999999)
    Do $$$AssertEquals($Data(^OcuRush.Store.BoardFailureI("RunDayIdx", tRun)), 0, "and the run has none after it: the entry the test made is gone and no other was made")
    Do $$$AssertStatusNotOK(tSC, "a close whose failure cannot be counted returns an error")
    Set tText = $System.Status.GetErrorText(tSC)
    Do $$$AssertTrue(($Find(tText, "Counting the board failure of day 1") > 0) && ($Find(tText, "SQLCODE -119") > 0), "and it is the error of the count, whose insert was refused as a duplicate, not the failed reads")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board"), 0, "no board is kept")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.BoardFailure"), 0, "and no failure row is made")
    Do $$$AssertEquals(..RowCodes(..LogRows("OcuRush.Engine.Board:Close")), "0 row(s)", "and no board-not-made row is written")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).ClearWork(), "the work of the scenes set applied by SQL is cleared")
}

/// R-1 (Story 4.0, review): with day 1 settled and a board of the run and day 1 kept while the board was made (<class>OcuRush.Test.BoardFaultDouble</class>, mode <b>keep</b>), the keep of
/// <b>Close</b> is refused as a second board of the run and day, and <b>Close</b> treats that as a failure to keep the board: it returns OK, counts one failure for the run and day 1, writes one
/// <b>board-not-made</b> row, and the store holds only the board the double kept.
Method TestACloseCountsABoardItCouldNotKeep()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ..ReadyScene(.tReady)
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'applied' WHERE Run = ? AND Day = 1", tRun)
    Do $$$AssertEquals(tRS.%ROWCOUNT, tReady.scenes.%Size(), "every scene of day 1 is set applied")
    Do $$$AssertStatusOK(##class(OcuRush.Test.BoardFaultDouble).CloseWith("keep"), "a close whose keep is refused is OK")
    Do $$$AssertEquals(##class(OcuRush.Store.BoardFailure).Count(tRun, 1), 1, "and counts one failure for the run and day 1")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Board WHERE Run = ? AND Day = 1", tRun), 1, "the store holds the one board the double kept")
    Do $$$AssertEquals(..RowCodes(..LogRows("OcuRush.Engine.Board:Close")), "1 row(s): failure:board-not-made", "and one board-not-made row is written")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).ClearWork(), "the work of the scenes set applied by SQL is cleared")
}

/// The store keeps the board and the result of a run and a day, as the JSON it was given: <b>Has</b> and <b>Read</b> answer for that run and day alone (another day and another run have none, and read "" and ""), a day
/// with no result reads "" for it, a second board of the same run and day is refused and the first stays as it was, and a board or a result over 32,000 characters is refused and nothing is kept.
Method TestTheStoreKeepsOneBoardForEachRunAndDay()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tBoard = {"day": 1, "date": "2026-12-14", "figures": [{"slot": "today"}]}, tResult = {"season": "fixture-3day", "lines": [], "figures": []}
    Do $$$AssertEquals(##class(OcuRush.Store.Board).Has(tRun, 1), 0, "no board before one is kept")
    Do ##class(OcuRush.Store.Board).Keep(tRun, 1, tBoard, "")
    Do ##class(OcuRush.Store.Board).Keep(tRun, 3, tBoard, tResult)
    Do $$$AssertEquals(##class(OcuRush.Store.Board).Has(tRun, 1) _ "|" _ ##class(OcuRush.Store.Board).Has(tRun, 3), "1|1", "both kept days have a board")
    Do $$$AssertEquals(##class(OcuRush.Store.Board).Has(tRun, 2) _ "|" _ ##class(OcuRush.Store.Board).Has(tRun + 1, 1), "0|0", "another day and another run have none")
    Do ##class(OcuRush.Store.Board).Read(tRun, 1, .tGot, .tGotResult)
    Do $$$AssertEquals(tGot.%ToJSON() _ "|" _ $Select($IsObject(tGotResult): "object", 1: "'" _ tGotResult _ "'"), tBoard.%ToJSON() _ "|''", "the first day reads its board and no result")
    Do ##class(OcuRush.Store.Board).Read(tRun, 3, .tGot, .tGotResult)
    Do $$$AssertEquals(tGot.%ToJSON() _ "|" _ tGotResult.%ToJSON(), tBoard.%ToJSON() _ "|" _ tResult.%ToJSON(), "the third day reads its board and its result")
    Do ##class(OcuRush.Store.Board).Read(tRun, 2, .tGot, .tGotResult)
    Do $$$AssertEquals($IsObject(tGot) _ "|" _ $IsObject(tGotResult), "0|0", "a day with no board reads none")
    Do ##class(OcuRush.Store.Board).Read(tRun + 1, 1, .tGot, .tGotResult)
    Do $$$AssertEquals($IsObject(tGot) _ "|" _ $IsObject(tGotResult), "0|0", "and so does another run")
    Set tSC = $$$OK
    Try {
        Do ##class(OcuRush.Store.Board).Keep(tRun, 1, {"day": 1, "date": "2026-12-14", "figures": []}, "")
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do $$$AssertStatusNotOK(tSC, "a second board of the same run and day is refused")
    Do ##class(OcuRush.Store.Board).Read(tRun, 1, .tGot)
    Do $$$AssertEquals(tGot.%ToJSON(), tBoard.%ToJSON(), "and the first stays as it was")
    Set tSC = $$$OK
    Try {
        Do ##class(OcuRush.Store.Board).Keep(tRun, 2, {"day": 2, "date": "2026-12-15", "figures": [{"text": ($Justify("x", 32001))}]}, "")
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do $$$AssertStatusNotOK(tSC, "a board over 32,000 characters is refused")
    Set tSC = $$$OK
    Try {
        Do ##class(OcuRush.Store.Board).Keep(tRun, 2, tBoard, {"season": "x", "lines": [{"text": ($Justify("x", 32001))}], "figures": []})
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do $$$AssertStatusNotOK(tSC, "and so is a result over 32,000 characters")
    Do $$$AssertEquals(##class(OcuRush.Store.Board).Has(tRun, 2) _ "|" _ ..Count("SELECT COUNT(*) FROM OcuRush_Store.Board"), "0|2", "nothing was kept for day 2")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.Board WHERE Run = ?", tRun)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 2, "the two kept rows are removed")
}

}
