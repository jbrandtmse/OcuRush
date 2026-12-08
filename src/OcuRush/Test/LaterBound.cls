/// Pins the bound on a later effect that keeps failing (Story 4.0, R-2; AD-2, AD-3, AD-5) with real HTTP as the unprivileged web user on an installed instance whose active season is
/// <b>fixture-3day</b>, in recorded weather mode. The fixture's <b>whole-lot-keep</b> schedules one consequence for day 2. When the work on that row fails in the advance that reaches its day
/// (an overnight line that fills past the bound, or a ledger line the row would write that already exists), the advance is answered 500 and counts the failure for the row, and at two failures the row is <b>failed</b>,
/// one <b>later-not-applied</b> row is logged and the next advance goes on without it. A count for another run, or while a reset is under way, changes nothing. Each test plays real days, so it runs only on a throwaway stack.
Class OcuRush.Test.LaterBound Extends OcuRush.Test.SupplierSceneCase
{

/// The index of the fixture's <b>whole-lot-keep</b>, the option that writes half of the lot off the next day.
Parameter KEEP = 2;

/// The first consequence row of run <var>run</var> as <b>id|status|errors</b>, "" when there is none. Reads by SQL.
ClassMethod Row(run As %Integer) As %String
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT TOP 1 ID, Status, Errors FROM OcuRush_Store.Consequence WHERE Run = ? ORDER BY ID", run)
    Return $Select(tRS.%Next(): tRS.%GetData(1) _ "|" _ tRS.%GetData(2) _ "|" _ tRS.%GetData(3), 1: "")
}

/// Plays day 1 of a new game, chooses <b>whole-lot-keep</b> in the expiry scene and the first option elsewhere, and returns the state in <var>state</var>, the expiry scene's id in
/// <var>sceneId</var> and the consequence row's id in <var>id</var>. Returns 1 when the day was played and one consequence is <b>scheduled</b> for day 2.
Method PlayKeep(Output state, Output sceneId As %String, Output id As %String) As %Boolean
{
    If '..Advance(.state) Return 0
    Set sceneId = ..SceneOf(state, "expiry").id
    If '..ChooseDay(state, 0, "", ..#KEEP, 0) Return 0
    Set tRow = ..Row(##class(OcuRush.Engine.Reset).Run())
    Set id = $Piece(tRow, "|", 1)
    Return $$$AssertEquals($Piece(tRow, "|", 2, 3), "scheduled|0", "one consequence is scheduled for day 2, with no error")
}

/// AC 4: with the consequence's effect changed by SQL so that its overnight line fills past 512 characters, the first advance is answered 500 <b>server-error</b> with the game still at day 1 and the row's
/// <b>Errors</b> at 1; the second is answered 500, the row is <b>failed</b> with <b>Errors</b> 2 and exactly one <b>later-not-applied</b> row names the run, day 2 and the scene (each failed advance
/// has its own <b>server-error</b> row); the third is answered 200 at day 2 and the state's <b>overnight.consequences</b> holds no entry for the scene; a new game returns the starting state.
Method TestALaterEffectThatKeepsFailingIsMarkedFailedAndTheDayGoesOn()
{
    If '..PlayKeep(.tOne, .tScene, .tId) Return
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tLong = $Translate($Justify("", 600), " ", "x")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Consequence SET Effect = ? WHERE Run = ?", {"verb": "write-off-lot", "share": 50, "after": 1, "overnight": (tLong)}.%ToJSON(), tRun)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the row's effect holds an overnight line that fills past the bound")
    Do $$$AssertEquals(..Post("/day/advance", .tFirst), 500, "the first advance is answered 500")
    Do $$$AssertEquals(tFirst.error.code, "server-error", "with the code server-error")
    Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Day, 1, "the game is still at day 1")
    Do $$$AssertEquals(..Row(tRun), tId _ "|scheduled|1", "the row is counted once and still scheduled")
    Do $$$AssertEquals(..RowCodes(..LogRows("OcuRush.Engine.Later:CountError")), "0 row(s)", "and no later-not-applied row is written yet")
    Do $$$AssertEquals(..Post("/day/advance", .tSecond), 500, "the second advance is answered 500")
    Do $$$AssertEquals(tSecond.error.code, "server-error", "with the code server-error")
    Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Day, 1, "the game is still at day 1")
    Do $$$AssertEquals(..Row(tRun), tId _ "|failed|2", "the row is failed with 2 errors")
    Set tRows = ..LogRows("OcuRush.Engine.Later:CountError")
    Do $$$AssertEquals(..RowCodes(tRows), "1 row(s): failure:later-not-applied", "exactly one later-not-applied row is written")
    Do $$$AssertEquals(tRows.%Get(0).run _ "|" _ tRows.%Get(0).day _ "|" _ tRows.%Get(0).subject, tRun _ "|2|" _ tScene, "and it names the run, day 2 and the scene")
    Do $$$AssertEquals(..RowCodes(..LogRows("", "server-error")), "2 row(s): failure:server-error,failure:server-error", "each failed advance has its server-error row")
    If '..Advance(.tTwo) Return
    Do $$$AssertEquals(tTwo.game.day, 2, "the third advance goes on: the game is at day 2")
    Set tListed = 0, tIter = tTwo.overnight.consequences.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If tEntry.scene = tScene Set tListed = tListed + 1
    }
    Do $$$AssertEquals(tListed, 0, "the failed consequence is not listed in overnight")
    Do $$$AssertEquals(..Row(tRun), tId _ "|failed|2", "and the row stays failed")
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200")
    Do $$$AssertEquals(..Unclean(), "", "the start is the starting state")
}

/// AC 4: with a ledger line already in the product under the uid the consequence would write, the advance reaches phase 1, which fails and rolls back, and the row's <b>Errors</b> rises to 1 after the rollback
/// (the game stays at day 1 and the row <b>scheduled</b>). <method>OcuRush.Engine.Later.CountError</method> under another run's number (the engine's run check), <method>OcuRush.Store.Consequence.CountError</method> under it (the store's statement matches no row of that run), and a count while a reset is under way change nothing, and
/// for the row's own run it adds 1 and, at the bound, marks the row <b>failed</b>.
Method TestAnApplyErrorIsCountedForItsRowAndAStaleCountIsNot()
{
    If '..PlayKeep(.tOne, .tScene, .tId) Return
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ##class(OcuRush.Engine.Later).Uid(tScene, 1, 1)
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).InsertLedger(tUid, tRun, 2, "2026-12-15", tScene, "whole-lot-keep", "write-off-lot", "stock", -1, -1, "{}"), "the ledger line the consequence would write already exists")
    Do $$$AssertEquals(..Post("/day/advance", .tFirst), 500, "the advance is answered 500")
    Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Day, 1, "the game is still at day 1: phase 1 rolled back")
    Do $$$AssertEquals(..Row(tRun), tId _ "|scheduled|1", "the row's error is counted after the rollback")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Later).CountError(tId, tRun + 1, "another run"), "a count under the run number of another run is OK")
    Do $$$AssertEquals(..Row(tRun), tId _ "|scheduled|1", "and the row is unchanged: the engine counts only for the current run")
    Do $$$AssertStatusOK(##class(OcuRush.Store.Consequence).CountError(tId, tRun + 1, ##class(OcuRush.Engine.Later).#LATERATTEMPTS, .tStaleFailed), "the store's count under another run's number is OK")
    Do $$$AssertEquals(..Row(tRun) _ "|" _ tStaleFailed, tId _ "|scheduled|1|", "and changes nothing either: the store's statement matches no row of that run")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is marked resetting")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Later).CountError(tId, tRun, "during a reset"), "a count during a reset is OK")
    Do $$$AssertEquals(..Row(tRun), tId _ "|scheduled|1", "and changes nothing")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'open'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is open again")
    Do $$$AssertEquals(..RowCodes(..LogRows("OcuRush.Engine.Later:CountError")), "0 row(s)", "no later-not-applied row is written so far")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Later).CountError(tId, tRun, "the run's own count"), "a count for the row's own run is OK")
    Do $$$AssertEquals(..Row(tRun), tId _ "|failed|2", "and at the bound marks the row failed")
    Do $$$AssertEquals(..RowCodes(..LogRows("OcuRush.Engine.Later:CountError")), "1 row(s): failure:later-not-applied", "with one later-not-applied row")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Later).CountError(tId, tRun, "a failed row"), "a count for a row already failed is OK")
    Do $$$AssertEquals(..Row(tRun), tId _ "|failed|2", "and changes nothing")
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200")
    Do $$$AssertEquals(..Unclean(), "", "the start is the starting state")
}

}
