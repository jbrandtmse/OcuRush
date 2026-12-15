/// Pins what the play-through does to a game (AD-5, AD-7) on an installed instance whose active season is <b>fixture-3day</b>: two full
/// games in a row with the same choices raise the same issues and the second starts from the starting fingerprint; a run for another season, or
/// with a snapshot that does not match the dataset, refuses before it makes any call and writes nothing; a run that cannot take every
/// option fails, names each option never taken, writes no report and leaves the game at day 0 with the starting fingerprint; a run turns an
/// unreachable scene and a timing past its limit into faults and puts the literal fields into its report; and a run whose new game does not
/// find the starting fingerprint fails and names how it differed. Each test
/// plays through <class>OcuRush.Engine.Turn</class>, ends only once its decisions are final and no OcuRush process waits, and leaves a clean
/// start. It resets and plays, so it runs only on a throwaway stack.
Class OcuRush.Test.PlayThrough Extends OcuRush.Test.GameCase
{

/// The days of <var>record</var> (a game record of <method>OcuRush.Engine.PlayThrough.Game</method>) as one text per scene, each holding the
/// scene's kind, content id, facts and its issue's raising KPI and impacted object, with the run's <b>OCR-&lt;run&gt;-</b> written as <b>OCR-n-</b>,
/// so that two games of different runs compare.
ClassMethod Shape(record As %DynamicObject) As %DynamicArray
{
    Set tShape = []
    Set tPrefix = "OCR-" _ record.run _ "-"
    Set tDays = record.days.%GetIterator()
    While tDays.%GetNext(, .tDay) {
        Set tScenes = tDay.scenes.%GetIterator()
        While tScenes.%GetNext(, .tScene) {
            Set tText = tDay.day _ "|" _ tScene.kind _ "|" _ tScene.contentId _ "|" _ tScene.facts.%ToJSON() _ "|" _ tScene.issue.triggerObjectId _ "|" _ tScene.issue.impactedObjectId _ "|" _ tScene.sceneId
            Do tShape.%Push($Replace(tText, tPrefix, "OCR-n-"))
        }
    }
    Return tShape
}

/// Two full games in a row with the same choices (a fresh coverage each, so the picks are markdown, write-off and keep, which change the
/// stock on days 1 and 2, and wait and then rush in the supplier scenes of days 2 and 3, and the options of the humidity scene of day 1 in turn): each raises six issues, the new game between them leaves the starting fingerprint, and the two games' scenes
/// agree on every day in kind, content scene, facts, raising KPI and impacted object (the run's number aside). The second game's own start
/// is checked against the fingerprint too, so it passes only from a clean start.
Method TestTwoFullGamesInARowRaiseTheSameIssues()
{
    Set tCoverage = {}
    Do $$$AssertStatusOK(##class(OcuRush.Engine.PlayThrough).Game(.tCoverage, .tFirst), "the first game is played")
    Do $$$AssertEquals(tFirst.fault, "", "the first game found no fault")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Turn).NewGame(), "a new game follows it")
    Do $$$AssertEquals(..Unclean(), "", "the reset that ends the first game leaves the starting fingerprint")
    Set tCoverage = {}
    Do $$$AssertStatusOK(##class(OcuRush.Engine.PlayThrough).Game(.tCoverage, .tSecond), "the second game is played")
    Do $$$AssertEquals(tSecond.fault, "", "the second game found no fault")
    Do $$$AssertNotEquals(tFirst.run, tSecond.run, "the two games are of different runs")
    Set tOne = ..Shape(tFirst), tTwo = ..Shape(tSecond)
    Do $$$AssertEquals(tOne.%Size(), 6, "the first game raised six issues")
    Do $$$AssertEquals(tTwo.%Size(), 6, "the second game raised six issues")
    Do $$$AssertEquals(tOne.%ToJSON(), tTwo.%ToJSON(), "the two games raised the same issues on every day")
    Set tFacts = tFirst.days.%Get(0).scenes.%Get(0).facts
    Do $$$AssertTrue($IsObject(tFacts) && (tFacts.units > 0), "the scenes carry their events' facts: " _ $Select($IsObject(tFacts): tFacts.%ToJSON(), 1: "none"))
    Set tDays = tSecond.days.%GetIterator()
    While tDays.%GetNext(, .tDay) {
        Set tScenes = tDay.scenes.%GetIterator()
        While tScenes.%GetNext(, .tScene) {
            Do $$$AssertNotEquals(tScene.issue.impactedObjectId, "", "the scene " _ tScene.sceneId _ " has an issue")
            Do $$$AssertEquals(tScene.status, "applied", "its decision is applied")
        }
    }
}

/// A run for the season <b>rush-week</b>, which is not the active one, and a run for the active season with the snapshot's dataset changed are
/// each an error and a report whose result is <b>refused</b> naming the reason (the second names the snapshot's own problem); neither makes a
/// call to the product or touches the game (the game row stays at day 0 and the call log has no row since the test began) or writes a file to
/// the scratch content folder.
Method TestThePlayThroughRefusesAnotherSeasonOrAMismatchedSnapshot()
{
    Set tDir = ..ContentCopy()
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tSC = ##class(OcuRush.Engine.PlayThrough).Run("rush-week", .tReport, tDir)
    Do $$$AssertStatusNotOK(tSC, "another season is refused")
    Do $$$AssertEquals(tReport.result, "refused", "the report says refused")
    Do $$$AssertTrue(tReport.faults.%Get(0) [ ..#SEASON, "the reason names the active season: " _ tReport.faults.%Get(0))
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "rush-week", "the error names the season asked for: " _ $System.Status.GetOneStatusText(tSC))
    Do ..AssertNothingHappened(tDir, tRun, "another season")
    Set tDataset = ##class(OcuRush.Season.Active).Dataset()
    Set ^OcuRush.Snapshot("dataset") = "0000000000000000000000000000000000000000"
    Set tProblem = ##class(OcuRush.Engine.Snapshot).Problem(tDataset)
    Do $$$AssertNotEquals(tProblem, "", "the changed snapshot does not match the dataset")
    Set tSC = ##class(OcuRush.Engine.PlayThrough).Run(..#SEASON, .tReport, tDir)
    Set ^OcuRush.Snapshot("dataset") = i%Snap("dataset")
    Do $$$AssertStatusNotOK(tSC, "a snapshot that does not match is refused")
    Do $$$AssertEquals(tReport.result, "refused", "the report says refused")
    Do $$$AssertTrue(tReport.faults.%Get(0) [ tProblem, "the reason holds the snapshot's problem: " _ tReport.faults.%Get(0))
    Do ..AssertNothingHappened(tDir, tRun, "a mismatched snapshot")
}

/// An active copy that was loaded from another folder is refused by a run on the installed folder, and a run on the folder it was loaded from is not (AD-7): the fixture is reloaded from a scratch copy with
/// one scene's text changed, which keeps the same design and so loads only the scenes and rules. A run for the installed folder then returns an error and a report whose result is <b>refused</b>, whose fault names the
/// season and the folder (<method>OcuRush.Engine.PlayThrough.Refusal</method>); it makes no call, leaves the game at day 0 and writes no report (the installed report is as it was). A run for the scratch folder, by a double
/// that plays one game, is not refused. The fixture is loaded again from the installed folder at the end.
Method TestACopyFromAnotherFolderIsRefused()
{
    Set tDir = ..ContentCopy()
    Set tScene = ..#SEASON _ "/scenes/expiry-short-dated.json"
    Set tText = ..Bytes(tDir _ tScene)
    Set tChanged = $Replace(tText, "Clear the lot before it expires.", "Clear the lot before it is too late.")
    Do $$$AssertNotEquals(tChanged, tText, "the scene's text is changed in the scratch copy")
    Set tFiles = {}
    Do tFiles.%Set(tScene, tChanged)
    Do ..WriteFiles(tDir, tFiles)
    Set tInstalled = ##class(%File).NormalizeDirectory(##class(OcuRush.Engine.Config).Root() _ "content")
    Set tReport = ..Bytes(tInstalled _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE)
    Set tSC = ..CallText("OcuRush.Install.Installer", "ReloadContent", .tOut, ..#SEASON, tDir)
    Do $$$AssertStatusOK(tSC, "the fixture is reloaded from the scratch copy: " _ tOut)
    Do $$$AssertTrue(tOut [ "scenes and rules loaded", "the reload took the scenes-and-rules path: " _ tOut)
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ..MarkCallLog()
    Set tSC = ##class(OcuRush.Engine.PlayThrough).Run(..#SEASON, .tRefused)
    Do $$$AssertStatusNotOK(tSC, "a run for the installed folder is an error")
    Do $$$AssertEquals(tRefused.result, "refused", "the report says refused")
    Set tWant = "The active season '" _ ..#SEASON _ "' was loaded from other files than " _ tInstalled _ " holds, so the play-through refused to run. Nothing was played or written."
    Do $$$AssertEquals(tRefused.faults.%Get(0), tWant, "the fault names the season and the folder")
    Do $$$AssertEquals(tRefused.faults.%Size(), 1, "it is the only fault")
    Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Day, 0, "the game is still at day 0")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "the run is the same")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "no call was made")
    Do $$$AssertEquals(..Bytes(tInstalled _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE), tReport, "the installed report is as it was")
    Set tSC = ##class(OcuRush.Test.PlayThroughDouble).Run(..#SEASON, .tPlayed, tDir)
    Do $$$AssertEquals(tPlayed.result, "fail", "a run for the folder the copy was loaded from is not refused: the double's one game does not cover every option")
    Do $$$AssertEquals(tPlayed.games, 1, "it played its one game")
    Do $$$AssertNotTrue(##class(%File).Exists(tDir _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE), "and wrote no report to the scratch folder")
    Do $$$AssertStatusOK(..RestoreFixture(), "the fixture is loaded again from the installed folder")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the accepted copy is read")
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).Hash(tInstalled, ..#SEASON, .tHash), "the installed folder is hashed")
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).FilesHash(tInstalled, ##class(OcuRush.Content.Loader).Inputs(tSeason), .tInputs), "its inputs are hashed")
    Do $$$AssertEquals(##class(OcuRush.Season.Active).Source(), $ListBuild(tHash, tInputs), "the record holds the source of the installed folder again")
}

/// Adds to the scratch season <var>copy</var> (the accepted fixture's <b>season.json</b> as a dynamic object, in the scratch folder <var>dir</var>) a humidity scene for the days the fixture's own scene leaves out, and
/// writes it into <var>files</var> (a dynamic object of the files to write): a designed week, one with a slip range and a damp-air rule, must have a day-only humidity scene on every day.
/// The scene has no later effect, so that it can fall on the last day.
Method CoverDampDays(dir As %String, copy As %DynamicObject, files As %DynamicObject)
{
    Set tScene = {}.%FromJSON(..Bytes(dir _ ..#SEASON _ "/scenes/humidity-damp-air.json"))
    Set tScene.id = "humidity-damp-air-late"
    Set tScene.on = {"kind": "humidity", "when": [{"condition": "day-at-least", "value": 3}]}
    Set tWait = tScene.options.%Get(0), tSell = tScene.options.%Get(2)
    Set tWait.id = "late-damp-wait", tSell.id = "late-damp-sell"
    Set tScene.options = [(tWait), (tSell)]
    Do files.%Set(..#SEASON _ "/scenes/humidity-damp-air-late.json", tScene)
    Do copy.scenes.%Push("humidity-damp-air-late")
}

/// A copy whose design asks for a slip range that the fixture's trucks cannot satisfy fails the run at the first day's advance (<method>OcuRush.Engine.PlayThrough.DayFault</method>, which <b>PlayDay</b> calls right after each
/// advance): the fixture is reloaded from a scratch copy whose design carries <b>slipsPerDayMin</b> and <b>slipsPerDayMax</b> of 9, and a run for the scratch folder, by a double that plays one game, is an error whose report
/// says <b>fail</b> and whose first fault is the text of <method>OcuRush.Engine.PlayThrough.SlipFault</method> (the day, game and date, the slips counted, and the range 9 to 9), and which writes no report. The fixture is loaded
/// again from the installed folder at the end, whatever the run did.
Method TestADayOutsideTheSlipRangeFailsTheRun()
{
    Set tDir = ..ContentCopy()
    Set tFile = ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#SEASONFILE
    Set tCopy = {}.%FromJSON(..Bytes(tDir _ tFile))
    Do tCopy.design.%Set("slipsPerDayMin", 9)
    Do tCopy.design.%Set("slipsPerDayMax", 9)
    Set tFiles = {}
    Do ..CoverDampDays(tDir, tCopy, tFiles)
    Do tFiles.%Set(tFile, tCopy)
    Do ..WriteFiles(tDir, tFiles)
    Set tError = ""
    Try {
        Set tSC = ..CallText("OcuRush.Install.Installer", "ReloadContent", .tOut, ..#SEASON, tDir)
        Do $$$AssertStatusOK(tSC, "the fixture is reloaded from the scratch copy with the slip range 9 to 9")
        If $$$ISOK(tSC) {
            Set tRun = ##class(OcuRush.Engine.Reset).Run()
            Set tSC = ##class(OcuRush.Test.PlayThroughDouble).Run(..#SEASON, .tReport, tDir)
            Do $$$AssertStatusNotOK(tSC, "the run is an error")
            Do $$$AssertEquals(tReport.result, "fail", "the report says fail")
            Set tFault = tReport.faults.%Get(0)
            Do $$$AssertEquals($Extract(tFault, 1, 6), "Day 1 ", "the first fault names day 1")
            Do $$$AssertTrue(tFault [ " of game ", "it names the game")
            Do $$$AssertTrue(tFault [ " (" _ tCopy.days.%Get(0).date _ ") had ", "it names the date of the day")
            Do $$$AssertTrue(tFault [ " slips; the design asks for 9 to 9.", "it names the range the design asks for")
            Do $$$AssertNotTrue(##class(%File).Exists(tDir _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE), "no report was written to the scratch folder")
        }
    } Catch ex {
        Set tError = ex.DisplayString()
    }
    Do $$$AssertStatusOK(..RestoreFixture(), "the fixture is loaded again from the installed folder")
    Do $$$AssertEquals(tError, "", "the test stopped on no runtime error")
}

/// A designed week keeps one of the three kinds of scene off every day (<method>OcuRush.Engine.PlayThrough.ThreeKindFault</method>, checked by <method>OcuRush.Engine.PlayThrough.DayFault</method> after the slips): the fixture is reloaded from a
/// scratch copy whose design carries the slip range 0 to 9 and the three late trucks due on its first day (kit trucks in transit, so the first day slips three, inside the range), which makes
/// the first day raise a late truck, an expiring lot and damp air. A run for the scratch folder, by a double that plays one game, is an error whose report
/// says <b>fail</b> and whose first fault is the sentence of the three kinds on day 1, and which writes no report. The fixture is loaded again from the installed folder at the end, whatever the run did.
Method TestADayWithAllThreeKindsFailsTheRun()
{
    Set tDir = ..ContentCopy()
    Set tFile = ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#SEASONFILE
    Set tCopy = {}.%FromJSON(..Bytes(tDir _ tFile))
    Do tCopy.design.%Set("slipsPerDayMin", 0)
    Do tCopy.design.%Set("slipsPerDayMax", 9)
    Do tCopy.design.%Set("lateTrucks", [{"shipment": "edfb787c-8f6c-40d4-b024-dbcf19349821"}, {"shipment": "460f6db3-9b81-45dd-860a-d4a97f3da18a"}, {"shipment": "83cec37e-62fb-4075-854b-37ca435dac44"}])
    Set tFiles = {}
    Do ..CoverDampDays(tDir, tCopy, tFiles)
    Do tFiles.%Set(tFile, tCopy)
    Do ..WriteFiles(tDir, tFiles)
    Set tError = ""
    Try {
        Set tSC = ..CallText("OcuRush.Install.Installer", "ReloadContent", .tOut, ..#SEASON, tDir)
        Do $$$AssertStatusOK(tSC, "the fixture is reloaded from the scratch copy with the slip range 0 to 9 and three late trucks on day 1")
        If $$$ISOK(tSC) {
            Set tRun = ##class(OcuRush.Engine.Reset).Run()
            Set tSC = ##class(OcuRush.Test.PlayThroughDouble).Run(..#SEASON, .tReport, tDir)
            Do $$$AssertStatusNotOK(tSC, "the run is an error")
            Do $$$AssertEquals(tReport.result, "fail", "the report says fail")
            Set tFault = tReport.faults.%Get(0)
            Do $$$AssertEquals($Extract(tFault, 1, 6), "Day 1 ", "the first fault names day 1")
            Do $$$AssertTrue(tFault [ " (" _ tCopy.days.%Get(0).date _ ") raised a late truck, an expiring lot and damp air together; a designed week keeps one of the three away.", "it names the date and the three kinds")
            Do $$$AssertNotTrue(##class(%File).Exists(tDir _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE), "no report was written to the scratch folder")
        }
    } Catch ex {
        Set tError = ex.DisplayString()
    }
    Do $$$AssertStatusOK(..RestoreFixture(), "the fixture is loaded again from the installed folder")
    Do $$$AssertEquals(tError, "", "the test stopped on no runtime error")
}

/// An active copy that was loaded with other input files than the installed ones is refused, though the season folder is the same (AD-7): the fixture is reloaded from a scratch copy that differs from the installed
/// folder only in a weather sample its design names (the time it was fetched, one digit), which keeps the design and so loads only the scenes and rules. A run for the installed folder then returns an error and a report whose result is
/// <b>refused</b>, with the fault of <method>OcuRush.Engine.PlayThrough.Refusal</method> that names the season and the folder; it makes no call, leaves the game at day 0 and writes no report. The fixture is loaded again from the
/// installed folder at the end, whatever the run did.
Method TestACopyWithOtherInputsIsRefused()
{
    Set tDir = ..ContentCopy()
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the accepted copy is read")
    Set tSample = ##class(OcuRush.Content.Loader).Inputs(tSeason).%Get(1)
    Set tText = ..Bytes(tDir _ tSample)
    Set tChanged = $Replace(tText, "2026-12-06T10:57:29Z", "2026-12-06T10:57:30Z")
    Do $$$AssertNotEquals(tChanged, tText, "the sample's fetch time is changed in the scratch copy")
    Set tFiles = {}
    Do tFiles.%Set(tSample, tChanged)
    Do ..WriteFiles(tDir, tFiles)
    Set tInstalled = ##class(%File).NormalizeDirectory(##class(OcuRush.Engine.Config).Root() _ "content")
    Set tReport = ..Bytes(tInstalled _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE)
    Set tError = ""
    Try {
        Set tSC = ..CallText("OcuRush.Install.Installer", "ReloadContent", .tOut, ..#SEASON, tDir)
        Do $$$AssertStatusOK(tSC, "the fixture is reloaded from the scratch copy: " _ tOut)
        Do $$$AssertTrue(tOut [ "scenes and rules loaded", "the reload took the scenes-and-rules path: " _ tOut)
        Set tRun = ##class(OcuRush.Engine.Reset).Run()
        Do ..MarkCallLog()
        Set tSC = ##class(OcuRush.Engine.PlayThrough).Run(..#SEASON, .tRefused)
        Do $$$AssertStatusNotOK(tSC, "a run for the installed folder is an error")
        Do $$$AssertEquals(tRefused.result, "refused", "the report says refused")
        Set tWant = "The active season '" _ ..#SEASON _ "' was loaded from other files than " _ tInstalled _ " holds, so the play-through refused to run. Nothing was played or written."
        Do $$$AssertEquals(tRefused.faults.%Get(0), tWant, "the fault names the season and the folder")
        Do $$$AssertEquals(tRefused.faults.%Size(), 1, "it is the only fault")
        Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Day, 0, "the game is still at day 0")
        Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "the run is the same")
        Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "no call was made")
        Do $$$AssertEquals(..Bytes(tInstalled _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE), tReport, "the installed report is as it was")
    } Catch ex {
        Set tError = ex.DisplayString()
    }
    Do $$$AssertStatusOK(..RestoreFixture(), "the fixture is loaded again from the installed folder")
    Do $$$AssertEquals(tError, "", "the test stopped on no runtime error")
}

/// An active copy that was kept with no source (a record from before Story 6.1) is refused as a copy of other files is, though its files are the installed ones (AD-7): the record's <b>source</b> is
/// removed, a run for the installed folder returns an error and a report whose result is <b>refused</b> with the fault that names the season and the folder, makes no call, leaves the game at day 0 and writes no
/// report. The fixture is loaded again from the installed folder at the end, whatever the run did, and the record holds the source of that folder again.
Method TestACopyKeptWithNoSourceIsRefused()
{
    Set tInstalled = ##class(%File).NormalizeDirectory(##class(OcuRush.Engine.Config).Root() _ "content")
    Set tReport = ..Bytes(tInstalled _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE)
    Set tError = ""
    Try {
        Do $$$AssertNotEquals(##class(OcuRush.Season.Active).Source(), "", "the record holds a source before the test removes it")
        Kill ^OcuRush.Season("source")
        Do $$$AssertEquals(##class(OcuRush.Season.Active).Source(), "", "the record has no source now")
        Set tRun = ##class(OcuRush.Engine.Reset).Run()
        Do ..MarkCallLog()
        Set tSC = ##class(OcuRush.Engine.PlayThrough).Run(..#SEASON, .tRefused)
        Do $$$AssertStatusNotOK(tSC, "a run for the installed folder is an error")
        Do $$$AssertEquals(tRefused.result, "refused", "the report says refused")
        Set tWant = "The active season '" _ ..#SEASON _ "' was loaded from other files than " _ tInstalled _ " holds, so the play-through refused to run. Nothing was played or written."
        Do $$$AssertEquals(tRefused.faults.%Get(0), tWant, "the fault names the season and the folder")
        Do $$$AssertEquals(tRefused.faults.%Size(), 1, "it is the only fault")
        Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Day, 0, "the game is still at day 0")
        Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "the run is the same")
        Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "no call was made")
        Do $$$AssertEquals(..Bytes(tInstalled _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE), tReport, "the installed report is as it was")
    } Catch ex {
        Set tError = ex.DisplayString()
    }
    Do $$$AssertStatusOK(..RestoreFixture(), "the fixture is loaded again from the installed folder")
    Do $$$AssertEquals($ListLength(##class(OcuRush.Season.Active).Source()), 2, "the record holds a source again")
    Do $$$AssertEquals(tError, "", "the test stopped on no runtime error")
}

/// Asserts that nothing was played or written since the test began: the game row is at day 0 of run <var>run</var>, the call log has no row
/// since the mark, and the scratch content folder <var>dir</var> holds no report.
Method AssertNothingHappened(dir As %String, run As %Integer, label As %String)
{
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ " " _ tGame.Status, "0 ready", label _ ": the game is still at day 0")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), run, label _ ": the run is the same")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, label _ ": no call was made")
    Do $$$AssertNotTrue(##class(%File).Exists(dir _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE), label _ ": no report was written")
}

/// <class>OcuRush.Test.PlayThroughDouble</class> plays one game, which takes the first option of each scene: the run is an error and its
/// report says <b>fail</b> after one game, names the two options of <b>expiry-whole-lot</b>, the third option of <b>supplier-late-truck</b> and the two options of <b>humidity-damp-air</b> it did not take and no other fault (a click timing past its limit, which another test pins, is allowed), writes no
/// report to the scratch content folder, and leaves the game at day 0 with the starting fingerprint.
Method TestAPlayThroughThatCannotCoverEveryOptionFailsAndWritesNothing()
{
    Set tDir = ..ContentCopy()
    Set tSC = ##class(OcuRush.Test.PlayThroughDouble).Run(..#SEASON, .tReport, tDir)
    Do $$$AssertStatusNotOK(tSC, "the run is an error")
    Do $$$AssertEquals(tReport.result, "fail", "the report says fail")
    Do $$$AssertEquals(tReport.games, 1, "one game was played")
    Do $$$AssertEquals(tReport.stopped, "games", "the search ended at its games limit")
    Do $$$AssertTrue(tReport.%IsDefined("seconds") && (tReport.seconds > 0), "the report holds the seconds of the run")
    Set tFaults = tReport.faults.%ToJSON()
    Set tNever = 0, tOther = 0, tIter = tReport.faults.%GetIterator()
    While tIter.%GetNext(, .tFault) {
        If tFault [ "never taken" {
            Set tNever = tNever + 1
        } ElseIf $Extract(tFault, 1, 11) '= "The timing " {
            Set tOther = tOther + 1
        }
    }
    Do $$$AssertEquals(tNever _ "|" _ tOther, "5|0", "five options were never taken and no fault is neither that nor a timing")
    Do $$$AssertTrue(tFaults [ "whole-lot-donate", "the option whole-lot-donate was never taken: " _ tFaults)
    Do $$$AssertTrue(tFaults [ "whole-lot-keep", "the option whole-lot-keep was never taken: " _ tFaults)
    Do $$$AssertTrue(tFaults [ "late-truck-reorder", "the option late-truck-reorder was never taken")
    Do $$$AssertTrue((tFaults [ "damp-air-dry") && (tFaults [ "damp-air-sell"), "the options damp-air-dry and damp-air-sell were never taken")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "never taken", "the error names the first fault: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertNotTrue(##class(%File).Exists(tDir _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE), "no report was written")
    Do $$$AssertEquals(tReport.fingerprint, "starting", "the fingerprint after the resets is the starting one")
    Do $$$AssertEquals(..Unclean(), "", "the game is at day 0 with the starting fingerprint")
}

/// <method>OcuRush.Engine.PlayThrough.Run</method> turns an unreachable scene and a timing past its limit into faults and puts the literal fields
/// into its report: with the double <class>OcuRush.Test.PlayThroughFaultDouble</class> (one game, an advance target of a millisecond, a scene
/// reported as unreachable, one literal field) the report says <b>fail</b>, its faults name the unreachable scene and the timing
/// <b>advanceToReady</b>, its <b>literal</b> holds the double's field, no report file is written and the game is left at day 0 with the starting
/// fingerprint.
Method TestAnUnreachableSceneAndAnOverLimitTimingAreFaults()
{
    Set tDir = ..ContentCopy()
    Set tSC = ##class(OcuRush.Test.PlayThroughFaultDouble).Run(..#SEASON, .tReport, tDir)
    Do $$$AssertStatusNotOK(tSC, "the run is an error")
    Do $$$AssertEquals(tReport.result, "fail", "the report says fail")
    Set tFaults = tReport.faults.%ToJSON()
    Do $$$AssertTrue(tFaults [ "The scene never-played is unreachable: a double says so. The search stopped after 1 games, its limit, before every path was tried.", "the unreachable scene is a fault, with the limit that ended the search: " _ tFaults)
    Do $$$AssertTrue(tFaults [ "The timing advanceToReady reached", "the advance past its limit is a fault: " _ tFaults)
    Do $$$AssertEquals(tReport.unreachable.%Size(), 1, "the report lists the unreachable scene")
    Do $$$AssertEquals(tReport.literal.%ToJSON(), [{"file": "a-double/season.json", "path": "$"}].%ToJSON(), "the report lists the literal fields Literal gives")
    Do $$$AssertNotTrue(##class(%File).Exists(tDir _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE), "no report was written")
    Do $$$AssertEquals(..Unclean(), "", "the game is at day 0 with the starting fingerprint")
}

/// A run whose new game does not find the starting fingerprint fails at that start: with the starting fingerprint's issue count changed by the
/// test (the base class puts the snapshot back), <class>OcuRush.Test.PlayThroughDouble</class>'s run is an error whose first fault says the
/// fingerprint after a new game is not the starting one, the report's <b>fingerprint</b> names the issue count, and no report file is written;
/// with the snapshot put back, the game is at day 0 with the starting fingerprint.
Method TestARunWhoseNewGameMissesTheStartingFingerprintFails()
{
    Set tDir = ..ContentCopy()
    Set tStarting = ##class(OcuRush.Engine.Snapshot).Starting()
    Do $$$AssertTrue($IsObject(tStarting), "the starting fingerprint is read")
    Set tStarting.issues = tStarting.issues + 1
    Set ^OcuRush.Snapshot("fingerprint") = tStarting.%ToJSON()
    Set tSC = ##class(OcuRush.Test.PlayThroughDouble).Run(..#SEASON, .tReport, tDir)
    Set ^OcuRush.Snapshot("fingerprint") = i%Snap("fingerprint")
    Do $$$AssertStatusNotOK(tSC, "the run is an error")
    Do $$$AssertEquals(tReport.result, "fail", "the report says fail")
    Do $$$AssertTrue(tReport.faults.%Get(0) [ "the fingerprint is not the starting one", "the first fault is the start's fingerprint: " _ tReport.faults.%ToJSON())
    Do $$$AssertTrue(tReport.fingerprint [ "issues ", "the report's fingerprint names the issue count: " _ tReport.fingerprint)
    Do $$$AssertNotTrue(##class(%File).Exists(tDir _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE), "no report was written")
    Do $$$AssertEquals(..Unclean(), "", "the game is at day 0 with the starting fingerprint")
}

}
