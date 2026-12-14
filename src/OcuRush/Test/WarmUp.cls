/// Pins the install's warm-up game (<method>OcuRush.Install.Installer.StepWarm</method>, AD-15) on an installed instance whose active season is
/// <b>fixture-3day</b>: the step plays one game and a new game in recorded weather, prints its <b>Warm:</b> line, and leaves nothing of the
/// warm-up for the first player: the run number is the one before the step, the game is at day 0 and <b>ready</b>, the fingerprint is the starting one
/// (<method>OcuRush.Test.GameCase.Unclean</method> is ""), the call log and the engine log hold no row the step wrote, and the weather mode is the one
/// before it, also when the stored mode is <b>live</b> (the address then is one on this machine that nothing listens at, so no request leaves it). It plays a whole game
/// (about 15 seconds) for each test, resets, and runs only on a throwaway stack.
Class OcuRush.Test.WarmUp Extends OcuRush.Test.GameCase
{

/// The source of the engine log row the first test writes.
Parameter SOURCE = "OcuRush.Test.WarmUp:Test";

/// The line <method>OcuRush.Install.Installer.StepWarm</method> prints, as a regular expression with the warm-up's last run number captured.
Parameter LINE = "^Warm: one game of fixture-3day played in [0-9]+\.[0-9] s \(re-advances [0-9]+\); new game, run ([0-9]+), at the starting fingerprint$";

/// Runs <method>OcuRush.Install.Installer.StepWarm</method> over the play-through class <var>playThrough</var> with its output captured into <var>text</var> and returns its status.
Method Warm(Output text As %String, playThrough As %String = "OcuRush.Engine.PlayThrough") As %Status
{
    Set text = ""
    Set tFile = ##class(%File).TempFilename("txt"), tIO = $IO
    Open tFile:"NWS":5
    If '$Test Return $$$ERROR($$$GeneralError, "The output of the warm-up could not be captured.")
    Use tFile
    Try {
        Set tSC = ##class(OcuRush.Install.Installer).StepWarm(##class(OcuRush.Engine.Config).Root(), "test", playThrough)
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Use tIO
    Close tFile
    Set tStream = ##class(%Stream.FileCharacter).%New()
    Set tStream.Filename = tFile
    Set text = $Translate(tStream.Read(32000), $Char(13))
    Kill tStream
    Do ##class(%File).Delete(tFile)
    Return tSC
}

/// The number of rows the SQL <var>sql</var> counts (a <b>SELECT COUNT(*)</b> of a log table).
ClassMethod Rows(sql As %String) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, sql)
    Do tRS.%Next()
    Return +tRS.%GetData(1)
}

/// A fault in the warm-up game fails the step (AD-15): with no starting snapshot the game cannot start, and the step returns an error that names <b>StepWarm</b>, the
/// warm-up game and the play-through's own fault, prints no <b>Warm:</b> line, and gives the weather mode back (the stored <b>live</b>, whose address is one on this machine
/// that nothing listens at, is the mode again, not the <b>recorded</b> the step set). Nothing was started, so with the snapshot put back the start is clean.
/// With no phase-2 failure since the step began, the error has no " Phase 2: " words. When the fault comes after phase 2 logged a failure while the game was under way
/// (<method>CheckPhaseTwoWords</method>), the step's error ends with " Phase 2: " and the subject and OcuRush's own words of that row, none of the product's words that follow them
/// and no row from before the step (<method>OcuRush.Install.Installer.RaiseWords</method>, at the step).
Method TestAFaultInTheWarmUpFailsTheStepAndGivesTheModeBack()
{
    Do ..KeepWeather()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", ##class(OcuRush.Test.PlayThroughRun).#CLOSED, "40.2641,-76.7954"), "the stored mode is live, with an address nothing listens at")
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Kill ^OcuRush.Snapshot
    Set tSC = ..Warm(.tText)
    Merge ^OcuRush.Snapshot = i%Snap
    Do $$$AssertStatusNotOK(tSC, "the warm-up fails with no starting snapshot")
    Set tWords = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tWords [ "StepWarm stopped on the warm-up game: ", "the error names the step and the warm-up game")
    Do $$$AssertTrue(tWords [ "Turn.NewGame failed", "and holds the play-through's own fault")
    Do $$$AssertNotTrue(tWords [ "Phase 2", "and, with no failure of phase 2 since the step began, no Phase 2 words")
    Do $$$AssertNotTrue(tText [ "Warm:", "no Warm line is printed")
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).Mode() _ "|" _ ##class(OcuRush.Engine.Config).WeatherMode(), "live|live", "the mode is the stored live again")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "the run is the one before the step")
    Do $$$AssertEquals(..Unclean(), "", "with the snapshot back the start is clean")
    Do ..CheckPhaseTwoWords()
}

/// The fault of the step that comes after a failure of phase 2 names it: a job (<method>WriteDuring</method> with <var>fail</var> 1) writes a <b>raise-error</b> row of
/// <parameter>OcuRush.Engine.Advance.RAISESOURCE</parameter> after the step has taken its log mark, while the game is under way, and takes the snapshot away, so that the game's closing new
/// game fails. The step's error ends with " Phase 2: S1: " and OcuRush's sentence, and holds none of the product's words and not the row <b>S0</b> written before the step began. The test waits
/// for the job to end, puts the snapshot, the run and the start back, and removes the rows it, the step and the job left.
Method CheckPhaseTwoWords()
{
    Kill ^OcuRush.Test.WarmUp
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tCalls = ##class(OcuRush.Store.CallLog).LastId(), tLog = ##class(OcuRush.Engine.Log).LastId()
    Do ##class(OcuRush.Engine.Log).Failure(##class(OcuRush.Engine.Advance).#RAISESOURCE, "raise-error", "The KPI K0 could not raise the day's issues of the event kind supplier: ERROR #5001: product words", , , "S0")
    Job ##class(OcuRush.Test.WarmUp).WriteDuring(tCalls, 1)
    Set tSC = ..Warm(.tText)
    For i = 1:1:700 {
        Quit:$Get(^OcuRush.Test.WarmUp("done"))
        Hang 0.05
    }
    Set tDone = $Get(^OcuRush.Test.WarmUp("done")), tWrote = $Get(^OcuRush.Test.WarmUp("wrote"))
    Kill ^OcuRush.Snapshot
    Merge ^OcuRush.Snapshot = i%Snap
    Do ##class(OcuRush.Engine.Log).RemoveAfter(tLog)
    Do ##class(OcuRush.Store.CallLog).RemoveAfter(tCalls)
    Kill ^OcuRush.Test.WarmUp
    Do $$$AssertTrue(tDone, "the job has ended")
    Do $$$AssertTrue(tWrote, "the job wrote its row while the game was under way")
    Do $$$AssertStatusNotOK(tSC, "the warm-up fails when its closing new game cannot start")
    Set tWords = $System.Status.GetOneStatusText(tSC)
    Set tEnd = " Phase 2: S1: The KPI K could not raise the day's issues of the event kind expiry"
    Do $$$AssertEquals($Extract(tWords, $Length(tWords) - $Length(tEnd) + 1, $Length(tWords)), tEnd, "the error ends with Phase 2 and OcuRush's words of the row")
    Do $$$AssertNotTrue(tWords [ "product words", "the product's words are not in it")
    Do $$$AssertNotTrue(tWords [ "S0", "nor the row from before the step began")
    Do $$$AssertNotTrue(tText [ "Warm:", "no Warm line is printed")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the start is reset")
    Do ##class(OcuRush.Engine.Reset).RestoreRun(tRun)
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "the run is the one before the step")
    Do $$$AssertEquals(..Unclean(), "", "the start is clean")
}

/// <method>OcuRush.Install.Installer.RaiseWords</method> gives the subject and OcuRush's own sentence (its text up to the first ": ") of each <b>failure</b> row of
/// <parameter>OcuRush.Engine.Advance.RAISESOURCE</parameter> after the mark, joined by "; ", and none of the product's words that follow it and none of another source's rows; "" when no row qualifies.
/// The test writes its rows through <method>OcuRush.Engine.Log.Failure</method> and removes them.
Method TestPhaseTwosFailuresAreNamedInOcuRushsWordsOnly()
{
    Set tMark = ##class(OcuRush.Engine.Log).LastId()
    Do $$$AssertEquals(##class(OcuRush.Install.Installer).RaiseWords(tMark), "", "no row, no words")
    Set tSource = ##class(OcuRush.Engine.Advance).#RAISESOURCE
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Failure(tSource, "raise-error", "The KPI K could not raise the day's issues of the event kind expiry: ERROR #5001: product words", , , "S1"), "the first row is written")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Failure(tSource, "raise-error", "No issue-raising KPI is defined for the event kind expiry, so the day's issues of that kind were not raised.", , , "S2"), "the second row is written")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Failure(..#SOURCE, "raise-error", "Another source's words.", , , "S3"), "a row of another source is written")
    Set tWords = ##class(OcuRush.Install.Installer).RaiseWords(tMark)
    Do ##class(OcuRush.Engine.Log).RemoveAfter(tMark)
    Do $$$AssertEquals(tWords, "S1: The KPI K could not raise the day's issues of the event kind expiry; S2: No issue-raising KPI is defined for the event kind expiry, so the day's issues of that kind were not raised.", "both subjects and both OcuRush sentences, in order")
    Do $$$AssertNotTrue(tWords [ "product words", "the product's words are not in it")
    Do $$$AssertNotTrue(tWords [ "S3", "nor is the other source's row")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).LastId(), tMark, "the rows are removed")
}

/// The work of the job <method>TestTheWarmUpRemovesTheEngineLogRowsItsWindowHolds</method> starts: waits until the call log has more than 20 rows after
/// <var>callMark</var> (the warm-up game is under way), writes one engine log row, and notes its id in <b>^OcuRush.Test.WarmUp("wrote")</b>. With <var>fail</var> 1 (the job of
/// <method>CheckPhaseTwoWords</method>) the row is a <b>failure</b> of phase 2 (subject <b>S1</b>, OcuRush's sentence and the product's words after it), and the job then takes the starting
/// snapshot away, so that the step's closing new game fails. Gives up after 30 seconds
/// without writing. Either way it sets <b>^OcuRush.Test.WarmUp("done")</b> last, so that the test waits for it and no row of it lands after the test.
ClassMethod WriteDuring(callMark As %Integer, fail As %Boolean = 0)
{
    For i = 1:1:600 {
        If ##class(OcuRush.Store.CallLog).LastId() > (callMark + 20) {
            If fail {
                Do ##class(OcuRush.Engine.Log).Failure(##class(OcuRush.Engine.Advance).#RAISESOURCE, "raise-error", "The KPI K could not raise the day's issues of the event kind expiry: ERROR #5001: product words", , , "S1")
                Kill ^OcuRush.Snapshot
            } Else {
                Do ##class(OcuRush.Engine.Log).Refusal(..#SOURCE, "stale-run", "A row made while the warm-up ran.")
            }
            Set ^OcuRush.Test.WarmUp("wrote") = ##class(OcuRush.Engine.Log).LastId()
            Quit
        }
        Hang 0.05
    }
    Set ^OcuRush.Test.WarmUp("done") = 1
}

/// The step removes the engine log rows made after it began, as it removes the call log rows (the game writes no engine log row in recorded weather on a quiet instance, so a
/// job writes one while the game is under way): after the step the row the job wrote is gone and the engine log's greatest id is the one before the step, and the first
/// row made after the step has the id after it. The test waits until the job has ended before it reads the log, so no row of the job lands after it.
Method TestTheWarmUpRemovesTheEngineLogRowsItsWindowHolds()
{
    Kill ^OcuRush.Test.WarmUp
    Set tCalls = ##class(OcuRush.Store.CallLog).LastId(), tLog = ##class(OcuRush.Engine.Log).LastId()
    Job ##class(OcuRush.Test.WarmUp).WriteDuring(tCalls)
    Set tSC = ..Warm(.tText)
    Set tWrote = $Get(^OcuRush.Test.WarmUp("wrote"))
    For i = 1:1:700 {
        Quit:$Get(^OcuRush.Test.WarmUp("done"))
        Hang 0.05
    }
    Do $$$AssertTrue($Get(^OcuRush.Test.WarmUp("done")), "the job has ended")
    Kill ^OcuRush.Test.WarmUp
    Do $$$AssertStatusOK(tSC, "the warm-up step returns OK")
    Do $$$AssertTrue(tWrote > tLog, "the job wrote its engine log row, with an id after the mark, by the time the step ended")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).LastId(), tLog, "no engine log row is left that the step's window held")
    Do $$$AssertEquals(..LogRows(..#SOURCE).%Size(), 0, "and none of the test's source")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Record("refusal", ..#SOURCE, "stale-run", "The first row after the warm-up."), "the first row after the warm-up is saved")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).LastId(), tLog + 1, "its id is the greatest id before the step plus 1, with no gap")
}

/// The step returns OK and prints the <b>Warm:</b> line, whose run is two above the run before it (a game and a new game), or three when the game was played once more after a missed scene and the
/// line says so. Afterwards nothing of the warm-up is left for the first
/// player (U-70): the run is the one before the step, and the next new game is that run plus 1 (the first game after the install reads as the install's run); the call log and the
/// engine log hold the rows they held, by their greatest id and by their count (of the call log, the rows that carry no run: a reset clears the others, among them the row of the new game's warm), and the next engine log row has the id after the greatest, with no gap; the weather mode is the one
/// before; and the start is clean (<method>OcuRush.Test.GameCase.Unclean</method>: day 0, <b>ready</b>, the starting fingerprint, so no issue, analysis, ledger row, task or process,
/// and no scene, decision, issue cache, weather call, consequence or board row, which holds the result and the score).
Method TestTheWarmUpPlaysAGameAndLeavesTheStart()
{
    Set tCallSQL = "SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Run IS NULL", tLogSQL = "SELECT COUNT(*) FROM OcuRush_Engine.Log"
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tMode = ##class(OcuRush.Engine.Weather).Mode()
    Set tCalls = ##class(OcuRush.Store.CallLog).LastId(), tLog = ##class(OcuRush.Engine.Log).LastId()
    Set tCallRows = ..Rows(tCallSQL), tLogRows = ..Rows(tLogSQL)
    Set tSC = ..Warm(.tText)
    Set tCallsAfter = ##class(OcuRush.Store.CallLog).LastId(), tLogAfter = ##class(OcuRush.Engine.Log).LastId()
    Do $$$AssertStatusOK(tSC, "the warm-up step returns OK")
    Set tLine = $ZStrip(tText, "<>W"), tAgain = (tLine [ "; played again after: ")
    Set tMatcher = ##class(%Regex.Matcher).%New($Replace(..#LINE, "$", "(; played again after: .*)?$"), tLine)
    Set tFound = tMatcher.Locate()
    Do $$$AssertTrue(tFound, "the step prints the Warm line")
    Do $$$AssertEquals($Select(tFound: tMatcher.Group(1), 1: ""), tRun + 2 + tAgain, "the warm-up played a game (once more after a missed scene) and a new game: its last run is two above the run before it, three after a replay: " _ tLine)
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "the run is the one before the step")
    Do $$$AssertEquals(tCallsAfter, tCalls, "the call log's greatest id is the one before the step")
    Do $$$AssertEquals(..Rows(tCallSQL), tCallRows, "the call log holds the rows with no run it held")
    Do $$$AssertEquals(tLogAfter, tLog, "the engine log's greatest id is the one before the step")
    Do $$$AssertEquals(..Rows(tLogSQL), tLogRows, "the engine log holds the rows it held")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Record("refusal", ..#SOURCE, "stale-run", "The first row after the warm-up."), "the first row after the warm-up is saved")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).LastId(), tLog + 1, "its id is the greatest id before the step plus 1, with no gap")
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).Mode(), tMode, "the weather mode is the one before the step")
    Do $$$AssertEquals(..Unclean(), "", "the game is at day 0, ready, with the starting fingerprint and an empty store")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).NewGame(.tNext), "the first player's new game starts")
    Do $$$AssertEquals(tNext, tRun + 1, "it is the run after the one before the warm-up")
}

/// The step plays in recorded weather whatever mode is stored (AD-19, DW-146): with the stored mode <b>live</b> and an address on this machine that nothing listens at
/// (<parameter>OcuRush.Test.PlayThroughRun.CLOSED</parameter>, so no request leaves the machine), the step returns OK, the stored mode is <b>live</b> again afterwards, and
/// the new game that ends the step armed no forecast (a live new game arms one, so the game is not clean otherwise): the start is clean.
Method TestTheWarmUpPlaysRecordedWhateverModeIsStored()
{
    Do ..KeepWeather()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", ##class(OcuRush.Test.PlayThroughRun).#CLOSED, "40.2641,-76.7954"), "the stored mode is live, with an address nothing listens at")
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).Mode(), "live", "the game would play live")
    Set tSC = ..Warm(.tText)
    Do $$$AssertStatusOK(tSC, "the warm-up step returns OK")
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).Mode() _ "|" _ ##class(OcuRush.Engine.Config).WeatherMode(), "live|live", "the mode is the stored live again")
    Do $$$AssertEquals(..Unclean(), "", "the new game that ended the step armed no forecast, and the start is clean")
}

/// A game that faults on a scene the product did not raise for the scene time (DW-237) is played once more: with the first game of
/// <class>OcuRush.Test.PlayThroughGameDouble</class> returning that fault (mode <b>not-raised-once</b>), the step returns OK, plays the real game, and its <b>Warm:</b> line ends with
/// <b>; played again after: </b> and the first game's fault; the start is clean, and the run and the weather mode are the ones before the step.
Method TestAMissedSceneIsPlayedOnceMore()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tMode = ##class(OcuRush.Engine.Weather).Mode()
    Set tDouble = "OcuRush.Test.PlayThroughGameDouble"
    Do $ClassMethod(tDouble, "SetMode", "not-raised-once")
    Set tSC = ..Warm(.tText, tDouble)
    Do $ClassMethod(tDouble, "SetMode", "")
    Do $$$AssertStatusOK(tSC, "the warm-up returns OK after the second game passed")
    Set tLine = $ZStrip($Piece($Translate(tText, $Char(13)), $Char(10), 1), "<>W")
    Set tAgain = "; played again after: The scene double-1 (supplier, day 1) failed: " _ ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#NOISSUETEXT)
    Do $$$AssertEquals($Extract(tLine, $Length(tLine) - $Length(tAgain) + 1, $Length(tLine)), tAgain, "the line ends with the first game's fault: " _ tLine)
    Set tMatcher = ##class(%Regex.Matcher).%New($Replace(..#LINE, "$", "; played again after: .*$"), tLine)
    Do $$$AssertTrue(tMatcher.Locate(), "and is the Warm line, with its re-advance count and its run")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "the run is the one before the step")
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).Mode(), tMode, "the weather mode is the one before the step")
    Do $$$AssertEquals(..Unclean(), "", "the start is clean")
}

/// The <b>Warm:</b> line counts the advances again (DW-224): <method>OcuRush.Install.Installer.Reraised</method> sums the <b>probe.reraised</b> of a game record's days (a day with no probe adds none, and no record
/// is none), and the step prints that sum, here with the double's mode <b>reraised</b>, whose day 1 reports one advance again, so the line's count is at least 1.
Method TestTheWarmLineCountsTheReAdvances()
{
    Set tClass = "OcuRush.Install.Installer"
    Do $$$AssertEquals($ClassMethod(tClass, "Reraised", ""), 0, "no record is no advance again")
    Do $$$AssertEquals($ClassMethod(tClass, "Reraised", {"days": []}), 0, "a record with no day is none")
    Do $$$AssertEquals($ClassMethod(tClass, "Reraised", {"days": [{"probe": {"reraised": 2}}, {"probe": {"reraised": 0}}, {}, {"probe": {"reraised": 3}}]}), 5, "the count is the sum of the days' probes, and a day with no probe adds none")
    Set tDouble = "OcuRush.Test.PlayThroughGameDouble"
    Do $ClassMethod(tDouble, "SetMode", "reraised")
    Set tSC = ..Warm(.tText, tDouble)
    Do $ClassMethod(tDouble, "SetMode", "")
    Do $$$AssertStatusOK(tSC, "the warm-up returns OK")
    Set tMatcher = ##class(%Regex.Matcher).%New("\(re-advances ([0-9]+)\)", $ZStrip(tText, "<>W"))
    Set tFound = tMatcher.Locate()
    Do $$$AssertTrue(tFound, "the step prints the count")
    Do $$$AssertTrue($Select(tFound: tMatcher.Group(1), 1: 0) >= 1, "and it counts the double's advance again: " _ $ZStrip(tText, "<>W"))
    Do $$$AssertEquals(..Unclean(), "", "the start is clean")
}

/// A fault that is not a missed scene is not played again (DW-237): with every game of the double returning another fault (mode <b>other-fault</b>, a day that stayed at dayStart and quotes a missed
/// scene's words among its scenes' states) the step fails at once after one game, and its error holds that fault and not the words of two faulted games; no <b>Warm:</b> line is printed, the weather mode is the one before the step, and the start is clean once the run is put back.
Method TestAnotherFaultIsNotPlayedAgain()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tMode = ##class(OcuRush.Engine.Weather).Mode()
    Set tDouble = "OcuRush.Test.PlayThroughGameDouble"
    Do $ClassMethod(tDouble, "SetMode", "other-fault")
    Set tSC = ..Warm(.tText, tDouble)
    Set tGames = $Get(^||OcuRushPlayThroughMisses)
    Do $ClassMethod(tDouble, "SetMode", "")
    Do $$$AssertStatusNotOK(tSC, "the warm-up fails")
    Set tWords = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertEquals(tGames, 1, "one game was asked for")
    Do $$$AssertTrue((tWords [ "StepWarm stopped on the warm-up game: ") && (tWords [ "Day 1 was still at dayStart after 15 s: double-1 failed ("), "the error names the step and the fault: " _ tWords)
    Do $$$AssertNotTrue(tWords [ "faulted twice", "and does not say that two games faulted")
    Do $$$AssertNotTrue(tText [ "Warm:", "no Warm line is printed")
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).Mode(), tMode, "the weather mode is the one before the step")
    Do ##class(OcuRush.Engine.Reset).RestoreRun(tRun)
    Do $$$AssertEquals(..Unclean(), "", "the start is clean")
}

/// A second game that faults too fails the step (DW-237): with every game of the double returning the fault (mode <b>not-raised</b>) the step's error names the step, both faults (<b>double-1</b> and
/// <b>double-2</b>) and no <b>Warm:</b> line is printed; the weather mode is the one before the step, and the start is clean once the run is put back.
Method TestASecondMissFailsTheStepWithBothFaults()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tMode = ##class(OcuRush.Engine.Weather).Mode()
    Set tDouble = "OcuRush.Test.PlayThroughGameDouble"
    Do $ClassMethod(tDouble, "SetMode", "not-raised")
    Set tSC = ..Warm(.tText, tDouble)
    Do $ClassMethod(tDouble, "SetMode", "")
    Do $$$AssertStatusNotOK(tSC, "the warm-up fails")
    Set tWords = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tWords [ "StepWarm stopped on the warm-up game: ", "the error names the step and the warm-up game: " _ tWords)
    Do $$$AssertTrue((tWords [ "The scene double-1 ") && (tWords [ "The scene double-2 "), "and both faults")
    Do $$$AssertNotTrue(tText [ "Warm:", "no Warm line is printed")
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).Mode(), tMode, "the weather mode is the one before the step")
    Do ##class(OcuRush.Engine.Reset).RestoreRun(tRun)
    Do $$$AssertEquals(..Unclean(), "", "the start is clean")
}

}
