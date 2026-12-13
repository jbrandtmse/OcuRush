/// Pins the advance (<class>OcuRush.Engine.Advance</class>, AD-2, AD-16) on an installed instance whose active season is
/// <b>fixture-3day</b> and whose starting snapshot matches it: day 1 writes the world step, the grouped expiry event, its scene and
/// the product's issue within 2 seconds, starts the scene process's analysis, and opens the day; phase 2 stopped before it opened the day is finished by a rerun that
/// changes nothing, also while the product answers the read of the issue with 500 because the scene process runs its analysis; a world step that fails, and a reset in progress, leave no row, and a refusal under the lock reaches the summary;
/// phase 1 calls no product API; a day whose issue
/// the product did not take up in 10 seconds (a double names a process the product does not have) fails its scene and does not
/// block the next advance; the season ends after its last day;
/// two games give the same day-1 event; a day left raising is finished by the next advance; the settle step makes a scene whose issue
/// reached the workflow ready (also when more than 10 seconds have passed), keeps one whose issue cannot be read and fails one whose issue is gone, closed or whose time is ahead of the
/// counter, each with one engine log row; the marks of a scene, phase 1 and the opening of the day read their rows again under the lock, so a row another process
/// changed after this process read it is not overwritten; an advance with no
/// game, and phase 1
/// with a plan of another run, are refused; phase 2 leaves a scene whose issue it cannot find or start (two issues, none, a kind with no KPI) <b>raising</b>,
/// logs the error and returns OK, and the settle step fails the scene after the scene time and opens the day, also when the advance alone settles it, which then answers that day and plans no other;
/// on a day of two scenes phase 2 gives the one it found its issue and the day opens only once the other has failed; an advance reads no issue of a
/// <b>ready</b> scene whose choice is in flight (its product status still <b>awaiting</b>, also once the decision reads <b>failed</b>) and fails one whose
/// issue is gone; opening the day does nothing once the
/// game moved on; the game row is read with an error, not an empty row, when its SQL fails; and a reset after an advance returns the starting fingerprint within a second. Each test
/// starts from a reset game, takes the world lock only through the engine, which releases it on every path, and leaves a game at day
/// 0. It writes lots, events and issues and resets, so it runs only on a throwaway stack.
Class OcuRush.Test.Advance Extends OcuRush.Test.GameCase
{

/// The class under test.
Parameter STEP = "OcuRush.Engine.Advance";

/// The double whose settle step is immediate, whose analysis process is the one the product does not have, and whose last step of
/// phase 2 can be made to fail.
Parameter DOUBLE = "OcuRush.Test.AdvanceDouble";

/// The double whose analysis process is the one the product does not have and whose settle step waits the engine's 10 seconds.
Parameter NOSCENE = "OcuRush.Test.AdvanceNoSceneDouble";

/// The KPI of the expiry kind, which raises the day's issue.
Parameter KPI = "OcuRushExpiry";

/// The seconds that <method>Advance</method> of <var>class</var> takes; <var>status</var> returns its status and
/// <var>summary</var> its summary.
Method TimedAdvance(Output status As %Status, Output summary As %DynamicObject, class As %String = {..#STEP}) As %Numeric
{
    Set tStart = $ZHorolog
    Set status = $ClassMethod(class, "Advance", .summary)
    Return $ZHorolog - tStart
}

/// The plan of day 1 and the day's events, made as <method>OcuRush.Engine.Advance.Advance</method> makes them, with no lock held.
Method PlanAndEvents(Output plan As %DynamicObject, Output events As %DynamicArray)
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.World).Plan(1, .plan, .tStock), "day 1 is planned")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the season is read")
    Set tFacts = ##class(OcuRush.Engine.Expiry).Detect(tStock, tSeason.dayZero, plan.date)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Events(plan.run, 1, [{"kind": "expiry", "facts": (tFacts)}], tSeason, .events), "the day's events are made")
}

/// The counts of the game's rows in the product and the store, as a text of <b>lots/events/scenes</b>: the lots whose uid starts
/// <b>OCR-</b>, the event rows and the scenes.
Method GameRows() As %String
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords(..#LOTAPI, .tLots), "the lots are read")
    Set tGame = 0, tIter = tLots.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        If $Extract(tLot.uid, 1, 4) = "OCR-" Set tGame = tGame + 1
    }
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("rushevents", .tEvents), "the event rows are read")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.Scene")
    Do tRS.%Next()
    Return tGame _ "/" _ tEvents.%Size() _ "/" _ tRS.%GetData(1)
}

/// The scene of the event <var>uid</var>, or "" when there is none.
ClassMethod SceneOf(uid As %String) As OcuRush.Store.Scene
{
    Return ##class(OcuRush.Store.Scene).SceneIdIdxOpen(uid)
}

/// The game row and each scene of the game's day as one text, for a test that checks that a call changed nothing.
ClassMethod State() As %String
{
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Set tText = tGame.Day _ "|" _ tGame.Date _ "|" _ tGame.Status
    Set tIds = ##class(OcuRush.Store.Scene).ForDay(##class(OcuRush.Engine.Reset).Run(), tGame.Day).%GetIterator()
    While tIds.%GetNext(, .tId) {
        Set tScene = ##class(OcuRush.Store.Scene).%OpenId(tId)
        Set tText = tText _ ";" _ tScene.SceneId _ "|" _ tScene.ContentId _ "|" _ tScene.Status _ "|" _ tScene.IssueId _ "|" _ tScene.RaisedAt _ "|" _ tScene.Message
    }
    Return tText
}

/// The product holds the scene's one issue but its analysis cannot be started (<class>OcuRush.Test.AdvanceRaiseDouble</class>): phase 2 returns OK,
/// takes no issue for the scene, logs one <b>raise-error</b> row of the scene and leaves the scene and the game <b>raising</b>.
Method TestAnAnalysisThatCannotBeStartedIsLoggedAndTheSceneStaysRaising()
{
    Set tUid = ..CommittedDayOne()
    Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceRaiseDouble).Raise(), "phase 2 returns OK")
    Set tScene = ..SceneOf(tUid)
    Do $$$AssertEquals(tScene.Status _ "|" _ tScene.IssueId _ "|" _ ##class(OcuRush.Store.Game).Current().Status, "raising||raising", "the scene holds no issue and the day stays raising")
    Set tRows = ..LogRows(##class(OcuRush.Engine.Advance).#RAISESOURCE)
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one row from phase 2")
    If tRows.%Size() '= 1 Return
    Set tRow = tRows.%Get(0)
    Do $$$AssertEquals(tRow.kind _ "|" _ tRow.code _ "|" _ tRow.subject _ "|" _ tRow.day, "failure|raise-error|" _ tUid _ "|1", "it is the failure raise-error of the scene")
    Do $$$AssertTrue(tRow.text [ ##class(OcuRush.Test.AdvanceRaiseDouble).#FAILURE, "its words hold the error of the analysis start")
    Do ..AssertLogHoldsNoPassword()
}

/// The scene time is over when <b>SCENESECONDS</b> (10) have passed or the counter restarted, and not before.
Method TestTheSceneTimeIsOverAfterTenSecondsOrWhenTheCounterRestarted()
{
    Do $$$AssertEquals(##class(OcuRush.Engine.Advance).Overdue(100, 109.9), 0, "9.9 seconds are not enough")
    Do $$$AssertEquals(##class(OcuRush.Engine.Advance).Overdue(100, 110), 1, "10 seconds are enough")
    Do $$$AssertEquals(##class(OcuRush.Engine.Advance).Overdue(100, 100), 0, "no time has passed")
    Do $$$AssertEquals(##class(OcuRush.Engine.Advance).Overdue(100, 99), 1, "a counter below the time stored was restarted")
}

/// The number of call log rows made since the mark whose path starts with <var>prefix</var>, and, when <var>uid</var> is given, that were
/// made for the event <var>uid</var>.
Method CallsTo(prefix As %String, uid As %String = "") As %Integer
{
    If uid = "" {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE ID > ? AND Path %STARTSWITH ?", +..CallLogMark, prefix)
    } Else {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE ID > ? AND Path %STARTSWITH ? AND EventUid = ?", +..CallLogMark, prefix, uid)
    }
    Do tRS.%Next()
    Return +tRS.%GetData(1)
}

/// The call log rows made since the mark that start an issue analysis (a <b>POST</b> whose path starts with <b>/api/SC/scbi/v1/runissueanalysis</b>), as text, one row a line:
/// <b>ID, Method, Path, Status, Run, Day, EventUid, At</b>. <var>uids</var> returns the distinct event uids of those rows, in order and comma-separated; <var>foreign</var> the number of rows
/// whose run is not <var>run</var>.
Method AnalysisStarts(run As %Integer, Output uids As %String, Output foreign As %Integer) As %String
{
    Set tText = "", foreign = 0
    Kill tSeen
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID, Method, Path, Status, Run, Day, EventUid, ""At"" FROM OcuRush_Store.CallLog WHERE ID > ? AND Method = 'POST' AND Path %STARTSWITH ? ORDER BY ID", +..CallLogMark, "/api/SC/scbi/v1/runissueanalysis")
    While tRS.%Next() {
        Set tText = tText _ tRS.%GetData(1) _ " " _ tRS.%GetData(2) _ " " _ tRS.%GetData(3) _ " " _ tRS.%GetData(4) _ " run " _ tRS.%GetData(5) _ " day " _ tRS.%GetData(6) _ " " _ tRS.%GetData(7) _ " " _ tRS.%GetData(8) _ $Char(10)
        Set tSeen($Select(tRS.%GetData(7) = "": "(no event uid)", 1: tRS.%GetData(7))) = ""
        If tRS.%GetData(5) '= run Set foreign = foreign + 1
    }
    Set uids = "", tKey = ""
    For {
        Set tKey = $Order(tSeen(tKey))
        Quit:tKey=""
        Set uids = uids _ $Select(uids = "": "", 1: ",") _ tKey
    }
    Return tText
}

/// Day 1 from a new game: the world step lands 16 lots; two events, the damp day's <b>OCR-&lt;run&gt;-D1-humidity-1</b> (the reading is the event: it has no event row) after the one grouped expiry event, <b>OCR-&lt;run&gt;-D1-expiry-1</b>, which leads with the lot of
/// PART010 (1,804 units, 20 days left) and lists the three lots that cross the 21-day line; its scene is <b>expiry-whole-lot</b> and
/// the product holds one issue for it, raised by the expiry KPI, <b>open</b>, with one analysis, which the KPI's analysis service
/// started, and one more of each for the humidity event; the game is at day 1, December 14, <b>open</b>. The advance takes at most 2 seconds, and settling at once does not fail the
/// scene: it is <b>raised</b>, or <b>ready</b> when the product already took the issue into its workflow.
Method TestAnAdvanceRaisesTheDaysIssue()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = "OCR-" _ tRun _ "-D1-expiry-1"
    Set tSeconds = ..TimedAdvance(.tSC, .tSummary)
    Do $$$AssertStatusOK(tSC, "the advance succeeds")
    Do $$$AssertTrue(tSeconds <= 2, "the advance takes at most 2 s: " _ tSeconds)
    Do $$$AssertEquals(tSummary.refusal _ "|" _ tSummary.run _ "|" _ tSummary.day _ "|" _ tSummary.date, "|" _ tRun _ "|1|2026-12-14", "the summary names the run, the day and the date and no refusal")
    Do $$$AssertEquals(tSummary.events.%Size(), 2, "two events")
    Set tDamp = tSummary.events.%Get(1)
    Do $$$AssertEquals(tDamp.uid _ "|" _ tDamp.kind _ "|" _ tDamp.scene, "OCR-" _ tRun _ "-D1-humidity-1|humidity|humidity-damp-air", "the second is the damp day's humidity event, and its scene is chosen by trigger")
    Set tEvent = tSummary.events.%Get(0)
    Do $$$AssertEquals(tEvent.uid _ "|" _ tEvent.kind _ "|" _ tEvent.scene, tUid _ "|expiry|expiry-whole-lot", "the event is the day's grouped expiry event, and its scene is chosen by trigger")
    Set tFacts = tEvent.facts
    Do $$$AssertEquals(tFacts.item _ "|" _ tFacts.units _ "|" _ tFacts.expiresOn _ "|" _ tFacts.daysLeft, "PART010|1804|2027-01-03|20", "its lead is the lot of PART010")
    Set tLots = "", tUnits = "", tIter = tFacts.lots.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        Set tLots = tLots _ tLot.item _ ",", tUnits = tUnits _ tLot.units _ ","
    }
    Do $$$AssertEquals(tLots _ tUnits, "PART010,PART002,PART004,1804,1560,93,", "it lists the three crossing lots, most units first")
    Do $$$AssertEquals(tSummary.world.landed.%Size(), 16, "the world step lands 16 lots")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Date _ "|" _ tGame.Status, "1|2026-12-14|open", "the game is at day 1, open")
    Set tScene = ..SceneOf(tUid)
    Do $$$AssertTrue($IsObject(tScene), "the scene row has the event's uid as its id")
    If '$IsObject(tScene) Return
    Do $$$AssertEquals(tScene.ContentId _ "|" _ tScene.Kind _ "|" _ tScene.Run _ "|" _ tScene.Day _ "|" _ tScene.Status, "expiry-whole-lot|expiry|" _ tRun _ "|1|raised", "the scene is raised with its content id")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("rushevents", .tRows), "the event rows are read")
    Do $$$AssertEquals(tRows.%Size(), 1, "the product holds one event row: the humidity event has none")
    Set tRow = tRows.%Get(0)
    Do $$$AssertEquals(tRow.uid _ "|" _ tRow.kind _ "|" _ tRow.run _ "|" _ tRow.day, tUid _ "|expiry|" _ tRun _ "|1", "the event row carries the event's uid, kind, run and day")
    Set tDampScene = ..SceneOf(tDamp.uid)
    Do $$$AssertEquals($Select($IsObject(tDampScene): tDampScene.ContentId _ "|" _ tDampScene.Kind _ "|" _ tDampScene.Status, 1: "none"), "humidity-damp-air|humidity|raised", "the humidity scene is raised with its content id")
    Do $$$AssertEquals($Select($IsObject(tDampScene): tDampScene.Facts, 1: ""), tDamp.facts.%ToJSON(), "and the store keeps the event's facts with it")
    Do $$$AssertEquals(##class(OcuRush.Test.Issues).IssuesOf(tDamp.uid).%Size(), 1, "the product holds one issue for the humidity event")
    Do $$$AssertEquals(tRow.gameDate, $ZDateH("2026-12-14", 3), "the event row carries the game date, December 14, as the data API lists a date")
    Do $$$AssertEquals(tRow.payload, tFacts.%ToJSON(), "its payload is the event's facts")
    Set tIssues = ##class(OcuRush.Test.Issues).IssuesOf(tUid)
    Do $$$AssertEquals(tIssues.%Size(), 1, "the product holds exactly one issue for the event")
    If tIssues.%Size() '= 1 Return
    Do $$$AssertEquals(tIssues.%Get(0).triggerObjectId _ "|" _ tIssues.%Get(0).status, ..#KPI _ "|open", "it was raised by the expiry KPI and is open")
    Do $$$AssertEquals(tScene.IssueId, tIssues.%Get(0).uid, "the scene holds the product's issue")
    Set tFingerprint = ##class(OcuRush.Test.Issues).Fingerprint()
    Do $$$AssertEquals(tFingerprint.issues _ "|" _ tFingerprint.analyses, "2|2", "two issues and their analyses")
    Set tRows = ..AnalysisStarts(tRun, .tStarted, .tForeign)
    Kill tWant
    Set tWant(tUid) = "", tWant(tDamp.uid) = ""
    Set tWanted = "", tHeld = "", tKey = ""
    For {
        Set tKey = $Order(tWant(tKey))
        Quit:tKey=""
        Set tWanted = tWanted _ $Select(tWanted = "": "", 1: ",") _ tKey
        Set tIssueUid = ##class(OcuRush.Test.Issues).IssuesOf(tKey).%Get(0).uid
        Set tRead = ##class(OcuRush.Product.Dataset).GetRecord("issues", tIssueUid, .tIssue, {"run": (tRun), "day": 1, "eventUid": (tKey)}, .tHttp)
        If (tHttp = 500) || ($$$ISOK(tRead) && $IsObject(tIssue) && (tIssue.%Get("latestAnalysis") '= "")) Set tHeld = tHeld _ $Select(tHeld = "": "", 1: ",") _ tKey
    }
    Do $$$AssertEquals(tHeld, tWanted, "the issue of each of the day's two events holds an analysis (the product reads HTTP 500 while one runs a custom process), whoever started it (the product's minute task may start one first); OcuRush's own starts are:" _ $Char(10) _ tRows)
    Set tStray = ""
    For tIndex = 1:1:$Length(tStarted, ",") {
        Set tStartedUid = $Piece(tStarted, ",", tIndex)
        If (tStartedUid '= "") && '$Data(tWant(tStartedUid)) Set tStray = tStray _ $Select(tStray = "": "", 1: ",") _ tStartedUid
    }
    Do $$$AssertEquals(tStray, "", "OcuRush started no analysis for an event other than the day's two; the starts are:" _ $Char(10) _ tRows)
    Do $$$AssertEquals(tForeign, 0, "no analysis of another run was started; the starts are:" _ $Char(10) _ tRows)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Settle(), "settling at once succeeds")
    Set tStatus = ..SceneOf(tUid).Status
    Do $$$AssertTrue((tStatus = "raised") || (tStatus = "ready"), "a scene younger than 10 s is not failed: " _ tStatus)
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "the world lock is not held")
}

/// Phase 2 stopped before it opened the day (the double's last step fails) leaves the day <b>raising</b>, the scene <b>raising</b>, one
/// issue and one analysis. Running phase 2 again leaves one issue with the same uid and one analysis, starts no second
/// analysis, raises the scene and opens the day; a failed analysis leaves its issue <b>open</b>, read once the product's analyses of the missing process have ended. A further run sends nothing and
/// changes no row.
Method TestRerunningPhaseTwoChangesNothing()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = "OCR-" _ tRun _ "-D1-expiry-1"
    Do ##class(OcuRush.Test.AdvanceDouble).Fail(1)
    Set tSC = ##class(OcuRush.Test.AdvanceDouble).Advance(.tSummary)
    Do $$$AssertStatusNotOK(tSC, "phase 2 stops when it cannot open the day")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ ##class(OcuRush.Test.AdvanceDouble).#FAILURE, "the double's error is returned: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Status, "raising", "the day stays raising")
    Do $$$AssertEquals(..SceneOf(tUid).Status, "raising", "the scene stays raising")
    Set tIssues = ##class(OcuRush.Test.Issues).IssuesOf(tUid)
    Do $$$AssertEquals(tIssues.%Size(), 1, "the product holds one issue")
    If tIssues.%Size() '= 1 Return
    Set tIssue = tIssues.%Get(0).uid
    Do $$$AssertEquals(##class(OcuRush.Test.Issues).Fingerprint().analyses, 2, "the double's process started the two analyses")
    Do ##class(OcuRush.Test.AdvanceDouble).Fail(0)
    Do ..MarkCallLog()
    Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceDouble).Raise(), "the rerun succeeds")
    Do $$$AssertEquals(..CallsTo("/api/SC/scbi/v1/runissueanalysis"), 0, "the rerun starts no analysis")
    Set tAgain = ##class(OcuRush.Test.Issues).IssuesOf(tUid)
    Do $$$AssertEquals(tAgain.%Size() _ "|" _ tAgain.%Get(0).uid, "1|" _ tIssue, "still one issue, with the same uid")
    Do $$$AssertEquals(##class(OcuRush.Test.Issues).Fingerprint().analyses, 2, "still two analyses")
    Do $$$AssertEquals(..SceneOf(tUid).Status _ "|" _ ..SceneOf(tUid).IssueId _ "|" _ ##class(OcuRush.Store.Game).Current().Status, "raised|" _ tIssue _ "|open", "the scene is raised and the day open")
    Do $$$AssertTrue(..AnalysesStarted(), "the issue's analyses have ended")
    Set tLast = ##class(OcuRush.Test.Issues).IssuesOf(tUid)
    Do $$$AssertEquals(tLast.%Size() _ "|" _ tLast.%Get(0).status, "1|open", "the issue is still open after its analysis failed")
    Set tState = ..State()
    Do ..MarkCallLog()
    Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceDouble).Raise(), "a further run succeeds")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "it sends nothing")
    Do $$$AssertEquals(..State(), tState, "it changes no row")
}

/// A world step that fails on its first quantity write, after its lots were inserted, fails the advance and rolls the whole
/// transaction back: the game is at day 0, <b>ready</b>, no game lot, event row or scene remains, the transaction level is as it was
/// and the fingerprint is the starting one but for the day's weather reading, written before phase 1. An event write that fails after the
/// world step succeeded rolls the step's lots back too. The retried day reads the reading that is there: the day keeps its one weather call,
/// and the product is asked for the reading only by the two advances' reads.
Method TestAFailedWorldStepRollsTheWholeAdvanceBack()
{
    Set tLevel = $TLevel
    Set tSC = ##class(OcuRush.Test.AdvanceStepDouble).Advance(.tSummary)
    Do $$$AssertStatusNotOK(tSC, "the advance fails")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ ##class(OcuRush.Test.WorldGatewayDouble).#FAILURE, "the world step's error is returned: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals($TLevel, tLevel, "the transaction level is as it was")
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "the world lock is released")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Date _ "|" _ tGame.Status, "0|2026-12-11|ready", "the game is at day 0, ready")
    Do $$$AssertEquals(..GameRows(), "0/0/0", "no game lot, event row or scene remains")
    Do $$$AssertEquals(##class(OcuRush.Engine.Snapshot).Differences(##class(OcuRush.Test.Issues).Fingerprint(), ##class(OcuRush.Engine.Snapshot).Starting()), "SC_Data.HumidityReading", "the fingerprint is the starting one but for the day's weather reading, which the advance wrote before phase 1 and a retried day reads again")
    Do ..PlanAndEvents(.tPlan, .tEvents)
    Set tEvent = tEvents.%Get(0)
    Set tEvent.uid = "BAD-1"
    Set tSC = ##class(OcuRush.Engine.Advance).Commit(tPlan, tEvents, .tRefusal)
    Do $$$AssertStatusNotOK(tSC, "phase 1 fails when the event write fails after the world step succeeded")
    Do $$$AssertEquals(tRefusal, "", "the failure is not a refusal")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "BAD-1", "the error names the event: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals($TLevel, tLevel, "the transaction level is as it was")
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "the world lock is released")
    Do $$$AssertEquals(..GameRows(), "0/0/0", "the world step's lots are rolled back with the rest")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Status, "0|ready", "the game is still at day 0, ready")
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tUid = "OCR-" _ tRun _ "-D1-humidity-1"
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.WeatherCall WHERE Run = ? AND Day = 1 AND Outcome = 'written'", tRun), 1, "the failed day left its one weather call, written")
    Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceDouble).Advance(.tRetry), "the retried day advances")
    Do $$$AssertEquals(tRetry.weather.uid, tUid, "it reads the day's reading that is there")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.WeatherCall WHERE Run = ?", tRun), 1, "the day keeps its one weather call row")
    Set tReads = ..Count("SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Run = ? AND Day = 1 AND Method = 'GET' AND EventUid = ? AND Path %STARTSWITH '/api/SC/scdata/v1/humidityreadings/'", tRun, tUid)
    Do $$$AssertEquals(tReads, 2, "the reading was read back once by each of the two advances, and no request wrote it again")
}

/// A game left <b>resetting</b>: the advance, and phase 1 with a plan made before, are refused with <b>reset-in-progress</b>. They write no lot,
/// event row or scene, send no call, and leave the lock free and the transaction level as it was.
Method TestTheAdvanceRefusesWhileAResetIsInProgress()
{
    Do ..PlanAndEvents(.tPlan, .tEvents)
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.ResetDouble).Reset(), "the double's reset stops")
    Do $$$AssertTrue(##class(OcuRush.Engine.Reset).InProgress(), "the game is left resetting")
    Set tLevel = $TLevel
    Do ..MarkCallLog()
    Set tSC = ##class(OcuRush.Engine.Advance).Advance(.tSummary)
    Do $$$AssertStatusNotOK(tSC, "the advance is refused")
    Do $$$AssertEquals(tSummary.refusal, "reset-in-progress", "with the code reset-in-progress")
    Set tSC = ##class(OcuRush.Engine.Advance).Commit(tPlan, tEvents, .tRefusal)
    Do $$$AssertStatusNotOK(tSC, "phase 1 is refused")
    Do $$$AssertEquals(tRefusal, "reset-in-progress", "with the same code, under the lock")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "no call was sent")
    Do $$$AssertEquals($TLevel, tLevel, "the transaction level is as it was")
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "the world lock is released")
    Do $$$AssertEquals(..GameRows(), "0/0/0", "no lot, event row or scene was written")
    Do $$$AssertTrue(##class(OcuRush.Engine.Reset).InProgress(), "the game is still resetting")
}

/// A game left <b>resetting</b> and an advance whose early check is passed over (the double): the plan is made, and phase 1 refuses
/// it under the lock with <b>reset-in-progress</b>, which reaches the summary of <method>Advance</method>; nothing is written, the
/// summary names no day, and the lock is free.
Method TestARefusalUnderTheLockReachesTheSummary()
{
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.ResetDouble).Reset(), "the double's reset stops")
    Do $$$AssertTrue(##class(OcuRush.Engine.Reset).InProgress(), "the game is left resetting")
    Do ##class(OcuRush.Test.AdvanceDouble).SkipEarlyCheck(1)
    Set tSC = ##class(OcuRush.Test.AdvanceDouble).Advance(.tSummary)
    Do ##class(OcuRush.Test.AdvanceDouble).SkipEarlyCheck(0)
    Do $$$AssertStatusNotOK(tSC, "the advance is refused")
    Do $$$AssertEquals(tSummary.refusal _ "|" _ tSummary.day, "reset-in-progress|", "the refusal under the lock is in the summary, which names no day")
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "the world lock is released")
    Do $$$AssertEquals(..GameRows(), "0/0/0", "no lot, event row or scene was written")
}

/// Phase 1 (<b>Commit</b>) with a plan and events made before: it sends no call to the product, leaves the world lock free, the
/// transaction level as it was, the game at day 1 <b>raising</b> and one scene <b>raising</b>; the world step and the event row are
/// written. Phase 1 again with the same plan is refused as <b>day-in-play</b> (the day is raising), and, once the day is settled, as
/// <b>game-moved-on</b>: the game is no longer at the plan's day minus 1.
Method TestPhaseOneRunsUnderTheLockAndCallsNoProductApi()
{
    Do ..PlanAndEvents(.tPlan, .tEvents)
    Set tLevel = $TLevel
    Do ..MarkCallLog()
    Set tSC = ##class(OcuRush.Engine.Advance).Commit(tPlan, tEvents, .tRefusal)
    Do $$$AssertStatusOK(tSC, "phase 1 succeeds")
    Do $$$AssertEquals(tRefusal, "", "with no refusal")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "phase 1 sent no call to the product")
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "the world lock is released")
    Do $$$AssertEquals($TLevel, tLevel, "the transaction level is as it was")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Date _ "|" _ tGame.Status, "1|2026-12-14|raising", "the game is at day 1, raising")
    Set tScene = ..SceneOf(tEvents.%Get(0).uid)
    Do $$$AssertEquals($Select($IsObject(tScene): tScene.Status, 1: "none"), "raising", "the scene is written, raising")
    Do $$$AssertEquals(..GameRows(), "16/1/1", "the world step's 16 lots, the event row and the scene are written")
    Set tSC = ##class(OcuRush.Engine.Advance).Commit(tPlan, tEvents, .tRefusal)
    Do $$$AssertStatusNotOK(tSC, "phase 1 again is refused")
    Do $$$AssertEquals(tRefusal, "day-in-play", "while the day is raising")
    Do $$$AssertEquals(..GameRows(), "16/1/1", "the refusal wrote nothing")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Raise(), "phase 2 finishes the day")
    Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceDouble).Settle(), "the double settles the day's scene at once")
    Set tSC = ##class(OcuRush.Engine.Advance).Commit(tPlan, tEvents, .tRefusal)
    Do $$$AssertStatusNotOK(tSC, "the plan of day 1 is refused once the game is at day 1")
    Do $$$AssertEquals(tRefusal, "game-moved-on", "with the code game-moved-on")
    Do $$$AssertEquals(..GameRows(), "16/1/1", "the refusal wrote nothing")
}

/// An advance at once after day 1 is refused as <b>day-in-play</b>. After 10 seconds the product still holds the issue <b>open</b>
/// (the double's analysis process does not exist, so the issue never reached the workflow), so the next advance settles the scene as
/// <b>failed</b>, with the plain message and one engine log row, <b>scene-not-taken-up</b>, and moves to day 2 and its scene. The seconds are the engine's own.
Method TestAnIssueNotAtWorkflowAfterTenSecondsFailsItsScene()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceNoSceneDouble).Advance(.tSummary), "day 1 advances")
    Set tSC = ##class(OcuRush.Test.AdvanceNoSceneDouble).Advance(.tToosoon)
    Do $$$AssertStatusNotOK(tSC, "an advance at once is refused")
    Do $$$AssertEquals(tToosoon.refusal, "day-in-play", "with the code day-in-play")
    Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Day, 1, "the game is still at day 1")
    Hang 11
    Set tSC = ##class(OcuRush.Test.AdvanceNoSceneDouble).Advance(.tNext)
    Do $$$AssertStatusOK(tSC, "after 10 seconds the advance goes on")
    Set tScene = ..SceneOf("OCR-" _ tRun _ "-D1-expiry-1")
    Do $$$AssertEquals(tScene.Status _ "|" _ tScene.Message, "failed|" _ ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#FAILEDTEXT), "the first scene failed with the plain message")
    Set tDamp = ..SceneOf("OCR-" _ tRun _ "-D1-humidity-1")
    Do $$$AssertEquals(tDamp.Status _ "|" _ tDamp.Message, "failed|" _ ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#FAILEDTEXT), "and so did the humidity scene")
    Set tRows = ..LogRows(##class(OcuRush.Engine.Advance).#SETTLESOURCE)
    If '$$$AssertEquals(tRows.%Size(), 2, "the engine log holds one row from the settle step for each scene") Return
    Do $$$AssertEquals(tRows.%Get(0).code _ "|" _ tRows.%Get(1).code _ "|" _ ..SubjectsOf(tRows), "scene-not-taken-up|scene-not-taken-up|" _ tScene.SceneId _ "," _ tDamp.SceneId, "each is the failure scene-not-taken-up of its scene")
    Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).run _ "|" _ tRows.%Get(0).day _ "|" _ tRows.%Get(1).kind _ "|" _ tRows.%Get(1).run _ "|" _ tRows.%Get(1).day, "failure|" _ tRun _ "|1|failure|" _ tRun _ "|1", "each is a failure of the run, on day 1")
    Do ..AssertLogHoldsNoPassword()
    Do $$$AssertEquals(tNext.refusal _ "|" _ tNext.day, "|2", "the advance moved to day 2")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Date _ "|" _ tGame.Status, "2|2026-12-15|open", "the game is at day 2, open")
}

/// Day 1 left <b>raising</b> by a phase 2 that failed at its last step: one call to <method>Advance</method> finishes day 1 and stops there (its
/// scene holds the product's issue and is no longer <b>raising</b>, the game is no longer <b>raising</b> and stays on day 1, and the answer is day 1);
/// the next call goes on to day 2; the product still holds one issue for day 1's event.
Method TestAnAdvanceFinishesADayLeftRaising()
{
    Set tUid = "OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-D1-expiry-1"
    Do ##class(OcuRush.Test.AdvanceDouble).Fail(1)
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.AdvanceDouble).Advance(), "phase 2 stops when it cannot open the day")
    Do ##class(OcuRush.Test.AdvanceDouble).Fail(0)
    Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Status _ "|" _ ..SceneOf(tUid).Status, "raising|raising", "day 1 is left raising, with its scene")
    Set tSC = ##class(OcuRush.Test.AdvanceDouble).Advance(.tSummary)
    Do $$$AssertStatusOK(tSC, "the next advance succeeds")
    Do $$$AssertEquals(tSummary.refusal, "", "with no refusal")
    Do $$$AssertEquals(tSummary.day _ "|" _ ##class(OcuRush.Store.Game).Current().Day, "1|1", "it finishes day 1 and stops there: the answer and the game are on day 1")
    Do $$$AssertEquals(tSummary.events.%Size() _ "|" _ tSummary.events.%Get(0).uid _ "|" _ tSummary.events.%Get(0).kind _ "|" _ tSummary.events.%Get(0).facts _ "|" _ tSummary.events.%Get(1).kind _ "|" _ tSummary.events.%Get(1).facts, "2|" _ tUid _ "|expiry||humidity|", "the answer holds the day's two events, with no facts")
    Set tScene = ..SceneOf(tUid)
    Do $$$AssertTrue((tScene.Status = "raised") || (tScene.Status = "failed"), "day 1's scene is raised or failed, not raising: " _ tScene.Status)
    Do $$$AssertNotEquals(tScene.IssueId, "", "day 1's scene holds the product's issue, so its phase 2 ran first")
    Do $$$AssertNotEquals(##class(OcuRush.Store.Game).Current().Status, "raising", "the game is not left raising")
    Do $$$AssertEquals(##class(OcuRush.Test.Issues).IssuesOf(tUid).%Size(), 1, "the product holds one issue for day 1's event")
    Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceDouble).Advance(.tNext), "the advance after it succeeds")
    Do $$$AssertEquals(tNext.refusal _ "|" _ tNext.day _ "|" _ ##class(OcuRush.Store.Game).Current().Day, "|2|2", "and goes on to day 2")
}

/// Advances the game to its next day, <var>day</var>, with <class>OcuRush.Test.AdvanceDouble</class> over the product's real analysis and a phase 2 that fails at its last step, so the day is
/// left <b>raising</b>; then waits for it as a play-through does (<method>OcuRush.Engine.PlayThrough.Ready</method>, which advances again so that the engine's own phase 2 finishes the day) and asserts
/// that the wait ends with no fault once every scene of the state reads <b>ready</b>, before the scene time (<parameter>OcuRush.Engine.Advance.SCENESECONDS</parameter>), with <b>reraised</b> of the
/// day's probe counting the advance again and the day's seconds recorded. Returns 1 when every assertion held.
Method RaisingDayIsWaitedFor(day As %Integer) As %Boolean
{
    Set tMark = ##class(OcuRush.Store.CallLog).LastId()
    Do ##class(OcuRush.Test.AdvanceDouble).RealAnalysis(1)
    Do ##class(OcuRush.Test.AdvanceDouble).Fail(1)
    Set tSC = ##class(OcuRush.Test.AdvanceDouble).Advance()
    Do ##class(OcuRush.Test.AdvanceDouble).Fail(0)
    Do ##class(OcuRush.Test.AdvanceDouble).RealAnalysis(0)
    Set tHeld = $$$AssertStatusNotOK(tSC, "phase 2 stops when it cannot open the day")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Set tHeld = $$$AssertEquals(tGame.Day _ "|" _ tGame.Status, day _ "|raising", "day " _ day _ " is left raising") && tHeld
    Set tRecord = {"run": (##class(OcuRush.Engine.Reset).Run()), "advance": []}
    Set tDay = {"day": (day), "readySeconds": "", "scenes": []}
    Set tFault = ##class(OcuRush.Engine.PlayThrough).Ready(day, tRecord, tDay, $ClassMethod(##class(OcuRush.Engine.PlayThrough).#COUNTER, "Now"), tMark, "", .tReply)
    If '$$$AssertEquals(tFault, "", "the play-through's wait for day " _ day _ " ends with no fault") Return 0
    Set tStates = "", tIter = tReply.state.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        Set tStates = tStates _ $Select(tStates = "": "", 1: ",") _ tScene.status
    }
    Set tHeld = $$$AssertEquals(tStates, "ready,ready", "both scenes of day " _ day _ " read ready: " _ tStates) && tHeld
    Set tHeld = $$$AssertTrue(tDay.probe.reraised >= 1, "the advance again is counted: " _ tDay.probe.%ToJSON()) && tHeld
    Set tHeld = $$$AssertTrue((tDay.readySeconds '= "") && (tDay.readySeconds < ##class(OcuRush.Engine.Advance).#SCENESECONDS), "the day was ready before the scene time: " _ tDay.readySeconds _ " s") && tHeld
    Set tHeld = $$$AssertEquals(tRecord.advance.%Size(), 1, "the day's seconds are recorded") && tHeld
    Return tHeld
}

/// Day 1 left <b>raising</b> by a phase 2 that failed at its last step: the play-through's wait advances again and the day is ready before the scene time, with the advance again counted
/// (<method>RaisingDayIsWaitedFor</method>).
Method TestThePlayThroughAdvancesAgainWhileASceneIsRaising()
{
    Do ..RaisingDayIsWaitedFor(1)
}

/// The season's last day left <b>raising</b> by a phase 2 that failed at its last step: the advance again that <method>OcuRush.Engine.PlayThrough.Ready</method> makes finishes the day's phase 2 and is then refused
/// <b>season-over</b>, which the wait takes as it takes <b>day-in-play</b>: it ends with no fault once every scene of day 3 reads <b>ready</b>, before the scene time, and its probe counts the advance again
/// (<method>RaisingDayIsWaitedFor</method>); an advance after it is refused <b>season-over</b>. Days 1 and 2 advance with <class>OcuRush.Test.AdvanceDouble</class>, whose scene time of 0 fails an earlier
/// day's scene that is not ready at once, as <method>TestTheSeasonEndsAfterItsLastDay</method> does.
Method TestThePlayThroughAcceptsTheSeasonOverRefusalOnTheLastDay()
{
    For tDay = 1:1:2 {
        Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceDouble).Advance(), "day " _ tDay _ " advances")
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes(), "the cubes are synchronized after day " _ tDay)
    }
    If '..RaisingDayIsWaitedFor(3) Return
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Turn).Advance(.tAgain), "an advance after the last day is refused")
    Do $$$AssertEquals(tAgain.refusal, "season-over", "with the code season-over")
}

/// Day 1 advanced by the class <var>class</var> (the engine's own by default), with its scene <b>raised</b> and holding the product's
/// issue; returns the scene's id.
Method AdvancedDayOne(class As %String = {..#STEP}) As %String
{
    Set tUid = "OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-D1-expiry-1"
    Do $$$AssertStatusOK($ClassMethod(class, "Advance"), "day 1 advances")
    Set tScene = ..SceneOf(tUid)
    Do $$$AssertEquals($Select($IsObject(tScene): tScene.Status _ "|" _ (tScene.IssueId '= ""), 1: "none"), "raised|1", "day 1's scene is raised and holds an issue")
    Return tUid
}

/// Moves the time the scene <var>uid</var> was raised by <var>seconds</var> (negative: earlier), as if the scene had been raised
/// that much sooner or later on the elapsed-time counter.
Method ShiftRaisedAt(uid As %String, seconds As %Numeric)
{
    Set tScene = ..SceneOf(uid)
    Set tScene.RaisedAt = tScene.RaisedAt + seconds
    Do $$$AssertStatusOK(tScene.%Save(), "the scene's time is stored")
}

/// A <b>raised</b> scene whose issue the product took into its workflow, which the scene process makes it do by sending its task, is
/// <b>ready</b> once it is settled, with no message and well within 10 seconds: day 1 is advanced by the engine's own class, whose
/// analysis service is the scene process, and settling every 0.1 second makes the scene ready within 3 seconds, with the issue at
/// <b>workflow</b>.
Method TestASceneWhoseIssueReachedTheWorkflowIsReady()
{
    Set tUid = ..AdvancedDayOne()
    Set tIssue = ..SceneOf(tUid).IssueId
    For i = 1:1:30 {
        Hang 0.1
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Settle(), "settling succeeds")
        If ..SceneOf(tUid).Status '= "raised" Quit
    }
    Set tScene = ..SceneOf(tUid)
    Do $$$AssertEquals(tScene.Status _ "|" _ tScene.Message, "ready|", "the scene is ready, with no message")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("issues", tIssue, .tRecord), "the issue is read")
    Do $$$AssertEquals(tRecord.status, "workflow", "the product holds the issue at the workflow")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Settle(), "settling a ready scene succeeds")
    Do $$$AssertEquals(..SceneOf(tUid).Status, "ready", "a ready scene stays ready")
}

/// A <b>raised</b> scene whose issue the product took into its workflow is <b>ready</b> when it is settled, though more than 10 seconds
/// have passed since phase 2 found the issue: the workflow check comes before the time limit. Day 1 is advanced by the engine's own
/// class; the product's status task is run (not <method>Settle</method>) until the issue is at <b>workflow</b>, with the scene still
/// <b>raised</b>; then the scene's time is moved 11 seconds back.
Method TestAReadySceneIsNotFailedPastTenSeconds()
{
    Set tUid = ..AdvancedDayOne()
    Do $$$AssertEquals(..StampUntilWorkflow(..SceneOf(tUid).IssueId), "workflow", "the product holds the issue at the workflow")
    Do $$$AssertEquals(..SceneOf(tUid).Status, "raised", "the scene is still raised, since nothing settled it")
    Do ..ShiftRaisedAt(tUid, -11)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Settle(), "settling succeeds")
    Set tScene = ..SceneOf(tUid)
    Do $$$AssertEquals(tScene.Status _ "|" _ tScene.Message, "ready|", "the scene is ready, not failed, with no message")
}

/// A <b>raised</b> scene whose time is more than 10 seconds back and whose issue is gone from the product is <b>failed</b> with the
/// plain message when it is settled.
Method TestASceneWhoseIssueIsGoneFails()
{
    Set tUid = ..AdvancedDayOne(..#NOSCENE)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("issues", ..SceneOf(tUid).IssueId), "the issue is deleted")
    Do ..ShiftRaisedAt(tUid, -11)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Settle(), "settling succeeds though the issue is gone")
    Set tScene = ..SceneOf(tUid)
    Do $$$AssertEquals(tScene.Status _ "|" _ tScene.Message, "failed|" _ ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#FAILEDTEXT), "the scene failed with the plain message")
    Do ..AssertSettleRow(tUid, ##class(OcuRush.Engine.Reset).Run(), "scene-not-taken-up")
}

/// A <b>raised</b> scene whose time is more than 10 seconds back and whose issue is at a status other than <b>open</b> and <b>workflow</b>
/// (here <b>closed</b>) is <b>failed</b> with the plain message when it is settled.
Method TestASceneWhoseIssueIsClosedFails()
{
    Set tUid = ..AdvancedDayOne(..#NOSCENE)
    Set tIssue = ..SceneOf(tUid).IssueId
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).PatchRecord("issues", tIssue, {"status": "closed"}), "the issue is closed")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("issues", .tFound, 1000, , {"uid": (tIssue)}), "the issue is listed")
    Do $$$AssertEquals($Select(tFound.%Size() = 1: tFound.%Get(0).status, 1: ""), "closed", "the product holds the issue closed")
    Do ..ShiftRaisedAt(tUid, -11)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Settle(), "settling succeeds")
    Set tScene = ..SceneOf(tUid)
    Do $$$AssertEquals(tScene.Status _ "|" _ tScene.Message, "failed|" _ ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#FAILEDTEXT), "the scene failed with the plain message")
    Do ..AssertSettleRow(tUid, ##class(OcuRush.Engine.Reset).Run(), "scene-not-taken-up")
}

/// Runs the product's status task every 0.1 second, at most 60 times, until the list of issues shows the issue <var>issue</var> at
/// <b>workflow</b>; returns the status the list showed last. Nothing settles a scene meanwhile.
Method StampUntilWorkflow(issue As %String) As %String
{
    Set tStatus = ""
    For i = 1:1:60 {
        Do $$$AssertStatusOK(##class(OcuRush.Product.Analysis).StampAnalyses(), "the product's status task runs")
        Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("issues", .tFound, 1000, , {"uid": (issue)}), "the issue is listed")
        Set tStatus = $Select(tFound.%Size() = 1: tFound.%Get(0).status, 1: "")
        If tStatus = "workflow" Quit
        Hang 0.1
    }
    Return tStatus
}

/// Gives the stored row of the scene <var>uid</var> the status <var>status</var> by SQL, as another process would, and leaves any object
/// of the scene that this process holds as it was.
Method SetStoredStatus(uid As %String, status As %String)
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = ? WHERE SceneId = ?", status, uid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "another process makes the scene " _ status)
}

/// The status of the stored row of the scene <var>uid</var>, read by SQL.
ClassMethod StoredStatus(uid As %String) As %String
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Status FROM OcuRush_Store.Scene WHERE SceneId = ?", uid)
    Return $Select(tRS.%Next(): tRS.%GetData(1), 1: "")
}

/// Marking a scene reads its row again under the lock: a scene that this process holds as it read it, <b>raised</b>, and whose row
/// another process made <b>failed</b> after that read, is not made <b>ready</b> when it is settled with its issue at the workflow; the row
/// keeps <b>failed</b>.
Method TestASceneChangedAfterItWasReadIsNotMarkedReady()
{
    Set tUid = ..AdvancedDayOne()
    Do $$$AssertEquals(..StampUntilWorkflow(..SceneOf(tUid).IssueId), "workflow", "the product holds the issue at the workflow")
    Set tHeld = ..SceneOf(tUid)
    Do $$$AssertEquals(tHeld.Status, "raised", "this process holds the scene as raised")
    Do ..SetStoredStatus(tUid, "failed")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Settle(), "settling succeeds")
    Kill tHeld
    Do $$$AssertEquals(..StoredStatus(tUid), "failed", "the row keeps the status the other process gave it")
}

/// The same for a failure: a scene more than 10 seconds old whose issue is not at the workflow, held by this process as it read it,
/// <b>raised</b>, and whose row another process made <b>ready</b> after that read, is not made <b>failed</b> when it is settled.
Method TestASceneChangedAfterItWasReadIsNotMarkedFailed()
{
    Set tUid = ..AdvancedDayOne(..#NOSCENE)
    Do ..ShiftRaisedAt(tUid, -11)
    Set tHeld = ..SceneOf(tUid)
    Do $$$AssertEquals(tHeld.Status, "raised", "this process holds the scene as raised")
    Do ..SetStoredStatus(tUid, "ready")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Settle(), "settling succeeds")
    Kill tHeld
    Do $$$AssertEquals(..StoredStatus(tUid), "ready", "the row keeps the status the other process gave it")
    Do $$$AssertEquals(..LogRows(##class(OcuRush.Engine.Advance).#SETTLESOURCE).%Size(), 0, "and no engine log row says that the scene failed")
}

/// A <b>raised</b> scene whose stored time is ahead of the elapsed-time counter (the counter was restarted) and whose issue is still
/// <b>open</b> is <b>failed</b> when it is settled; the same scene with a time just taken stays <b>raised</b>.
Method TestACounterThatWasRestartedFailsAnOpenScene()
{
    Set tUid = ..AdvancedDayOne(..#NOSCENE)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Settle(), "settling at once succeeds")
    Do $$$AssertEquals(..SceneOf(tUid).Status, "raised", "a scene younger than 10 s stays raised")
    Do ..ShiftRaisedAt(tUid, 100000)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Settle(), "settling with a time ahead of the counter succeeds")
    Set tScene = ..SceneOf(tUid)
    Do $$$AssertEquals(tScene.Status _ "|" _ tScene.Message, "failed|" _ ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#FAILEDTEXT), "the scene failed with the plain message")
    Do ..AssertSettleRow(tUid, ##class(OcuRush.Engine.Reset).Run(), "scene-not-taken-up")
}

/// A <b>raised</b> scene whose time is more than 10 seconds back and whose issue cannot be read (a read that fails with no 404,
/// here a uid the gateway refuses to send) is not failed: settling returns the read's error and the scene stays <b>raised</b>.
Method TestASceneWhoseIssueCannotBeReadStaysRaised()
{
    Set tUid = ..AdvancedDayOne(..#NOSCENE)
    Set tScene = ..SceneOf(tUid)
    Set tScene.IssueId = "not a uid"
    Do $$$AssertStatusOK(tScene.%Save(), "the scene's issue is made unreadable")
    Do ..ShiftRaisedAt(tUid, -11)
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Advance).Settle(), "settling returns the read's error")
    Set tScene = ..SceneOf(tUid)
    Do $$$AssertEquals(tScene.Status _ "|" _ tScene.Message, "raised|", "the scene stays raised, with no message")
}

/// With no game row an advance is refused as <b>no-game</b>: it writes no game row, lot, event row or scene, sends no call and
/// leaves the world lock free.
Method TestTheAdvanceRefusesWhenThereIsNoGame()
{
    Do $$$AssertStatusOK(##class(OcuRush.Store.Game).%DeleteId(##class(OcuRush.Store.Game).Current().%Id()), "the game row is removed")
    Do $$$AssertEquals($IsObject(##class(OcuRush.Store.Game).Current()), 0, "there is no game row")
    Do ..MarkCallLog()
    Set tSC = ##class(OcuRush.Engine.Advance).Advance(.tSummary)
    Do $$$AssertStatusNotOK(tSC, "the advance is refused")
    Do $$$AssertEquals(tSummary.refusal, "no-game", "with the code no-game")
    Do $$$AssertEquals($IsObject(##class(OcuRush.Store.Game).Current()), 0, "no game row was written")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "no call was sent")
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "the world lock is free")
    Do $$$AssertEquals(..GameRows(), "0/0/0", "no lot, event row or scene was written")
}

/// Phase 1 with a plan of another run whose day is the game's day plus 1 is refused as <b>game-moved-on</b> under the lock: it
/// writes no lot, event row or scene, leaves the game at day 0, <b>ready</b>, the world lock free and the transaction level as it was; the
/// engine log holds one refusal row, <b>game-moved-on</b>, from <b>Commit</b>, though the refusal was decided inside the rolled-back transaction.
Method TestPhaseOneRefusesAPlanOfAnotherRun()
{
    Do ..PlanAndEvents(.tPlan, .tEvents)
    Set tPlan.run = tPlan.run + 1
    Set tLevel = $TLevel
    Set tSC = ##class(OcuRush.Engine.Advance).Commit(tPlan, tEvents, .tRefusal)
    Do $$$AssertStatusNotOK(tSC, "phase 1 is refused")
    Do $$$AssertEquals(tRefusal, "game-moved-on", "with the code game-moved-on")
    Do $$$AssertEquals($TLevel, tLevel, "the transaction level is as it was")
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "the world lock is free")
    Do $$$AssertEquals(..GameRows(), "0/0/0", "no lot, event row or scene was written")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Status, "0|ready", "the game is still at day 0, ready")
    Set tLog = ..LogRows("OcuRush.Engine.Advance:Commit")
    Do $$$AssertEquals(tLog.%Size(), 1, "the engine log holds one row from phase 1 once it has returned: " _ ..RowCodes(tLog))
    Set tRow = tLog.%Get(0)
    Do $$$AssertEquals(tRow.kind _ "|" _ tRow.code _ "|" _ tRow.run _ "|" _ tRow.day, "refusal|game-moved-on|" _ tPlan.run _ "|" _ tPlan.day, "it is the refusal game-moved-on, with the plan's run and day")
    Do $$$AssertTrue(tRow.text [ "moved on", "with the refusal's words")
    Do ..AssertLogHoldsNoPassword()
}

/// Phase 1 reads the game row again under the lock: with the game held by this process as it read it, at day 0, and its row moved to
/// day 1 by another process after that read, phase 1 with a plan for day 1 is refused as <b>game-moved-on</b> and writes no lot, event
/// row or scene.
Method TestPhaseOneReadsTheGameAgainUnderTheLock()
{
    Do ..PlanAndEvents(.tPlan, .tEvents)
    Set tHeld = ##class(OcuRush.Store.Game).Current()
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Day = 1 WHERE ID = ?", tHeld.%Id())
    Do $$$AssertEquals(tRS.%ROWCOUNT _ "|" _ tHeld.Day, "1|0", "another process moves the game to day 1 while this one holds it at day 0")
    Set tSC = ##class(OcuRush.Engine.Advance).Commit(tPlan, tEvents, .tRefusal)
    Do $$$AssertStatusNotOK(tSC, "phase 1 is refused")
    Do $$$AssertEquals(tRefusal, "game-moved-on", "with the code game-moved-on")
    Do $$$AssertEquals(..GameRows(), "0/0/0", "no lot, event row or scene was written")
}

/// Phase 2 stopped before it opened the day after it started the scene process's analysis (a double whose analysis service is the
/// engine's own and whose last step fails), run again while the product answers the read of the issue with HTTP 500 (the analysis runs
/// the scene process): the rerun succeeds, starts no second analysis, raises the scene with its issue and opens the day.
Method TestRerunningPhaseTwoWhileTheSceneProcessRunsStartsNoSecondAnalysis()
{
    Set tUid = "OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-D1-expiry-1"
    Do ##class(OcuRush.Test.AdvanceSceneDouble).Fail(1)
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.AdvanceSceneDouble).Advance(), "phase 2 stops when it cannot open the day")
    Do ##class(OcuRush.Test.AdvanceSceneDouble).Fail(0)
    Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Status _ "|" _ ..SceneOf(tUid).Status, "raising|raising", "day 1 is left raising, with its scene")
    Set tIssues = ##class(OcuRush.Test.Issues).IssuesOf(tUid)
    Do $$$AssertEquals(tIssues.%Size(), 1, "the product holds one issue")
    If tIssues.%Size() '= 1 Return
    Set tIssue = tIssues.%Get(0).uid
    Set tHttp = 0
    For i = 1:1:50 {
        Set tSC = ##class(OcuRush.Product.Dataset).GetRecord("issues", tIssue, .tRecord, , .tHttp)
        If tHttp = 500 Quit
        Hang 0.1
    }
    Do $$$AssertEquals(tHttp, 500, "the product answers the read of the issue with 500 while the scene process runs its analysis")
    Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceSceneDouble).Raise(), "the rerun succeeds")
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).AnalysisCount(), 2, "it starts no second analysis of either scene")
    Do $$$AssertEquals(..SceneOf(tUid).Status _ "|" _ ..SceneOf(tUid).IssueId _ "|" _ ##class(OcuRush.Store.Game).Current().Status, "raised|" _ tIssue _ "|open", "the scene is raised with its issue and the day is open")
}

/// With a settle step that is immediate, three days advance in turn (the cubes synchronized after each, as phase 2 does), each with one expiry event led by the day's crossing lot (PART010,
/// 1,804 units, 20 days left; PART012, 762, 21; PART011, 164, 21) and its scene (<b>expiry-whole-lot</b> on day 1,
/// <b>expiry-short-dated</b> on days 2 and 3), and, on days 2 and 3, one supplier event with its scene <b>supplier-late-truck</b>; the next advance is refused as <b>season-over</b> and sends only the settle's issue
/// reads (one for each scene of day 3), no read of the world.
Method TestTheSeasonEndsAfterItsLastDay()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tContent = $ListBuild("expiry-whole-lot", "expiry-short-dated", "expiry-short-dated")
    Set tLeads = $ListBuild("PART010|1804|20", "PART012|762|21", "PART011|164|21")
    For tDay = 1:1:3 {
        Set tSC = ##class(OcuRush.Test.AdvanceDouble).Advance(.tSummary)
        Do $$$AssertStatusOK(tSC, "day " _ tDay _ " advances")
        If $$$ISERR(tSC) Return
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes(), "the cubes are synchronized after day " _ tDay)
        Set tFacts = {}, tKinds = ""
        Set tEvents = tSummary.events.%GetIterator()
        While tEvents.%GetNext(, .tEvent) {
            Set tKinds = tKinds _ $Select(tKinds = "": "", 1: ",") _ tEvent.kind
            If tEvent.kind = "expiry" Set tFacts = {}.%FromJSON(tEvent.facts.%ToJSON())
        }
        Do $$$AssertEquals(tKinds _ "|" _ tFacts.item _ "|" _ tFacts.units _ "|" _ tFacts.daysLeft, $Select(tDay = 1: "expiry,humidity", 1: "supplier,expiry") _ "|" _ $List(tLeads, tDay), "day " _ tDay _ " has its events, the expiry event led by its crossing lot, and the humidity event on the damp day 1")
        Set tScene = ..SceneOf("OCR-" _ tRun _ "-D" _ tDay _ "-expiry-1")
        Do $$$AssertEquals($Select($IsObject(tScene): tScene.ContentId _ "|" _ tScene.Status, 1: "none"), $List(tContent, tDay) _ "|raised", "day " _ tDay _ " has its scene, raised")
        Set tScene = ..SceneOf("OCR-" _ tRun _ "-D" _ tDay _ "-supplier-1")
        Do $$$AssertEquals($Select($IsObject(tScene): tScene.ContentId _ "|" _ tScene.Status, 1: "none"), $Select(tDay = 1: "none", 1: "supplier-late-truck|raised"), "day " _ tDay _ " has its supplier scene, raised, from day 2 on")
        Set tScene = ..SceneOf("OCR-" _ tRun _ "-D" _ tDay _ "-humidity-1")
        Do $$$AssertEquals($Select($IsObject(tScene): tScene.ContentId _ "|" _ tScene.Status, 1: "none"), $Select(tDay = 1: "humidity-damp-air|raised", 1: "none"), "day " _ tDay _ " has its humidity scene, raised, on the damp day 1 only")
    }
    Do ..MarkCallLog()
    Set tSC = ##class(OcuRush.Test.AdvanceDouble).Advance(.tSummary)
    Do $$$AssertStatusNotOK(tSC, "the advance after the last day is refused")
    Do $$$AssertEquals(tSummary.refusal, "season-over", "with the code season-over")
    Do $$$AssertEquals(..CallLogRowsSince().%Size() _ "|" _ ..CallsTo("/api/SC/scdata/v1/issues?"), "2|2", "the only calls are the settle's reads of the issues of day 3's two scenes")
    Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Day, 3, "the game stays at day 3")
}

/// The same day gives the same event in two games: after a new game, day 1 writes an event row (kind, day, date, payload) and a scene
/// (content id, kind, day) equal to the first game's once <b>OCR-&lt;run&gt;-</b> is normalized, and the second game has another run.
Method TestTheSameDayGivesTheSameEventInTwoGames()
{
    Set tFirstRun = ##class(OcuRush.Engine.Reset).Run()
    Set tFirst = ..DayOne()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).NewGame(.tRun), "a new game starts")
    Do $$$AssertEquals(tRun, tFirstRun + 1, "it has the next run")
    Set tSecond = ..DayOne()
    Do $$$AssertTrue(tFirst '= "", "the first game's day was read: " _ tFirst)
    Do $$$AssertEquals(tSecond, tFirst, "the second game's day 1 equals the first's")
}

/// Phase 1 committed for day 1 (the scene is <b>raising</b>, with no issue yet); returns the scene's id.
Method CommittedDayOne() As %String
{
    Do ..PlanAndEvents(.tPlan, .tEvents)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Commit(tPlan, tEvents, .tRefusal), "phase 1 commits day 1")
    Return tEvents.%Get(0).uid
}

/// Writes a second issue for the event <var>uid</var>, raised by a trigger that is not the KPI, through the documented data API;
/// the reset deletes it with the game's issues.
Method WriteSecondIssue(uid As %String)
{
    Set tBody = {"uid": ($System.Util.CreateGUID()), "triggerType": "KPI", "triggerObjectId": "OcuRushOther", "impactedObjectType": "RushEvent", "impactedObjectId": (uid), "status": "open", "severity": 2}
    Do $$$AssertStatusOK(##class(OcuRush.Test.GatewayOpenDouble).Rest("POST", ..#DATAPATH _ "issues", tBody, , {"run": (##class(OcuRush.Engine.Reset).Run())}), "a second issue for the event is written")
}

/// The subjects of <var>rows</var> (of <method>OcuRush.Test.GameCase.LogRows</method>), sorted and comma separated; an empty subject is <b>(none)</b>.
ClassMethod SubjectsOf(rows As %DynamicArray) As %String
{
    Kill tSubject
    Set tIter = rows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tSubject($Select(tRow.subject = "": "(none)", 1: tRow.subject)) = ""
    }
    Set tText = "", tKey = ""
    For {
        Set tKey = $Order(tSubject(tKey))
        Quit:tKey=""
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tKey
    }
    Return tText
}

/// The one engine log row of the scene <var>uid</var> of run <var>run</var> that <method>OcuRush.Engine.Advance.Settle</method> wrote, day 1: a
/// <b>failure</b> with the code <var>code</var> and no password in it.
Method AssertSettleRow(uid As %String, run As %Integer, code As %String)
{
    Set tRows = ..LogRows(##class(OcuRush.Engine.Advance).#SETTLESOURCE)
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one row from the settle step")
    If tRows.%Size() '= 1 Return
    Set tRow = tRows.%Get(0)
    Do $$$AssertEquals(tRow.kind _ "|" _ tRow.code _ "|" _ tRow.run _ "|" _ tRow.day _ "|" _ tRow.subject, "failure|" _ code _ "|" _ run _ "|1|" _ uid, "it is the failure " _ code _ " of the scene, with the run and the day")
    Do ..AssertLogHoldsNoPassword()
}

/// What follows a scene that phase 2 could not get going and that stayed <b>raising</b> with the game <b>raising</b>: settling at once changes
/// nothing; with its time moved 11 seconds back, the scene is <b>failed</b> with <parameter>OcuRush.Engine.Advance.NOISSUETEXT</parameter> and one
/// <b>scene-not-raised</b> row names the run, day 1 and the scene, and <method>OcuRush.Engine.Advance.Advance</method> reaches day 2. With
/// <var>byAdvance</var> 0 a call of <method>OcuRush.Engine.Advance.Settle</method> fails the scene and opens the game before the advance, which reaches day 2; with 1 an
/// advance within the scene time, which finds the day <b>raising</b> with its scene still live, is refused <b>day-in-play</b> and answers no day, and after the
/// scene time the advance's own settle step fails the scene, with nothing settled before it, and, as it found the day <b>raising</b>, it stops at day 1
/// (answers it with no refusal and plans nothing), so a second advance reaches day 2.
Method AssertFailsAfterTheSceneTime(uid As %String, byAdvance As %Boolean = 0)
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tState = ..State()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Settle(), "settling at once succeeds")
    Do $$$AssertEquals(..State(), tState, "settling within the scene time changes nothing")
    Do $$$AssertEquals(..LogRows(##class(OcuRush.Engine.Advance).#SETTLESOURCE).%Size(), 0, "and writes no row")
    If byAdvance {
        Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Advance).Advance(.tLive), "an advance while the day is raising and its scene is live is refused")
        Set tGame = ##class(OcuRush.Store.Game).Current()
        Do $$$AssertEquals(tLive.refusal _ "|" _ tLive.day _ "|" _ tGame.Day _ "|" _ tGame.Status, "day-in-play||1|raising", "day-in-play: no day is answered and the game stays on day 1, raising")
    }
    Do ..ShiftRaisedAt(uid, -11)
    If 'byAdvance {
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Settle(), "settling after the scene time succeeds")
        Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Status, "open", "the game is open")
        Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "the world lock is released")
    }
    If byAdvance {
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Advance(.tFinished), "the advance fails the scene and finishes day 1")
        Do $$$AssertEquals(tFinished.refusal _ "|" _ tFinished.day _ "|" _ ##class(OcuRush.Store.Game).Current().Day, "|1|1", "it answers day 1 with no refusal, and the game stays on day 1")
    }
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Advance(.tSummary), "the advance goes on")
    Do $$$AssertEquals(tSummary.refusal _ "|" _ tSummary.day, "|2", "to day 2")
    Set tScene = ..SceneOf(uid)
    Do $$$AssertEquals(tScene.Status _ "|" _ tScene.IssueId _ "|" _ tScene.Message, "failed||" _ ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#NOISSUETEXT), "the scene failed with the plain message and holds no issue")
    Do ..AssertSettleRow(uid, tRun, "scene-not-raised")
}

/// A day of two scenes of which phase 2 finds the issue of one only: the second scene, written by SQL beside the first with its phase 1 time, has no event, so the
/// product holds no issue for it. Phase 2 returns OK, gives the first scene its issue and the status <b>raised</b>, leaves the second <b>raising</b>
/// and the game <b>raising</b>, and logs one <b>raise-error</b> row of the second. Once the second scene's time has passed, settling fails it alone
/// with <parameter>OcuRush.Engine.Advance.NOISSUETEXT</parameter>, opens the game and leaves the first scene with its issue, not failed.
Method TestPhaseTwoGivesTheScenesItFoundTheirIssueAndOpensTheDayOnlyWhenNoneIsLeftRaising()
{
    Set tUid = ..CommittedDayOne(), tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tOther = "OCR-" _ tRun _ "-D1-expiry-9"
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO OcuRush_Store.Scene (SceneId, ContentId, Kind, Run, Day, Status, RaisedAt) VALUES (?, ?, 'expiry', ?, 1, 'raising', ?)", tOther, ..SceneOf(tUid).ContentId, tRun, ..SceneOf(tUid).RaisedAt)
    Do $$$AssertEquals(tRS.%SQLCODE, 0, "a second scene of day 1 is written, with no event")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Raise(), "phase 2 returns OK")
    Set tIssue = ..SceneOf(tUid).IssueId
    Do $$$AssertEquals(..SceneOf(tUid).Status _ "|" _ (tIssue '= ""), "raised|1", "the first scene is raised with its issue")
    Do $$$AssertEquals(..SceneOf(tOther).Status _ "|" _ ..SceneOf(tOther).IssueId _ "|" _ ##class(OcuRush.Store.Game).Current().Status, "raising||raising", "the second scene and the day stay raising")
    Set tRows = ..LogRows(##class(OcuRush.Engine.Advance).#RAISESOURCE)
    Do $$$AssertEquals(tRows.%Size() _ "|" _ $Select(tRows.%Size() = 1: tRows.%Get(0).subject, 1: ""), "1|" _ tOther, "one raise-error row names the second scene")
    Do ..ShiftRaisedAt(tOther, -11)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Settle(), "settling after the second scene's time succeeds")
    Do $$$AssertEquals(..SceneOf(tOther).Status _ "|" _ ..SceneOf(tOther).Message, "failed|" _ ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#NOISSUETEXT), "the second scene failed with the plain message")
    Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Status, "open", "the game is open")
    Set tStatus = ..SceneOf(tUid).Status
    Do $$$AssertTrue(((tStatus = "raised") || (tStatus = "ready")) && (..SceneOf(tUid).IssueId = tIssue), "the first scene keeps its issue and is not failed: " _ tStatus)
    Do ..AssertSettleRow(tOther, tRun, "scene-not-raised")
}

/// The product holds two issues for a scene (one of them raised by the KPI in phase 2, one written before): phase 2 returns OK, takes neither
/// issue as the scene's, logs one <b>raise-error</b> row that names the scene and the count, and leaves the scene and the game
/// <b>raising</b>. Once the scene time has passed, the advance alone fails the scene and reaches day 2 (<method>AssertFailsAfterTheSceneTime</method>).
Method TestTwoIssuesForOneSceneLeaveItRaisingUntilTheSceneTime()
{
    Set tUid = ..CommittedDayOne()
    Do ..WriteSecondIssue(tUid)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Raise(), "phase 2 returns OK")
    Do $$$AssertEquals(##class(OcuRush.Test.Issues).IssuesOf(tUid).%Size(), 2, "the product holds the two issues")
    Set tScene = ..SceneOf(tUid)
    Do $$$AssertEquals(tScene.Status _ "|" _ tScene.IssueId _ "|" _ ##class(OcuRush.Store.Game).Current().Status, "raising||raising", "the scene holds no issue and the day stays raising")
    Set tRows = ..LogRows(##class(OcuRush.Engine.Advance).#RAISESOURCE)
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one row from phase 2")
    If tRows.%Size() = 1 {
        Set tRow = tRows.%Get(0)
        Do $$$AssertEquals(tRow.kind _ "|" _ tRow.code _ "|" _ tRow.subject _ "|" _ tRow.day, "failure|raise-error|" _ tUid _ "|1", "it is the failure raise-error of the scene")
        Do $$$AssertTrue(tRow.text [ "holds 2 issues", "it names the count")
    }
    Do ..AssertFailsAfterTheSceneTime(tUid, 1)
}

/// The product holds no issue for a scene (its event row is gone, so the KPI raises nothing): phase 2 returns OK, logs one <b>raise-error</b> row
/// of the scene, and leaves the scene and the game <b>raising</b>, with no issue. Settling changes nothing until the scene time has passed; then the
/// scene is <b>failed</b> with <parameter>OcuRush.Engine.Advance.NOISSUETEXT</parameter>, the game is open, one <b>scene-not-raised</b> row names the run, day 1
/// and the scene, and the advance reaches day 2.
Method TestASceneWithNoIssueFailsAfterTheSceneTimeAndTheDayGoesOn()
{
    Set tUid = ..CommittedDayOne()
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("rushevents", tUid), "the event row is deleted")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Raise(), "phase 2 returns OK")
    Set tScene = ..SceneOf(tUid)
    Do $$$AssertEquals(tScene.Status _ "|" _ tScene.IssueId _ "|" _ ##class(OcuRush.Store.Game).Current().Status, "raising||raising", "the scene holds no issue and the day stays raising")
    Set tRows = ..LogRows(##class(OcuRush.Engine.Advance).#RAISESOURCE)
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one row from phase 2")
    If tRows.%Size() = 1 Do $$$AssertEquals(tRows.%Get(0).code _ "|" _ tRows.%Get(0).subject, "raise-error|" _ tUid, "it is the failure raise-error of the scene")
    Do ..AssertFailsAfterTheSceneTime(tUid)
}

/// A scene of a kind that no KPI definition names (<b>test-kind</b>, set by SQL after phase 1): phase 2 returns OK, writes one <b>raise-error</b> row that
/// names the kind and the run and day, and leaves the scene and the game <b>raising</b>, with no issue for it.
Method TestAProductErrorInPhaseTwoIsLoggedAndNotReturned()
{
    Set tUid = ..CommittedDayOne()
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Kind = 'test-kind' WHERE SceneId = ?", tUid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the scene is of a kind that no KPI names")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Raise(), "phase 2 returns OK")
    Set tScene = ..SceneOf(tUid)
    Do $$$AssertEquals(tScene.Status _ "|" _ tScene.IssueId _ "|" _ ##class(OcuRush.Store.Game).Current().Status, "raising||raising", "the scene holds no issue and the day stays raising")
    Set tRows = ..LogRows(##class(OcuRush.Engine.Advance).#RAISESOURCE)
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one row from phase 2")
    If tRows.%Size() '= 1 Return
    Set tRow = tRows.%Get(0)
    Do $$$AssertEquals(tRow.kind _ "|" _ tRow.code _ "|" _ tRow.subject _ "|" _ tRow.run _ "|" _ tRow.day, "failure|raise-error|test-kind|" _ ##class(OcuRush.Engine.Reset).Run() _ "|1", "it is the failure raise-error, and names the kind")
    Do $$$AssertTrue(tRow.text [ "test-kind", "its words name the kind")
    Do ..AssertLogHoldsNoPassword()
}

/// The count of errors of a scene's decision (<b>ApplyErrors</b>) goes with the store: after a reset, which keeps the run so that the same scene id comes
/// again, the scene phase 1 writes counts 0 errors, not the old scene's.
Method TestAResetClearsTheApplyErrorsOfASceneIdThatComesAgain()
{
    Set tUid = ..CommittedDayOne()
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET ApplyErrors = 1 WHERE SceneId = ?", tUid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the scene counts one error")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the game is reset, with the same run")
    Do $$$AssertEquals(..CommittedDayOne(), tUid, "day 1 commits the scene with the same id")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ApplyErrors FROM OcuRush_Store.Scene WHERE SceneId = ?", tUid)
    Do tRS.%Next()
    Do $$$AssertEquals(tRS.%GetData(1), 0, "and it counts no error")
}

/// Day 1 advanced and settled until its expiry scene is <b>ready</b> (the humidity scene is put <b>failed</b>), a decision of the expiry scene stored <b>pending</b> and <b>awaiting</b> the product's confirmation and marked sent,
/// and the scene's issue deleted from the product. Returns the scene's id.
Method GoneSceneWithDecision(run As %Integer) As %String
{
    Set tUid = ..AdvancedDayOne()
    For i = 1:1:30 {
        Hang 0.1
        Set tSC = ##class(OcuRush.Engine.Advance).Settle()
        If $$$ISERR(tSC) || (..SceneOf(tUid).Status '= "raised") Quit
    }
    Do $$$AssertStatusOK(tSC, "settling succeeds")
    Set tScene = ..SceneOf(tUid)
    Do $$$AssertEquals(tScene.Status, "ready", "the scene is ready")
    Set tIssue = tScene.IssueId
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'failed', Message = ? WHERE SceneId = ?", ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#FAILEDTEXT), $Replace(tUid, "-expiry-", "-humidity-"))
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the day's humidity scene is put failed, so that only the expiry scene is in play")
    Do $$$AssertEquals(..InsertDecision(tUid, run, tIssue, "A", .tId, "whole-lot-markdown", 1), 0, "a decision is stored, pending and awaiting the product, marked sent")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("issues", tIssue), "the issue is deleted")
    Return tUid
}

/// The advance of day 1, whose scene <var>uid</var> is <b>ready</b> with its issue gone: it reads the scene's issue since the call log mark
/// (<method>AssertInFlight</method> sets it), goes on to day 2, the scene is <b>failed</b> with
/// <parameter>OcuRush.Engine.Advance.GONETEXT</parameter>, one <b>scene-issue-gone</b> row names it, and the decision is deleted.
Method AssertGoneSceneFails(uid As %String, run As %Integer)
{
    Set tSC = ##class(OcuRush.Engine.Advance).Advance(.tNext)
    Do $$$AssertStatusOK(tSC, "the advance goes on")
    Do $$$AssertTrue(..CallsTo("/api/SC/scdata/v1/issues", uid) > 0, "the advance read the scene's issue")
    Do $$$AssertEquals(tNext.refusal _ "|" _ tNext.day, "|2", "to day 2")
    Set tScene = ..SceneOf(uid)
    Do $$$AssertEquals(tScene.Status _ "|" _ tScene.Message, "failed|" _ ##class(OcuRush.Engine.Advance).#GONETEXT, "the scene failed with the plain message")
    Do ..AssertSettleRow(uid, run, "scene-issue-gone")
    Do ..DeleteDecisions(uid)
}

/// A <b>ready</b> scene whose issue the product no longer holds, with a decision still <b>pending</b> and <b>awaiting</b> the product's confirmation
/// (a choice in flight, AD-3): the advance is refused <b>day-in-play</b>, reads no issue of the scene and leaves the scene <b>ready</b>. With the decision's
/// product status <b>actionError</b> (the choice is no longer in flight, though not aged), the advance reads the issue, fails the scene with
/// <parameter>OcuRush.Engine.Advance.GONETEXT</parameter>, writes one <b>scene-issue-gone</b> row and reaches day 2.
Method TestAnAdvanceReadsNoIssueOfAChoiceInFlightAndFailsOneWhoseIssueIsGone()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..GoneSceneWithDecision(tRun)
    Do ..AssertInFlight(tUid)
    Do $$$AssertEquals(##class(OcuRush.Store.Decision).MarkProduct(tUid, tRun, "awaiting", "actionError"), 1, "the decision's product status becomes actionError, and it is not aged")
    Do ..AssertGoneSceneFails(tUid, tRun)
}

/// The advance of day 1, whose <b>ready</b> scene <var>uid</var> has a choice in flight (AD-3): it is refused <b>day-in-play</b>, reads no issue of the
/// scene since the mark it sets, leaves the scene <b>ready</b> and writes no row of the settle step.
Method AssertInFlight(uid As %String)
{
    Do ..MarkCallLog()
    Set tSC = ##class(OcuRush.Engine.Advance).Advance(.tSummary)
    Do $$$AssertStatusNotOK(tSC, "the advance is refused")
    Do $$$AssertEquals(tSummary.refusal, "day-in-play", "with the code day-in-play")
    Do $$$AssertEquals(..SceneOf(uid).Status, "ready", "the scene stays ready")
    Do $$$AssertEquals(..CallsTo("/api/SC/scdata/v1/issues", uid), 0, "no issue of the scene was read")
    Do $$$AssertEquals(..LogRows(##class(OcuRush.Engine.Advance).#SETTLESOURCE).%Size(), 0, "and no row was written")
}

/// A <b>ready</b> scene whose issue the product no longer holds, whose decision was made 15 seconds ago and so reads <b>failed</b>, while the product's
/// confirmation of it is still <b>awaiting</b>: the choice is still in flight (AD-3), so the advance is refused <b>day-in-play</b> and reads no issue of the
/// scene, and so it is once the decision is stored <b>failed</b> (a completion that came after 15 seconds). Once the product's confirmation is
/// <b>actionError</b>, the advance reads the issue, fails the scene with <parameter>OcuRush.Engine.Advance.GONETEXT</parameter> and reaches day 2.
Method TestAnAdvanceReadsNoIssueOfAnExpiredChoiceUntilTheProductHasAnswered()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..GoneSceneWithDecision(tRun)
    Do $$$AssertEquals(..AgeDecision(tUid), 1, "the decision is aged 15 seconds, its product status still awaiting")
    Do ..AssertInFlight(tUid)
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET Status = 'failed' WHERE SceneId = ?", tUid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the decision is stored failed, its product status still awaiting")
    Do ..AssertInFlight(tUid)
    Do $$$AssertEquals(##class(OcuRush.Store.Decision).MarkProduct(tUid, tRun, "awaiting", "actionError"), 1, "the product's confirmation becomes actionError")
    Do ..AssertGoneSceneFails(tUid, tRun)
}

/// Opening the day (<b>MarkOpen</b>, under the lock) changes nothing when the game is no longer the one phase 2 began in: another run,
/// another day, or a day that is not <b>raising</b> any more (a reset or a new game came between the issue reads and the opening; here
/// another process opens the day while this process holds the game as it read it, <b>raising</b>). With the
/// game as phase 2 found it, the same call gives the scene its issue, <b>raised</b>, and opens the day.
Method TestOpeningTheDayDoesNothingWhenTheGameMovedOn()
{
    Set tUid = ..CommittedDayOne()
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tIssues = {}
    Do tIssues.%Set(tUid, "QA-ISSUE")
    Set tState = ..State()
    Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceDouble).OpenDay(tRun + 1, 1, tIssues), "another run: the call succeeds")
    Do $$$AssertEquals(..State(), tState, "another run: no row changed")
    Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceDouble).OpenDay(tRun, 2, tIssues), "another day: the call succeeds")
    Do $$$AssertEquals(..State(), tState, "another day: no row changed")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'open' WHERE ID = ?", tGame.%Id())
    Do $$$AssertEquals(tRS.%ROWCOUNT _ "|" _ tGame.Status, "1|raising", "another process makes the day open while this one holds the game as raising")
    Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceDouble).OpenDay(tRun, 1, tIssues), "a day that is not raising: the call succeeds")
    Kill tGame
    Do $$$AssertEquals(..SceneOf(tUid).Status _ "|" _ ..SceneOf(tUid).IssueId _ "|" _ ##class(OcuRush.Store.Game).Current().Status, "raising||open", "a day that is not raising: no row changed, the scene is still raising")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Set tGame.Status = "raising"
    Do $$$AssertStatusOK(tGame.%Save(), "the day is made raising again")
    Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceDouble).OpenDay(tRun, 1, tIssues), "the game as phase 2 found it: the call succeeds")
    Set tScene = ..SceneOf(tUid)
    Do $$$AssertEquals(tScene.Status _ "|" _ tScene.IssueId _ "|" _ ##class(OcuRush.Store.Game).Current().Status, "raised|QA-ISSUE|open", "the scene is raised with its issue and the day is open")
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "the world lock is released")
}

/// Advances day 1 and returns its event row and its scene as one text with <b>OCR-&lt;run&gt;-</b> replaced by <b>OCR-X-</b>.
Method DayOne() As %String
{
    Set tPrefix = "OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-"
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Advance(), "day 1 advances")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("rushevents", .tRows), "the event rows are read")
    Set tText = ""
    Set tIter = tRows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tText = tText _ tRow.uid _ "|" _ tRow.kind _ "|" _ tRow.day _ "|" _ tRow.gameDate _ "|" _ tRow.payload _ ";"
    }
    Set tIds = ##class(OcuRush.Store.Scene).ForDay(##class(OcuRush.Engine.Reset).Run(), 1).%GetIterator()
    While tIds.%GetNext(, .tId) {
        Set tScene = ##class(OcuRush.Store.Scene).%OpenId(tId)
        Set tText = tText _ tScene.SceneId _ "|" _ tScene.ContentId _ "|" _ tScene.Kind _ "|" _ tScene.Day _ ";"
    }
    Return $Replace(tText, tPrefix, "OCR-X-")
}

/// After day 1, once the product holds none of the day's analyses queued or running in its engine (the test waits for that, at most 10 s), a reset takes at most the gate's limit (the reset target times the limit factor, 2 s) and returns the
/// starting fingerprint: no game lot, event row, issue, analysis or scene remains, and the game is at day 0, <b>ready</b>. A reset that
/// the product still holds an analysis for waits up to <parameter>OcuRush.Engine.Reset.ANALYSISWAIT</parameter> seconds, so the bound for that case is in <class>OcuRush.Test.SeatLate</class>, and the 1 s target is read in the content gate (DW-169).
Method TestAResetAfterAnAdvanceGivesTheStartingFingerprint()
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Advance(), "day 1 advances")
    Do $$$AssertNotEquals(##class(OcuRush.Test.Issues).Fingerprint().%ToJSON(), ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON(), "the advance changed the fingerprint")
    If '$$$AssertTrue(..AnalysesStarted(), "within 10 s the product holds none of the day's analyses queued or running") Return
    Set tLimit = ##class(OcuRush.Engine.PlayThrough).#RESETTARGET * ##class(OcuRush.Engine.PlayThrough).#LIMITFACTOR
    Set tSeconds = ..Timed(.tSC)
    Do $$$AssertStatusOK(tSC, "the reset succeeds")
    Do $$$AssertTrue(tSeconds <= tLimit, "the reset takes at most " _ tLimit _ " s, the timing gate's limit: " _ tSeconds)
    Do $$$AssertEquals(##class(OcuRush.Test.Issues).Fingerprint().%ToJSON(), ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON(), "the fingerprint is the starting one")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Date _ "|" _ tGame.Status, "0|2026-12-11|ready", "the game is at day 0, ready")
    Do $$$AssertEquals(..GameRows(), "0/0/0", "no game lot, event row or scene remains")
}

/// The game row is read with <method>OcuRush.Store.Game.Row</method>, which fails closed: a statement that cannot run (a table that does not exist)
/// throws a status whose words name the <b>SQLCODE</b>, in place of an empty row; a statement that names no row gives "", and
/// <method>OcuRush.Store.Game.Current</method> is the game row.
Method TestTheGameRowReadFailsClosedOnAnSqlError()
{
    Set tGame = "OcuRush.Store.Game", tFailed = 0, tText = ""
    Try {
        Do $ClassMethod(tGame, "Row", "SELECT ID FROM OcuRush_Store.NoSuchTable")
    } Catch ex {
        Set tFailed = 1, tText = $System.Status.GetErrorText(ex.AsStatus())
    }
    Do $$$AssertTrue(tFailed, "a statement that cannot run throws")
    Do $$$AssertTrue(tText [ "SQLCODE", "the status names the SQLCODE: " _ tText)
    Do $$$AssertEquals($ClassMethod(tGame, "Row", "SELECT ID FROM OcuRush_Store.Game WHERE 1 = 0"), "", "a statement that names no row gives an empty row")
    Set tRow = $ClassMethod(tGame, "Current")
    Do $$$AssertTrue($IsObject(tRow) && (tRow.Day = 0) && (tRow.Status = "ready"), "Current is the game row, at day 0 and ready")
}

/// The counts of the weather rows of the game, as <b>calls/readings</b>: the store's <b>WeatherCall</b> rows and the product's <b>HumidityReading</b> rows.
Method WeatherRows() As %String
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("humidityreadings", .tReadings), "the readings are read")
    Return ..Count("SELECT COUNT(*) FROM OcuRush_Store.WeatherCall") _ "/" _ $Select($IsObject($Get(tReadings)): tReadings.%Size(), 1: -1)
}

/// DW-130 (AD-14): an advance that is refused before the plan makes no weather call, so it leaves no <b>WeatherCall</b> row and no <b>HumidityReading</b> row: with no game
/// (<b>no-game</b>), during a reset (<b>reset-in-progress</b>), with the game on the season's last day (<b>season-over</b>), and with day 1 still in play
/// (<b>day-in-play</b>, where the rows of day 1 are the only ones and stay as they were). Each case starts from a reset game. A refusal after the call, the plan of another
/// day phase 1 refuses (<b>game-moved-on</b>), is not a case here: the call is made by then.
Method TestARefusedAdvanceMakesNoWeatherCall()
{
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the season is read")
    Do $$$AssertEquals(..WeatherRows(), "0/0", "the game starts with no weather row")
    Do $$$AssertStatusOK(##class(OcuRush.Store.Game).%DeleteId(##class(OcuRush.Store.Game).Current().%Id()), "the game row is removed")
    Set tSC = ##class(OcuRush.Engine.Advance).Advance(.tSummary)
    Do $$$AssertStatusNotOK(tSC, "no game: the advance is refused")
    Do $$$AssertEquals(tSummary.refusal _ "|" _ ..WeatherRows(), "no-game|0/0", "no game: the code and no weather row")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the game is reset")
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.ResetDouble).Reset(), "the double's reset stops")
    Set tSC = ##class(OcuRush.Engine.Advance).Advance(.tSummary)
    Do $$$AssertStatusNotOK(tSC, "resetting: the advance is refused")
    Do $$$AssertEquals(tSummary.refusal _ "|" _ ..WeatherRows(), "reset-in-progress|0/0", "resetting: the code and no weather row")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the game is reset")
    Set tOver = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Day = ?", tSeason.days.Count())
    Do $$$AssertEquals(tOver.%ROWCOUNT, 1, "the game is put on the last day")
    Set tSC = ##class(OcuRush.Engine.Advance).Advance(.tSummary)
    Do $$$AssertStatusNotOK(tSC, "last day: the advance is refused")
    Do $$$AssertEquals(tSummary.refusal _ "|" _ ..WeatherRows(), "season-over|0/0", "last day: the code and no weather row")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the game is reset")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Advance(), "day 1 advances")
    Do ##class(OcuRush.Engine.Reset).SyncCubes()
    Do $$$AssertEquals(..WeatherRows(), "1/1", "day 1 has its one call and its one reading")
    Set tSC = ##class(OcuRush.Engine.Advance).Advance(.tSummary)
    Do $$$AssertStatusNotOK(tSC, "day 1 in play: the advance is refused")
    Do $$$AssertEquals(tSummary.refusal _ "|" _ ..WeatherRows(), "day-in-play|1/1", "day 1 in play: the code, and no row of a second day")
}

}
