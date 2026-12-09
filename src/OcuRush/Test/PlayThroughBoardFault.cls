/// Pins the two faults of the play-through that concern the day's board and the season's result (Story 3.4b, QA; AD-7), on an installed instance whose active season is <b>fixture-3day</b>, each made to happen for
/// real by <class>OcuRush.Test.PlayThroughBoardDouble</class>: a day whose state read shows no board is the fault "Day 1 ended with no board.", and a last day whose state shows no result is the fault "The
/// season did not end at seasonEnd with a result."; <b>Run</b> ends <b>fail</b> with that fault first after that one game, writes no report, and leaves the game at day 0 with the starting fingerprint. It resets and
/// plays, so it runs only on a throwaway stack.
Class OcuRush.Test.PlayThroughBoardFault Extends OcuRush.Test.GameCase
{

/// The double that makes the faults.
Parameter DOUBLE = "OcuRush.Test.PlayThroughBoardDouble";

/// Turns the double's mode off, with the other switches, before and after each test.
ClassMethod ClearSwitches()
{
    Do $ClassMethod(..#DOUBLE, "SetMode", "")
    Do ##super()
}

/// Makes the fault <var>mode</var> happen in a run on a scratch content folder and checks it: <b>Run</b> is an error, its report says <b>fail</b>, it played one game, its first fault is exactly <var>text</var>, no report
/// file was written, and the game is at day 0 with the starting fingerprint.
Method CheckFault(mode As %String, text As %String)
{
    Do $ClassMethod(..#DOUBLE, "SetMode", mode)
    Set tDir = ..ContentCopy()
    Set tSC = $ClassMethod(..#DOUBLE, "Run", ..#SEASON, .tReport, tDir)
    Do $$$AssertStatusNotOK(tSC, mode _ ": the run is an error")
    If '$$$AssertTrue($IsObject($Get(tReport)), mode _ ": the run has a report") Return
    Do $$$AssertEquals(tReport.result _ "|" _ tReport.games, "fail|1", mode _ ": the report says fail after the game that found the fault")
    Do $$$AssertTrue(tReport.faults.%Size() > 0, mode _ ": the report holds a fault")
    If tReport.faults.%Size() > 0 {
        Do $$$AssertEquals(tReport.faults.%Get(0), text, mode _ ": the first fault is the ruled text")
    }
    Do $$$AssertNotTrue(##class(%File).Exists(tDir _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE), mode _ ": no report was written")
    Do $$$AssertEquals(..Unclean(), "", mode _ ": the run left the game at day 0 with the starting fingerprint")
}

/// A day 1 whose state read shows no board (its board deleted and its scenes no longer settled) is the fault "Day 1 ended with no board.".
Method TestADayWithNoBoardIsAFault()
{
    Do ..CheckFault("no-board", "Day 1 ended with no board.")
}

/// A last day whose state shows no result is the fault "The season did not end at seasonEnd with a result.".
Method TestASeasonWithNoResultIsAFault()
{
    Do ..CheckFault("no-result", "The season did not end at seasonEnd with a result.")
}

/// A last day whose board is not kept yet when the double runs (its board deleted, as when the engine has not kept it) is the same fault: the double reads the state until the board is kept, then clears
/// the result, and the run ends <b>fail</b> after one game, never <b>fail</b> after two (DW-171).
Method TestANoResultSeasonWhoseBoardIsNotKeptYetIsAFault()
{
    Do ..CheckFault("no-result-unkept", "The season did not end at seasonEnd with a result.")
}

}
