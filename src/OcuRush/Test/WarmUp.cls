/// Pins the install's warm-up game (<method>OcuRush.Install.Installer.StepWarm</method>, AD-15) on an installed instance whose active season is
/// <b>fixture-3day</b>: the step plays one game and a new game in recorded weather, prints its <b>Warm:</b> line, and leaves nothing of the
/// warm-up for the first player: the run number is the one before the step, the game is at day 0 and <b>ready</b>, the fingerprint is the starting one
/// (<method>OcuRush.Test.GameCase.Unclean</method> is ""), the call log and the engine log hold no row the step wrote, and the weather mode is the one
/// before it. It plays a whole game (about 20 seconds), resets, and runs only on a throwaway stack.
Class OcuRush.Test.WarmUp Extends OcuRush.Test.GameCase
{

/// The line <method>OcuRush.Install.Installer.StepWarm</method> prints, as a regular expression with the warm-up's last run number captured.
Parameter LINE = "^Warm: one game of fixture-3day played in [0-9]+\.[0-9] s; new game, run ([0-9]+), at the starting fingerprint$";

/// Runs <method>OcuRush.Install.Installer.StepWarm</method> with its output captured into <var>text</var> and returns its status.
Method Warm(Output text As %String) As %Status
{
    Set text = ""
    Set tFile = ##class(%File).TempFilename("txt"), tIO = $IO
    Open tFile:"NWS":5
    If '$Test Return $$$ERROR($$$GeneralError, "The output of the warm-up could not be captured.")
    Use tFile
    Try {
        Set tSC = ##class(OcuRush.Install.Installer).StepWarm(##class(OcuRush.Engine.Config).Root(), "test")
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

/// The step returns OK and prints the <b>Warm:</b> line, whose run is two above the run before it (a game and a new game). Afterwards the run
/// is the one before the step, the log tables hold no row of the step, the weather mode is the one before, and the start is clean: day 0, <b>ready</b>,
/// the starting fingerprint, an empty store and no issue, analysis, task or process.
Method TestTheWarmUpPlaysAGameAndLeavesTheStart()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tMode = ##class(OcuRush.Engine.Weather).Mode()
    Set tCalls = ##class(OcuRush.Store.CallLog).LastId(), tLog = ##class(OcuRush.Engine.Log).LastId()
    Set tSC = ..Warm(.tText)
    Set tCallsAfter = ##class(OcuRush.Store.CallLog).LastId(), tLogAfter = ##class(OcuRush.Engine.Log).LastId()
    Do $$$AssertStatusOK(tSC, "the warm-up step returns OK")
    Set tMatcher = ##class(%Regex.Matcher).%New(..#LINE, $ZStrip(tText, "<>W"))
    Set tFound = tMatcher.Locate()
    Do $$$AssertTrue(tFound, "the step prints the Warm line")
    Do $$$AssertEquals($Select(tFound: tMatcher.Group(1), 1: ""), tRun + 2, "the warm-up played a game and a new game: its last run is two above the run before it")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "the run is the one before the step")
    Do $$$AssertEquals(tCallsAfter, tCalls, "the call log holds no row of the step")
    Do $$$AssertEquals(tLogAfter, tLog, "the engine log holds no row of the step")
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).Mode(), tMode, "the weather mode is the one before the step")
    Do $$$AssertEquals(..Unclean(), "", "the game is at day 0, ready, with the starting fingerprint and an empty store")
}

}
