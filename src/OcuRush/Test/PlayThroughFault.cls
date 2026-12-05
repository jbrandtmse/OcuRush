/// Pins the fault paths inside <method>OcuRush.Engine.PlayThrough.Game</method> (AD-7, DW-98) on an installed instance whose active season is
/// <b>fixture-3day</b>: for each fault, made to happen for real by <class>OcuRush.Test.PlayThroughGameDouble</class>, <b>Game</b> returns an
/// error that names the fault and keeps it in the record, and <b>Run</b> ends <b>fail</b> with that fault first after that one game (the
/// double keeps the engine's limit of games, so the run stops because of the fault), writes no report, and leaves the game at day 0 with the
/// starting fingerprint. The faults are a refused advance, a refused choice, a scene that is failed or not ready, a decision that fails, a
/// decision that is not applied within its wait, a product confirmation that ends <b>actionError</b> and a decision that still awaits the
/// product when the game ends. It resets and plays, so it runs only on a throwaway stack.
Class OcuRush.Test.PlayThroughFault Extends OcuRush.Test.GameCase
{

/// The double that makes the faults.
Parameter DOUBLE = "OcuRush.Test.PlayThroughGameDouble";

/// Turns the double's mode off, with the other switches, before and after each test.
ClassMethod ClearSwitches()
{
    Do $ClassMethod(..#DOUBLE, "SetMode", "")
    Do ##super()
}

/// Makes the fault <var>mode</var> happen, through the double <var>double</var> (the class's own when "", whose mode it is), in a game and in
/// a run and checks both: <b>Game</b> is an error whose text and record's
/// <b>fault</b> hold <var>text</var>; after a new game, <b>Run</b> on a scratch content folder is an error, its report says <b>fail</b>,
/// its first fault holds <var>text</var>, it played one game, no report file was written, and the game is at day 0 with the starting fingerprint.
Method CheckFault(mode As %String, text As %String, double As %String = "")
{
    If double = "" Set double = ..#DOUBLE
    Set tLabel = $Select(mode = "": $Piece(double, ".", *), 1: mode)
    Do $ClassMethod(..#DOUBLE, "SetMode", mode)
    Set tCoverage = {}
    Set tSC = $ClassMethod(double, "Game", .tCoverage, .tRecord)
    Do $$$AssertStatusNotOK(tSC, tLabel _ ": the game is an error")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ text, tLabel _ ": the error names the fault: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertTrue($IsObject($Get(tRecord)) && (tRecord.fault [ text), tLabel _ ": the record keeps the fault: " _ $Select($IsObject($Get(tRecord)): tRecord.fault, 1: "no record"))
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Turn).NewGame(), tLabel _ ": a new game follows")
    Do $$$AssertEquals(..Unclean(), "", tLabel _ ": the game is at day 0 with the starting fingerprint")
    Set tDir = ..ContentCopy()
    Set tSC = $ClassMethod(double, "Run", ..#SEASON, .tReport, tDir)
    Do $$$AssertStatusNotOK(tSC, tLabel _ ": the run is an error")
    Do $$$AssertEquals(tReport.result, "fail", tLabel _ ": the report says fail")
    Do $$$AssertEquals(tReport.games, 1, tLabel _ ": the run stopped after the game that found the fault")
    Do $$$AssertTrue(tReport.faults.%Get(0) [ text, tLabel _ ": the first fault of the report names it: " _ tReport.faults.%ToJSON())
    Do $$$AssertNotTrue(##class(%File).Exists(tDir _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE), tLabel _ ": no report was written")
    Do $$$AssertEquals(..Unclean(), "", tLabel _ ": the run left the game at day 0 with the starting fingerprint")
}

/// An advance the product refuses (the day is still in play) is a fault of the game.
Method TestARefusedAdvanceIsAFault()
{
    Do ..CheckFault("advance", "Turn.Advance to day 1 failed")
}

/// A choice the product refuses (an option the scene does not have) is a fault of the game.
Method TestARefusedChoiceIsAFault()
{
    Do ..CheckFault("choose", "Turn.Choose of the option no-such-option")
}

/// A scene whose state reads <b>failed</b> is a fault that says so.
Method TestAFailedSceneIsAFault()
{
    Do ..CheckFault("failed-scene", ") failed: a double says so")
}

/// A scene that is neither ready nor failed is a fault that names its status.
Method TestASceneThatIsNotReadyIsAFault()
{
    Do ..CheckFault("pending-scene", "is pending, not ready")
}

/// A decision that reads <b>failed</b> after the choice is a fault.
Method TestAFailedDecisionIsAFault()
{
    Do ..CheckFault("failed-decision", "failed: the choice was not carried out")
}

/// A decision the product's confirmation ended <b>actionError</b> is a fault, found after the days are played.
Method TestAnActionErrorConfirmationIsAFault()
{
    Do ..CheckFault("action-error", "ended actionError")
}

/// A decision that still awaits the product when the wait for quiet ends is a fault that counts it.
Method TestADecisionThatNeverQuietsIsAFault()
{
    Do ..CheckFault("quiet", "decision(s) still await the product")
}

/// A decision that does not read <b>applied</b> within its wait is a fault that says what it reads
/// (<class>OcuRush.Test.PlayThroughLateDouble</class> waits no time and its decisions read <b>pending</b>).
Method TestADecisionThatIsNeverAppliedIsAFault()
{
    Do ..CheckFault("", "was not applied within 0 s; it reads 'pending'", "OcuRush.Test.PlayThroughLateDouble")
}

}
