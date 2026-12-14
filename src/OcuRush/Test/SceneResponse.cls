/// Pins what the scene process does with a completed task when <method>OcuRush.Engine.Choice.Apply</method> refuses the work or returns an
/// error (AD-1 letter (f), AD-2, AD-3, AD-5; Story 2.6b, DW-84): the scene stays <b>ready</b>, the decision stays <b>pending</b>, nothing
/// of the warehouse is written (not even part of it), and no action status is reported, so the product's issue is not closed. It runs the
/// real <method>OcuRush.Production.SceneProcess.OnResponse</method> in the production's own job, and never makes a host object in this
/// process (AD-1): the test stages the state that makes <b>Apply</b> refuse or fail, with a decision row marked sent (so that nothing
/// sends it), and then completes the scene's workflow task itself, with the product's REST call that <b>OcuRush Choice</b> makes
/// (<method>OcuRush.Product.Issues.CompleteWorkflow</method>, which answers after about 5 seconds). The positive control, a completion
/// whose <b>Apply</b> applies and whose issue is then closed, is <class>OcuRush.Test.ChoiceApplied</class> (its first test). The last steps of
/// <b>OnResponse</b> are pinned with the cache row of the issue (Story 2.6d, DW-89 and DW-86): after an <b>Apply</b> that applies, the process reports
/// the action status and notes the issue <b>closed</b> (the advance's repair reads the issue from the product, finds it closed and only marks the
/// decision), and when the product refuses the report it
/// returns that error and notes nothing. The product is read
/// through the data API, since a test may not use SQL on the product's tables. It resets and starts games, so it runs only on a
/// throwaway stack.
Class OcuRush.Test.SceneResponse Extends OcuRush.Test.ApiCase
{

/// The fixture's first scene's first option, the markdown, whose effects write the lot and two ledger lines.
Parameter MARKDOWN = "whole-lot-markdown";

/// The status the product gives an issue whose workflow task was completed and whose action status nobody reported (Story 2.6): it is not
/// <b>closed</b>.
Parameter TRIGGERED = "workflow action triggered";

/// The number of responses to the scene process the product holds marked as an error (the status 8 of a message header): the response of a
/// task whose <method>OcuRush.Production.SceneProcess.OnResponse</method> returned an error is one.
ClassMethod Errors() As %Integer
{
    Return ##class(OcuRush.Product.Analysis).SceneRequestCount(8)
}

/// The most seconds to wait for the scene process to end after the product's completion has answered.
Parameter ENDWAIT = 10;

/// The seconds after its completion returned in which a scene process with no cache row has reported and ended.
Parameter NOSIGNALSECONDS = 3;

/// The status the product's list gives the issue <var>issueUid</var>.
ClassMethod IssueStatus(issueUid As %String) As %String
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("issues", .tIssues, 1000, , {"uid": (issueUid)}))
    Return $Select(tIssues.%Size() = 1: tIssues.%Get(0).status, 1: "(" _ tIssues.%Size() _ " issues)")
}

/// The paths of the call log rows of run <var>run</var>, day 1 and the scene <var>sceneId</var> after the first <var>skip</var> of them, joined by
/// spaces: the calls made for the scene since a count of its rows was taken (<method>OcuRush.Test.ApiCase.CallRows</method>).
ClassMethod PathsSince(run As %Integer, sceneId As %String, skip As %Integer) As %String
{
    Set tRows = {}.%FromJSON(..CallRows(run, 1, sceneId)), tPaths = ""
    For i = skip:1:(tRows.%Size() - 1) {
        Set tPaths = tPaths _ " " _ tRows.%Get(i).path
    }
    Return tPaths
}

/// Asserts that the paths <var>paths</var> (<method>PathsSince</method>) hold the three reads <method>OcuRush.Engine.Choice.Apply</method> makes
/// for the facts of the markdown before it takes the world lock (the event of <var>sceneId</var>, the lot <var>lot</var> and the part's purchase
/// order lines), so that <b>Apply</b> was reached and went past its look with no lock.
Method AssertFactsRead(paths As %String, sceneId As %String, lot As %String)
{
    Do $$$AssertTrue((paths [ ("rushevents/" _ sceneId)) && (paths [ ("productinventories/" _ lot)) && (paths [ "purchaseorderlines"), "Apply ran: it read the event, the lot and the part's cost: " _ paths)
}

/// Completes the workflow task of the scene <var>sceneId</var> with the letter <var>letter</var>, as <b>OcuRush Choice</b> does (it answers after
/// about 5 seconds), then waits at most <parameter>ENDWAIT</parameter> seconds for the scene process of that scene to end (the day's other scene keeps its own
/// process waiting). With <var>signal</var> 1, it notes <b>workflow action triggered</b> in the issue's cache row as soon as the completion has answered, which is what <b>OcuRush Choice</b> does with its first read of
/// the issue and what the scene process's own wait is for. Returns 1 when the completion was answered 2xx and no scene process of the scene waits any more.
ClassMethod Complete(sceneId As %String, letter As %String, signal As %Boolean = 0) As %Boolean
{
    Set tScene = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(sceneId)
    Set tSC = ##class(OcuRush.Product.Issues).CompleteWorkflow(tScene.IssueId, letter, {"run": (tScene.Run), "day": 1, "eventUid": (sceneId)}, .tHttp)
    If signal Do ##class(OcuRush.Store.IssueCache).Note(tScene.IssueId, tScene.Run, ##class(OcuRush.Store.IssueCache).#TRIGGERED)
    For i = 1:1:(..#ENDWAIT * 5) {
        If ##class(OcuRush.Test.Choice).Waiting(sceneId) = 0 Quit
        Hang 0.2
    }
    Return $$$ISOK(tSC) && (##class(OcuRush.Test.Choice).Waiting(sceneId) = 0)
}

/// A ready scene with a pending decision of its first option, marked sent so that nothing sends it, and the game marked <b>resetting</b>: the
/// product's completion with the letter <b>A</b> reaches <b>OnResponse</b>, whose <b>Apply</b> reads the option's facts (the scene's call log
/// gains the three reads) and then refuses the work under the lock (<b>resetting</b>, silently). The
/// scene is still <b>ready</b> and the decision still <b>pending</b>, the lot and the ledger are as they were, and the product's issue is not
/// closed, since no action status was reported (the issue is still at the status it had when the task was sent). The engine log holds one
/// refusal row, <b>resetting</b>, from <b>Apply</b>.
Method TestARefusedApplyLeavesTheSceneReadyAndReportsNothing()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tUid), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "A", .tId, ..#MARKDOWN, 1), 0, "a decision of the first option is stored, marked sent")
    Set tBefore = ##class(OcuRush.Test.ChoiceApplied).Frozen(tUid, tLot), tIssueBefore = ..IssueStatus(tIssue), tErrors = ..Errors()
    Do $$$AssertEquals(tBefore, "1804|0|pending|ready", "the lot, the ledger, the decision and the scene before")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is marked resetting, so Apply refuses")
    Set tCalls = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    Set tEnded = ..Complete(tUid, "A")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'open'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is open again")
    Do $$$AssertTrue(tEnded, "the product's completion has answered and the scene process has ended")
    Do ..AssertFactsRead(..PathsSince(tRun, tUid, tCalls), tUid, tLot)
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Frozen(tUid, tLot), tBefore, "the scene is still ready, the decision pending, and the lot and the ledger are as they were")
    Do $$$AssertEquals(tIssueBefore, "workflow", "the product's issue is at workflow before the completion")
    Do $$$AssertEquals(..IssueStatus(tIssue), ..#TRIGGERED, "no action status was reported: the issue stays at the status the completion gave it")
    Do $$$AssertEquals(..Errors(), tErrors, "a refusal is no error: the response to the scene process is not marked an error")
    Set tRows = ..LogRows("OcuRush.Engine.Choice:Apply")
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one row from Apply: " _ ..RowCodes(tRows))
    Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).code _ "|" _ tRows.%Get(0).subject _ "|" _ tRows.%Get(0).run, "refusal|resetting|" _ tUid _ "|" _ tRun, "a refusal resetting that names the scene and the run")
    Do $$$AssertEquals(tRows.%Get(0).day, 1, "and the scene's day")
    Do ..AssertLogHoldsNoPassword()
}

/// A ready scene with a pending decision of the letter <b>A</b>, marked sent: the product's completion with the letter <b>C</b> reaches
/// <b>OnResponse</b>, whose <b>Apply</b> refuses it as a <b>stale-completion</b> (a letter that is not the decision's), which is no error. The scene
/// is still <b>ready</b>, the decision <b>pending</b>, the lot and the ledger are as they were, nothing is counted (<b>ApplyErrors</b> 0), one refusal row
/// is written, and no action status was reported: the issue is as it was and not closed.
Method TestACompletionWithAnotherLetterIsRefusedAndReportsNothing()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tUid), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "A", .tId, ..#MARKDOWN, 1), 0, "a decision of the letter A is stored, marked sent")
    Set tBefore = ##class(OcuRush.Test.ChoiceApplied).Frozen(tUid, tLot), tIssueBefore = ..IssueStatus(tIssue), tErrors = ..Errors()
    Do $$$AssertEquals(tBefore, "1804|0|pending|ready", "the lot, the ledger, the decision and the scene before")
    Set tEnded = ..Complete(tUid, "C")
    Do $$$AssertTrue(tEnded, "the product's completion has answered and the scene process has ended")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Frozen(tUid, tLot), tBefore, "the scene is still ready, the decision pending, and the lot and the ledger are as they were")
    Do $$$AssertEquals(tIssueBefore, "workflow", "the product's issue is at workflow before the completion")
    Do $$$AssertEquals(..IssueStatus(tIssue), ..#TRIGGERED, "no action status was reported: the issue stays at the status the completion gave it")
    Do $$$AssertEquals(..Errors(), tErrors, "a refusal is no error: the response to the scene process is not marked an error")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT ApplyErrors FROM OcuRush_Store.Scene WHERE SceneId = ?", tUid), 0, "nothing is counted for the scene")
    Set tRows = ..LogRows("OcuRush.Engine.Choice:Apply")
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one row from Apply: " _ ..RowCodes(tRows))
    Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).code _ "|" _ tRows.%Get(0).subject _ "|" _ tRows.%Get(0).run, "refusal|stale-completion|" _ tUid _ "|" _ tRun, "a refusal stale-completion that names the scene and the run")
    Do ..AssertLogHoldsNoPassword()
}

/// A ready scene with a pending decision of the first option, marked sent, and a ledger line the test wrote under the uid the second line
/// of the choice takes (so that line cannot be written): the product's completion with the letter <b>A</b> reaches <b>OnResponse</b>, whose
/// <b>Apply</b> reads the option's facts (the scene's call log gains the three reads), has written the lot and the first line when the second
/// fails, and returns the error. The lot, the ledger (the test's line
/// alone), the decision and the scene are as they were, so nothing is partly written, and no action status was reported: the issue is not
/// closed, and the response to the scene process is marked an error.
Method TestAnApplyThatFailsPartWayWritesNothingAndReportsNothing()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tUid), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "A", .tId, ..#MARKDOWN, 1), 0, "a decision of the first option is stored, marked sent")
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).InsertLedger(tUid _ "-L2", tRun, 1, tState.game.date, tUid, ..#MARKDOWN, "sell-lot", "sales", 1, "", "{}"), "a ledger line under the uid of the choice's second line is written")
    Set tBefore = ##class(OcuRush.Test.ChoiceApplied).Frozen(tUid, tLot), tIssueBefore = ..IssueStatus(tIssue), tErrors = ..Errors()
    Do $$$AssertEquals(tBefore, "1804|1|pending|ready", "the lot, the ledger (that line), the decision and the scene before")
    Set tCalls = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    Set tEnded = ..Complete(tUid, "A")
    Do $$$AssertTrue(tEnded, "the product's completion has answered and the scene process has ended")
    Do ..AssertFactsRead(..PathsSince(tRun, tUid, tCalls), tUid, tLot)
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Frozen(tUid, tLot), tBefore, "the lot, the ledger, the decision and the scene are as they were: nothing is partly written")
    Do $$$AssertEquals(..IssueStatus(tIssue), ..#TRIGGERED, "no action status was reported: the issue stays at the status the completion gave it")
    Do $$$AssertTrue(..Errors() > tErrors, "and the error was returned: the response to the scene process is marked an error")
}

/// A ready scene with a pending decision of the first option, marked sent so that nothing sends it and no confirmation runs, and a cache row of
/// its issue at <b>workflow</b>: the product's completion with the letter <b>A</b> reaches <b>OnResponse</b>, which applies the choice, reports
/// the action status OK and notes the issue <b>closed</b> in the cache (only the scene process writes that note here). With the product status
/// then set to <b>actionError</b>, <b>POST /day/advance</b> is answered 200 within 2 seconds, the decision reads <b>repaired</b> and the issue is
/// still <b>closed</b>: the advance read the issue from the product's list, found it closed, marked the decision and reported nothing (a report of a
/// closed issue blocks 25 seconds).
Method TestASceneProcessThatClosesTheIssueNotesItSoTheAdvanceOnlyMarksIt()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "A", .tId, ..#MARKDOWN, 1), 0, "a decision of the first option is stored, marked sent")
    Do $$$AssertEquals(..InsertCache(tIssue, tRun, "workflow"), 0, "a cache row of its issue at workflow is stored")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'failed', Message = ? WHERE SceneId = ?", ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#FAILEDTEXT), $Replace(tUid, "-expiry-", "-humidity-"))
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the day's humidity scene is put failed, so that the expiry scene alone holds the day")
    Do $$$AssertTrue(..Complete(tUid, "A", 1), "the product's completion has answered, the signal is noted in the cache and the scene process has ended")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), "applied", "the choice was carried out")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status FROM OcuRush_Store.IssueCache WHERE IssueId = ?", tIssue), "closed", "the scene process noted the issue closed in the cache")
    Do $$$AssertEquals(..IssueStatus(tIssue), "closed", "and the product's issue is closed")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET ProductStatus = 'actionError' WHERE SceneId = ?", tUid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the decision's product status is an action error")
    Do $$$AssertEquals(..AdvanceDay(.tAdvance, .tMs), 200, "the advance is answered 200")
    Do $$$AssertTrue(tMs < 2000, "within 2 seconds, so it reported nothing: " _ tMs _ " ms")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT ProductStatus FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), "repaired", "the decision reads repaired")
    Do $$$AssertEquals(..IssueStatus(tIssue), "closed", "and the issue is still closed")
}

/// The same staging with no cache row for the issue, so that the scene process has no signal to wait for (a choice that <b>OcuRush Choice</b> did not record):
/// the product's completion with the letter <b>A</b> reaches <b>OnResponse</b>, which carries the choice out and reports the action status OK at once. The
/// product's issue is closed, and the scene process has ended within <parameter>NOSIGNALSECONDS</parameter> seconds of the completion's return.
Method TestASceneProcessWithNoCacheRowReportsAtOnce()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "A", .tId, ..#MARKDOWN, 1), 0, "a decision of the first option is stored, marked sent")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT COUNT(*) FROM OcuRush_Store.IssueCache WHERE IssueId = ?", tIssue), 0, "the issue has no cache row")
    Set tBegan = ##class(OcuRush.Test.WorldLock).Seconds()
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).CompleteWorkflow(tIssue, "A", {"run": (tRun), "day": 1, "eventUid": (tUid)}), "the product's completion is sent")
    Set tReturned = ##class(OcuRush.Test.WorldLock).Seconds() - tBegan
    For i = 1:1:300 {
        If ##class(OcuRush.Test.Choice).Waiting(tUid) = 0 Quit
        Hang 0.1
    }
    Set tEnded = ##class(OcuRush.Test.WorldLock).Seconds() - tBegan
    Do $$$AssertTrue((tEnded - tReturned) < ..#NOSIGNALSECONDS, "the scene process ended " _ (tEnded - tReturned) _ " seconds after the completion returned (at most " _ ..#NOSIGNALSECONDS _ "), not after the wait for a signal")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), "applied", "the choice was carried out")
    Do $$$AssertEquals(..IssueStatus(tIssue), "closed", "and the scene process reported the action status, which closed the product's issue")
}

/// The same staging with the world lock held by another job while the test completes the task itself (it answers after about 5 seconds): the
/// scene process's <b>Apply</b> waits for the lock. The test notes the signal in the cache, then reports the action status OK itself, which closes the issue, and lets go of the
/// lock. <b>Apply</b> applies the choice, and the scene process's own report of the action status, now on a closed issue, is refused by the product after
/// 25 seconds: <b>OnResponse</b> returns that error (the responses marked as an error go up), and the cache row is not noted closed, so
/// it still reads <b>workflow action triggered</b>, the signal the test noted. The product's list says the issue is <b>closed</b>.
Method TestASceneProcessWhoseReportFailsReturnsTheError()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "A", .tId, ..#MARKDOWN, 1), 0, "a decision of the first option is stored, marked sent")
    Do $$$AssertEquals(..InsertCache(tIssue, tRun, "workflow"), 0, "a cache row of its issue at workflow is stored")
    Set tErrors = ..Errors()
    Do $$$AssertStatusOK(##class(OcuRush.Test.WorldLock).StartHolder(), "another job holds the world lock")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).CompleteWorkflow(tIssue, "A", {"run": (tRun), "day": 1, "eventUid": (tUid)}), "the test completes the task, which answers after about 5 seconds")
    Do $$$AssertEquals(##class(OcuRush.Store.IssueCache).Note(tIssue, tRun, ..#TRIGGERED), 1, "the test notes the signal in the cache, as OcuRush Choice does once the completion has answered")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Analysis).ReportAction(tIssue, $$$OK), "the test reports the action status OK, which closes the issue")
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    For i = 1:1:200 {
        If ##class(OcuRush.Test.Choice).Waiting(tUid) = 0 Quit
        Hang 0.2
    }
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).Waiting(tUid), 0, "within 40 seconds no scene process of the scene waits any more")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), "applied", "the choice was carried out")
    Do $$$AssertTrue(..Errors() > tErrors, "the report failed and OnResponse returned its error: the response to the scene process is marked an error")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status FROM OcuRush_Store.IssueCache WHERE IssueId = ?", tIssue), ..#TRIGGERED, "the cache row was not noted closed")
    Do $$$AssertEquals(..IssueStatus(tIssue), "closed", "and the product's issue is closed")
}

}
