/// Pins the fault paths inside <method>OcuRush.Engine.PlayThrough.Game</method> (AD-7, DW-98) on an installed instance whose active season is
/// <b>fixture-3day</b>: for each fault, made to happen for real by <class>OcuRush.Test.PlayThroughGameDouble</class>, <b>Game</b> returns an
/// error that names the fault and keeps it in the record, and <b>Run</b> ends <b>fail</b> with that fault first after that one game (the
/// double keeps the engine's limit of games, so the run stops because of the fault), writes no report, and leaves the game at day 0 with the
/// starting fingerprint. The faults are a refused advance, a refused choice, a scene that is failed or not ready, a decision that fails, a
/// decision that is not applied within its wait, a product confirmation that ends <b>actionError</b> and a decision that still awaits the
/// product when the game ends and a day whose expiring part has no good lot left. A run that ends on a fault still plays in recorded weather mode and gives the stored mode back. It resets and plays, so it runs
/// only on a throwaway stack.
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

/// A run that ends on a fault still played in recorded weather mode and gives the mode back: with the stored mode <b>live</b> and an address that nothing listens at,
/// a run that stops at a refused choice has one reading, <b>recorded</b>, asked for <b>recorded</b>, with no fallback and no <b>weather-fallback</b> row in the engine log,
/// and <method>OcuRush.Engine.Weather.Mode</method> is the stored <b>live</b> afterwards. The settings are put back after the test.
Method TestAFaultedRunPlaysRecordedAndGivesTheModeBack()
{
    Do ..KeepWeather()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", ##class(OcuRush.Test.PlayThroughRun).#CLOSED, "40.2641,-76.7954"), "the stored mode is live, with an address nothing listens at")
    Do ##class(OcuRush.Test.PlayThroughWeatherDouble).Clear()
    Do $ClassMethod(..#DOUBLE, "SetMode", "choose")
    Set tSC = ##class(OcuRush.Test.PlayThroughWeatherFaultDouble).Run(..#SEASON, .tReport, ..ContentCopy())
    Do $$$AssertStatusNotOK(tSC, "the run ends on the fault")
    Do $$$AssertEquals(tReport.result _ "|" _ tReport.games, "fail|1", "it is a failed run of one game")
    Set tSeen = ##class(OcuRush.Test.PlayThroughWeatherDouble).Seen()
    Do $$$AssertEquals(tSeen.readings _ "|" _ tSeen.recorded _ "|" _ tSeen.requested _ "|" _ tSeen.fallbacks, "1|1|1|0", "the one reading of the game is recorded, asked for recorded, with no fallback")
    Do $$$AssertEquals(..LogRows("OcuRush.Engine.Weather:Take", "weather-fallback").%Size(), 0, "the engine log holds no weather-fallback row")
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).Mode() _ "|" _ ##class(OcuRush.Engine.Config).WeatherMode(), "live|live", "the mode is the stored live again")
    Do $$$AssertEquals(..Unclean(), "", "the run left the game at day 0 with the starting fingerprint")
}

/// An advance the product refuses (the day is still in play) is a fault of the game. A day whose wait advanced again (its probe counts a <b>reraised</b> above 0, made here by the
/// double) is no fault of the game but fails a run, the content gate: the report says <b>fail</b>, a fault names the day and the game, and no report is written.
Method TestARefusedAdvanceIsAFault()
{
    Do ..CheckFault("advance", "Turn.Advance to day 1 failed")
    Do $ClassMethod(..#DOUBLE, "SetMode", "reraised")
    Set tCoverage = {}
    Set tSC = $ClassMethod(..#DOUBLE, "Game", .tCoverage, .tRecord)
    Do $$$AssertStatusOK(tSC, "the same day is no fault of a game, which the warm-up plays: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(tRecord.fault, "", "the game's record keeps no fault")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Turn).NewGame(), "a new game follows")
    Set tDir = ..ContentCopy()
    Set tSC = $ClassMethod(..#DOUBLE, "Run", ..#SEASON, .tReport, tDir)
    Do $ClassMethod(..#DOUBLE, "SetMode", "")
    Do $$$AssertStatusNotOK(tSC, "a day that advanced again fails the run")
    Do $$$AssertEquals(tReport.result, "fail", "the report says fail")
    Do $$$AssertTrue(tReport.faults.%ToJSON() [ "Day 1 of game 1 needed 1 more advance", "a fault names the day and the game: " _ tReport.faults.%ToJSON())
    Do $$$AssertNotTrue(##class(%File).Exists(tDir _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE), "no report was written")
    Do $$$AssertEquals(..Unclean(), "", "the run left the game at day 0 with the starting fingerprint")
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

/// A day whose expiry scene lists a part with no lot in stock is a fault that names the part: the double adds the part to the day's expiry scene
/// facts in the store and the engine's own check of the day (<method>OcuRush.Engine.PlayThrough.DayFault</method>) finds it.
Method TestADayWhosePartHasNoGoodLotIsAFault()
{
    Do ..CheckFault("no-good-lot", "the part " _ ##class(OcuRush.Test.PlayThroughGameDouble).#NOLOTPART _ " has a lot crossing the expiry line and no good lot left.")
}

/// A decision that does not read <b>applied</b> within its wait is a fault that says what it reads
/// (<class>OcuRush.Test.PlayThroughLateDouble</class> waits no time and its decisions read <b>pending</b>).
Method TestADecisionThatIsNeverAppliedIsAFault()
{
    Do ..CheckFault("", "was not applied within 0 s; it reads 'pending'", "OcuRush.Test.PlayThroughLateDouble")
}

}
