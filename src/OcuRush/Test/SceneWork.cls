/// Pins what a scene process leaves behind when its choice is carried out and a reset follows (AD-5, DW-230), over real HTTP as the
/// unprivileged web user on the fixture: the step of the process's own wait for the issue-cache signal (<method>OcuRush.Production.SceneProcess.ReportStep</method>); a process whose issue
/// the product closed as the completion returned ends within seconds of its choice reading <b>confirmed</b> and writes no error; a new game right after such a day
/// takes the ordinary time and leaves the starting fingerprint; a handover that finds a process blocked in the product's own wait for the action status (<method>OcuRush.Product.Analysis.ClearSceneWork</method>
/// retries the delete) succeeds with the starting fingerprint, and 5 seconds later it still holds; and a plain reset 2 seconds after the choices
/// leaves nothing of the old game behind 20 seconds later. A test closes an issue early the way the documented data API allows, with <method>OcuRush.Product.Dataset.PatchRecord</method> from
/// another job (<method>CloseIssue</method>), which records what came of the close, and a test that stages one checks that it happened (<method>ClosedEarly</method>). Each test makes and clears its own state.
Class OcuRush.Test.SceneWork Extends OcuRush.Test.ApiCase
{

/// The seconds a scene process may outlive its choice reading <b>confirmed</b>.
Parameter ENDSECONDS = 3;

/// The seconds a new game after such a day may take (AD-17's limit for a reset).
Parameter NEWGAMESECONDS = 2;

/// The seconds a test waits for a process to end before it gives up (the product's own wait is 25).
Parameter WAITSECONDS = 40;

/// The job of <method>CloseLater</method>: waits <var>delay</var> seconds, then closes the product's issue <var>issueUid</var> over the documented data API, and records in
/// <b>^OcuRush.Test.SceneWork(issueUid)</b> what came of it: <b>closed</b>, or the error's text.
ClassMethod CloseIssue(issueUid As %String, delay As %Numeric)
{
    Hang delay
    Set tSC = ##class(OcuRush.Product.Dataset).PatchRecord("issues", issueUid, {"status": "closed"})
    Set ^OcuRush.Test.SceneWork(issueUid) = $Select($$$ISOK(tSC): "closed", 1: $System.Status.GetOneStatusText(tSC))
}

/// Starts a job that closes the issue <var>issueUid</var> <var>delay</var> seconds from now (<method>CloseIssue</method>).
Method CloseLater(issueUid As %String, delay As %Numeric = 0.5)
{
    Kill ^OcuRush.Test.SceneWork(issueUid)
    Job ##class(OcuRush.Test.SceneWork).CloseIssue(issueUid, delay)::5
    Do $$$AssertTrue($Test, "the job that closes the issue " _ issueUid _ " started")
}

/// What the job of <method>CloseLater</method> recorded for the issue <var>issueUid</var>, waited for up to <parameter>WAITSECONDS</parameter> seconds: <b>closed</b> when the data API
/// closed the issue, else the error's text; "" when the job recorded nothing. The record is removed, so a test that stages an early close can show that it happened.
ClassMethod ClosedEarly(issueUid As %String) As %String
{
    For i = 1:1:(..#WAITSECONDS * 10) {
        If $Data(^OcuRush.Test.SceneWork(issueUid)) Quit
        Hang 0.1
    }
    Set tWhat = $Get(^OcuRush.Test.SceneWork(issueUid))
    Kill ^OcuRush.Test.SceneWork(issueUid)
    Return tWhat
}

/// The number of scene processes the product has not ended for the scene <var>sceneId</var>.
ClassMethod ProcessesAt(sceneId As %String) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Production.SceneProcess WHERE %IsCompleted = 0 AND SceneId = ?", sceneId)
    Do tRS.%Next()
    Return +tRS.%GetData(1)
}

/// The seconds, at most <parameter>WAITSECONDS</parameter>, until no process of any scene of <var>sceneIds</var> (a <b>$List</b>) is left, measured from now; -1 when one is still there then.
Method SecondsUntilEnded(sceneIds As %List) As %Numeric
{
    Set tBegan = ##class(OcuRush.Test.WorldLock).Seconds()
    For {
        Set tLeft = 0
        For i = 1:1:$ListLength(sceneIds) {
            Set tLeft = tLeft + ..ProcessesAt($List(sceneIds, i))
        }
        If tLeft = 0 Return ##class(OcuRush.Test.WorldLock).Seconds() - tBegan
        If ##class(OcuRush.Test.WorldLock).Seconds() - tBegan >= ..#WAITSECONDS Return -1
        Hang 0.1
    }
}

/// The number of responses to the scene process that the product holds marked as an error (the status 8 of a message header): the response of a task whose
/// <method>OcuRush.Production.SceneProcess.OnResponse</method> returned an error is one.
ClassMethod Errors() As %Integer
{
    Return ##class(OcuRush.Product.Analysis).SceneRequestCount(8)
}

/// Advances to day 1 and reads until both scenes of the day (the expiry scene and the humidity scene) are <b>ready</b>; <var>body</var> returns the last state and the scenes' ids
/// are in <var>expiryUid</var> and <var>dampUid</var>, the product's issues of the two in <var>expiryIssue</var> and <var>dampIssue</var>.
Method ReadyDay(Output body, Output expiryUid As %String, Output dampUid As %String, Output expiryIssue As %String, Output dampIssue As %String)
{
    Set expiryUid = "", dampUid = "", expiryIssue = "", dampIssue = ""
    Do ..AdvanceDay(.tAdvance)
    Set tReady = 0
    For i = 1:1:80 {
        Do ..Read(.body)
        Set tReady = $IsObject(body) && $IsObject(body.%Get("scenes")) && (body.scenes.%Size() = 2)
        If tReady {
            Set tIter = body.scenes.%GetIterator()
            While tIter.%GetNext(, .tScene) {
                If tScene.status '= "ready" Set tReady = 0
            }
        }
        If tReady Quit
        Hang 0.25
    }
    Do $$$AssertTrue(tReady, "both scenes of day 1 are ready")
    If 'tReady Return
    Set tIter = body.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        If tScene.kind = "expiry" Set expiryUid = tScene.id, expiryIssue = tScene.real.issue.uid
        If tScene.kind = "humidity" Set dampUid = tScene.id, dampIssue = tScene.real.issue.uid
    }
    Do $$$AssertTrue((expiryIssue '= "") && (dampIssue '= ""), "each scene holds the uid of its issue")
}

/// The id of the first option of the scene <var>sceneId</var> in <var>body</var> (a state), "" when it has none.
ClassMethod FirstOption(body As %DynamicObject, sceneId As %String) As %String
{
    Set tIter = body.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        If tScene.id = sceneId Return tScene.options.%Get(0).id
    }
    Return ""
}

/// Chooses both scenes of the day (the first option of the expiry scene and the humidity scene's wait) and has a job close each issue <var>delay</var> seconds later when
/// <var>delay</var> is not "".
Method ChooseTheDay(body As %DynamicObject, expiryUid As %String, dampUid As %String, expiryIssue As %String, dampIssue As %String, delay As %Numeric = "")
{
    Do $$$AssertEquals(..Choose(expiryUid, ..FirstOption(body, expiryUid), .tChosen), 202, "the expiry scene is chosen")
    Do $$$AssertEquals(..Choose(dampUid, "damp-air-wait", .tChosen), 202, "the humidity scene is chosen")
    If delay '= "" {
        Do ..CloseLater(expiryIssue, delay)
        Do ..CloseLater(dampIssue, delay)
    }
}

/// Reads until both scenes of the day are applied and both decisions read <b>confirmed</b> (the product's own word); returns 1 when they do.
Method ReadUntilConfirmed(Output body) As %Boolean
{
    Set tDone = 0
    For i = 1:1:600 {
        Do ..Read(.body)
        Set tDone = $IsObject(body) && $IsObject(body.%Get("scenes")) && (body.scenes.%Size() = 2)
        If tDone {
            Set tIter = body.scenes.%GetIterator()
            While tIter.%GetNext(, .tScene) {
                If (tScene.status '= "applied") || '$IsObject(tScene.%Get("decision")) || (tScene.decision.%Get("productStatus") '= "confirmed") Set tDone = 0
            }
        }
        If tDone Quit
        Hang 0.1
    }
    Return tDone
}

/// The step of the process's wait, for every input that decides it: a refused run ends it, whatever the cache holds; <b>closed</b> and <b>workflow action error</b> end it; <b>workflow action triggered</b>,
/// no row (""), and 15 seconds or more report; anything else waits, until the 15 seconds are up; and the answer does not depend on the letter case of the cache's status.
Method TestTheStepOfTheReport()
{
    Set tClass = "OcuRush.Production.SceneProcess"
    Do $$$AssertEquals($ClassMethod(tClass, "ReportStep", 1, "workflow", 0), "end", "a refused run ends the wait")
    Do $$$AssertEquals($ClassMethod(tClass, "ReportStep", 1, "workflow action triggered", 0), "end", "also when the cache says the report may be made")
    Do $$$AssertEquals($ClassMethod(tClass, "ReportStep", 1, "", 99), "end", "also with no row and the time up")
    Do $$$AssertEquals($ClassMethod(tClass, "ReportStep", 0, "closed", 0), "end", "an issue the product closed needs no report")
    Do $$$AssertEquals($ClassMethod(tClass, "ReportStep", 0, "closed", 99), "end", "also when the time is up")
    Do $$$AssertEquals($ClassMethod(tClass, "ReportStep", 0, "workflow action error", 0), "end", "an issue in workflow action error needs none either")
    Do $$$AssertEquals($ClassMethod(tClass, "ReportStep", 0, "Workflow Action Error", 0), "end", "in any letter case")
    Do $$$AssertEquals($ClassMethod(tClass, "ReportStep", 0, "workflow action triggered", 0), "report", "the signal that the report answers at once")
    Do $$$AssertEquals($ClassMethod(tClass, "ReportStep", 0, "Workflow Action Triggered", 0), "report", "in any letter case")
    Do $$$AssertEquals($ClassMethod(tClass, "ReportStep", 0, "", 0), "report", "no row: the report is made as before")
    Do $$$AssertEquals($ClassMethod(tClass, "ReportStep", 0, "workflow", 0), "wait", "an issue still at workflow waits")
    Do $$$AssertEquals($ClassMethod(tClass, "ReportStep", 0, "workflow", 14.9), "wait", "just before the 15 seconds")
    Do $$$AssertEquals($ClassMethod(tClass, "ReportStep", 0, "workflow", $Parameter(tClass, "REPORTSECONDS")), "report", "at the 15 seconds")
    Do $$$AssertEquals($ClassMethod(tClass, "ReportStep", 0, "open", 30), "report", "past the 15 seconds, whatever the status")
    Do $$$AssertEquals($Parameter(tClass, "REPORTSECONDS"), 15, "the wait is 15 seconds")
}

/// A choice whose issue the product closes as its completion returns (here: a job that closes it 0.5 second after the choice, over the documented data API, which takes effect as the
/// completion returns): the scene process ends within <parameter>ENDSECONDS</parameter> seconds of the choice reading <b>confirmed</b>, reports nothing, and no response to the scene process is marked as an error.
Method TestAnIssueClosedEarlyEndsTheProcessAtOnce()
{
    Do ..ReadyDay(.tState, .tExpiry, .tDamp, .tExpiryIssue, .tDampIssue)
    Set tErrors = ..Errors()
    Do $$$AssertEquals(..Choose(tExpiry, ..FirstOption(tState, tExpiry), .tChosen), 202, "the expiry scene is chosen")
    Do ..CloseLater(tExpiryIssue, 0.5)
    Do $$$AssertTrue(..ReadUntilApplied(.tBody, , "applied", "confirmed", 600, 0.1), "the choice is applied and the product's issue is closed")
    Set tEnded = ..SecondsUntilEnded($ListBuild(tExpiry))
    Do $$$AssertTrue((tEnded >= 0) && (tEnded < ..#ENDSECONDS), "the scene process ended " _ tEnded _ " seconds after the choice read confirmed (at most " _ ..#ENDSECONDS _ ")")
    Do $$$AssertEquals(..ClosedEarly(tExpiryIssue), "closed", "the job closed the issue over the data API, so the early close happened")
    Hang 1
    Do $$$AssertEquals(..Errors(), tErrors, "and no response to the scene process is marked as an error")
    Do $$$AssertEquals(##class(OcuRush.Store.IssueCache).StatusOf(tExpiryIssue, ##class(OcuRush.Engine.Reset).Run()), "closed", "the cache holds the closed issue")
}

/// A new game right after every choice of a day whose issues the product closed early takes the ordinary time: both choices read <b>confirmed</b>, then <b>POST /game</b> is answered 200
/// within <parameter>NEWGAMESECONDS</parameter> seconds, with the next run and the starting fingerprint, and no scene process is left.
Method TestANewGameAfterAnEarlyCloseTakesTheOrdinaryTime()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ..ReadyDay(.tState, .tExpiry, .tDamp, .tExpiryIssue, .tDampIssue)
    Do ..ChooseTheDay(tState, tExpiry, tDamp, tExpiryIssue, tDampIssue, 0.5)
    Do $$$AssertTrue(..ReadUntilConfirmed(.tBody), "both choices read confirmed")
    Set tStatus = ..Post("/game", .tNew, .tMs, , 60)
    Do $$$AssertEquals(tStatus, 200, "a new game is answered 200 (" _ ..LastCalls(2) _ ")")
    Do $$$AssertTrue(tMs < (..#NEWGAMESECONDS * 1000), "in " _ tMs _ " ms (at most " _ (..#NEWGAMESECONDS * 1000) _ ")")
    If tStatus = 200 Do $$$AssertEquals(tNew.run _ "|" _ tNew.game.day, (tRun + 1) _ "|0", "with the next run, at day 0")
    Do $$$AssertEquals(..ClosedEarly(tExpiryIssue) _ "|" _ ..ClosedEarly(tDampIssue), "closed|closed", "the job had closed both issues over the data API, so the early closes happened")
    Do ..AssertStarting("after the new game")
    Do $$$AssertEquals(##class(OcuRush.Product.Analysis).WaitingProcessCount(), 0, "no waiting process is left")
}

/// A report that is inside the product's 25-second wait when a handover starts (the test notes <b>workflow action triggered</b> in the issue cache right after <b>applied</b>, so the process reports,
/// and a job closes the issue 0.5 second after the choice, before the product looks for that status): the give-up is answered 200 after the retry of the delete, the waiting visitor is seated at
/// day 0, the world reads the starting fingerprint, no process is left, and 5 seconds later the fingerprint still holds.
Method TestAHandoverWaitsForABlockedReportAndSucceeds()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tStatus = ..Post("/seat", .tB, , , , "")
    Do $$$AssertEquals(tStatus, 200, "a visitor joins")
    Set tWaiter = $Select($IsObject(tB): tB.%Get("token"), 1: "")
    Do ..ReadyDay(.tState, .tExpiry, .tDamp, .tExpiryIssue, .tDampIssue)
    Do $$$AssertEquals(..Choose(tExpiry, ..FirstOption(tState, tExpiry), .tChosen), 202, "the expiry scene is chosen")
    Do ..CloseLater(tExpiryIssue, 0.5)
    Do $$$AssertTrue(..ReadUntilApplied(.tBody, , "applied", "", 600, 0.02), "the choice is applied")
    Do ##class(OcuRush.Store.IssueCache).Note(tExpiryIssue, tRun, ##class(OcuRush.Store.IssueCache).#TRIGGERED)
    Hang 1.5
    Do $$$AssertEquals(##class(OcuRush.Test.SceneWork).ProcessesAt(tExpiry), 1, "the process is inside the product's wait for the action status of the closed issue")
    Set tStatus = ..Send("DELETE", "/seat", .tGone, .tMs, , 90)
    Do $$$AssertEquals(tStatus _ "|" _ $Select($IsObject(tGone): tGone.seat.status, 1: ""), "200|none", "giving up is answered 200 none (" _ tMs _ " ms)")
    Do $$$AssertEquals(..ClosedEarly(tExpiryIssue), "closed", "the job had closed the issue over the data API, so the report met a closed issue")
    Do $$$AssertTrue(tMs >= 10000, "the handover met the blocked process: a delete ran into the lock's 10-second wait and was tried again (" _ tMs _ " ms)")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "the run is one higher")
    Do ..AssertStarting("after the handover")
    Do $$$AssertEquals(##class(OcuRush.Product.Analysis).WaitingProcessCount(), 0, "no waiting process is left")
    Set tSeat = ..Get("/state", .tWaiterState, , tWaiter)
    Do $$$AssertEquals(tSeat _ "|" _ $Select($IsObject(tWaiterState): tWaiterState.seat.status _ "|" _ tWaiterState.game.day, 1: ""), "200|seated|0", "the waiting visitor is seated at day 0")
    Hang 5
    Do ..AssertStarting("5 seconds later")
    Do $$$AssertEquals(##class(OcuRush.Product.Analysis).WaitingProcessCount(), 0, "and no process came back")
}

/// A plain reset 2 seconds after the choices, while the completions are under way, returns OK, and 20 seconds later the old game has left nothing: the fingerprint is the starting one, the store holds
/// no decision, scene, issue-cache or consequence row, the ledger is empty, the product holds no issue of the old uids and no process waits. The processes that were waiting for the signal ended
/// on their own, each with one refusal row of the engine log that carries the old run.
Method TestAPlainResetDuringACompletionLeavesNothingBehind()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ..ReadyDay(.tState, .tExpiry, .tDamp, .tExpiryIssue, .tDampIssue)
    Do ..ChooseTheDay(tState, tExpiry, tDamp, tExpiryIssue, tDampIssue)
    Do $$$AssertTrue(..ReadUntilAllApplied(.tBody, , 100, 0.1), "both choices are applied")
    Hang 2
    Do ..MarkEngineLog()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the reset returns OK")
    Hang 20
    Do ..AssertStarting("20 seconds after the reset")
    For tTable = "Decision", "Scene", "IssueCache", "Consequence" {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store." _ tTable)
        Do tRS.%Next()
        Do $$$AssertEquals(+tRS.%GetData(1), 0, "the store holds no " _ tTable _ " row")
    }
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("rushledgers", .tLedger, 1000), "the product's ledger is read")
    Do $$$AssertEquals(tLedger.%Size(), 0, "the ledger is empty")
    Do $$$AssertEquals(..GameIssues(), "", "the product holds no issue of the old uids")
    Do $$$AssertEquals(##class(OcuRush.Product.Analysis).WaitingProcessCount(), 0, "no process waits")
    Set tRows = ..LogRows("OcuRush.Production.SceneProcess:OnResponse")
    Do $$$AssertTrue((tRows.%Size() >= 1) && (tRows.%Size() <= 2), "the processes' own endings are one row each: " _ ..RowCodes(tRows))
    Set tIter = tRows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Do $$$AssertEquals(tRow.kind _ ":" _ tRow.code _ ":" _ tRow.run, "refusal:resetting:" _ tRun, "the row is a refusal of the reset that carries the old run")
    }
}

}
