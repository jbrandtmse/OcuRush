/// Pins that a stale completion does no harm (AD-3, AD-5; Story 3.0c: R2 and DW-117) with real HTTP on an installed instance whose active season is
/// <b>fixture-3day</b>, sent with no credentials to the instance's web server, and the real production: a request still queued for <b>OcuRush Choice</b>
/// when its decision is replaced completes nothing and writes one <b>replaced</b> refusal row, and the new choice is carried out and confirmed with its
/// own letter; a completion of an expired decision that reaches the scene process after the same option was chosen again is refused
/// <b>stale-completion</b> and not counted, so that only the new decision's own completion counts toward
/// <parameter>OcuRush.Engine.Choice.APPLYATTEMPTS</parameter>. The tests disable an item of the running production
/// (<method>OcuRush.Product.Production.DriftSceneItem</method>), so that the messages sent to it wait in its queue, and enable it again; the production is
/// put back as the list gives it after each test. The product is read only through the data API and the store and the call log by SQL. A wait is a
/// loop of <b>Hang</b>, so that "at 15 seconds" is a number of rounds, and no test reads the clock. Each test ends once its completions have answered,
/// its scene process has ended and its confirmation has ended. It resets and starts games, so it runs only on a throwaway stack.
Class OcuRush.Test.ChoiceStale Extends OcuRush.Test.ApiCase
{

/// The third option of the fixture's scene <b>expiry-whole-lot</b> (letter C): <b>keep</b>, which has no effect.
Parameter KEEP = "whole-lot-keep";

/// The item of the production that completes the workflow.
Parameter CHOICEITEM = "OcuRush Choice";

/// Puts the production's items back as the active season's list gives them (a test disabled one), then the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    Set tSC = ##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), .tChanges)
    Do $$$AssertStatusOK(tSC, "the production's items are as the list gives them")
    Return ##super(testname)
}

/// The <b>ChosenAt</b> that the latest request row of the scene <var>sceneId</var> carries, as text; "" when none was sent. A scene id comes again
/// after a reset, which keeps the run, so the latest row is the test's own.
ClassMethod RequestChosenAt(sceneId As %String) As %String
{
    Return ##class(OcuRush.Test.ChoiceApplied).Text("SELECT TOP 1 ChosenAt FROM OcuRush_Production.ChoiceRequest WHERE SceneId = ? ORDER BY ID DESC", sceneId)
}

/// The <b>ChosenAt</b> of the decision of the scene <var>sceneId</var>, as text.
ClassMethod DecisionChosenAt(sceneId As %String) As %String
{
    Return ##class(OcuRush.Test.ChoiceApplied).Text("SELECT ChosenAt FROM OcuRush_Store.Decision WHERE SceneId = ?", sceneId)
}

/// A choice of the markdown while <b>OcuRush Choice</b> is disabled: its request waits in the item's queue and carries the decision's <b>ChosenAt</b>.
/// Once the state reads the decision <b>failed</b> (15 seconds), it is marked completing by SQL, as though its completion had been under way, and the keep
/// option is chosen, which replaces the decision with <b>Completing</b> 0 (<method>OcuRush.Engine.Choice.Record</method>), and its request waits too.
/// With the item enabled again, the first request completes nothing: one <b>replaced</b> row from <b>Complete</b>, and the product holds one completion of the
/// scene, answered 200. The scene and the decision end <b>applied</b>, the decision <b>confirmed</b> with the
/// letter <b>C</b>, and the lot holds 1,804 units, as the keep option leaves it.
Method TestARequestOfAReplacedChoiceCompletesNothing()
{
    Set tUid = ..ReadyScene(.tState), tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tUid)
    Do ..FailDamp(tUid)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftSceneItem("", "", 0, 1, ..#CHOICEITEM), "OcuRush Choice is disabled in the running production")
    Do $$$AssertEquals(##class(OcuRush.Product.Production).HostJobs(..#CHOICEITEM), "", "the disabled item has no job")
    Set tRequests = ##class(OcuRush.Test.Choice).Requests()
    Do $$$AssertEquals(..Choose(tUid, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, .tFirst), 202, "the markdown is chosen")
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).WaitRequests(tRequests + 1), tRequests + 1, "the poll sent its request, which waits in the item's queue")
    Set tChosenAt = ..DecisionChosenAt(tUid)
    Do $$$AssertTrue((tChosenAt '= "") && (tChosenAt > 0), "the decision's ChosenAt is a counter reading: " _ tChosenAt)
    Do $$$AssertEquals(+..RequestChosenAt(tUid), +tChosenAt, "the first request carries the decision's ChosenAt")
    For i = 1:1:15 {
        Hang 1
    }
    Do $$$AssertTrue(..ReadUntilApplied(.tFailed, , "failed", "awaiting", 24, 0.25), "the state shows the decision failed")
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).Completions(tUid), 0, "the product holds no completion of the scene")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET Completing = 1 WHERE SceneId = ?", tUid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the failed decision is marked completing, as though its completion had been under way")
    Do $$$AssertEquals(..Choose(tUid, ..#KEEP, .tSecond), 202, "the keep option is chosen, and replaces the decision")
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).WaitRequests(tRequests + 2), tRequests + 2, "its request waits in the queue beside the first")
    Do $$$AssertTrue(+..DecisionChosenAt(tUid) > +tChosenAt, "the decision's ChosenAt is a later one")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).Completing(tUid), 0, "and the decision that replaced it is not completing while its request waits")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftSceneItem("", "", 1, 1, ..#CHOICEITEM), "OcuRush Choice is enabled again")
    Do $$$AssertTrue(..ReadUntilApplied(.tApplied, , "applied", "", 600, 0.05), "the state shows the keep option applied")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitCompleted(tUid, 100), "the product's completion has answered and the scene process has ended")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitConfirmed(tUid, 130), "and the confirmation has ended")
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).Completions(tUid) _ "|" _ ##class(OcuRush.Test.Choice).Completions(tUid, 200), "1|1", "the product holds one completion of the scene, answered 200")
    Set tRows = ..LogRows(##class(OcuRush.Production.ChoiceOperation).#COMPLETESOURCE, "replaced")
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one replaced row from Complete: " _ ..RowCodes(tRows))
    If tRows.%Size() = 1 Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).subject _ "|" _ tRows.%Get(0).run _ "|" _ tRows.%Get(0).day, "refusal|" _ tUid _ "|" _ ##class(OcuRush.Engine.Reset).Run() _ "|1", "it is a refusal that names the scene, the run and the day")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceAgain).Stored(tUid), "applied|confirmed|C", "the decision ends applied and confirmed with the letter C")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), 1804, "and the lot holds 1,804 units")
    Do ..Read(.tAfter)
    Do $$$AssertTrue($IsObject(tAfter.%Get("scenes")) && (tAfter.scenes.%Size() = 2), "the state holds the day's two scenes")
    If $IsObject(tAfter.%Get("scenes")) && (tAfter.scenes.%Size() = 2) {
        Do $$$AssertEquals(tAfter.scenes.%Get(0).status _ "|" _ tAfter.scenes.%Get(0).decision.status _ "|" _ tAfter.scenes.%Get(0).decision.productStatus, "applied|applied|confirmed", "the state shows the scene applied and the decision applied and confirmed")
    }
    Do $$$AssertEquals(..AdvanceDay(.tAdvance, .tMs), 200, "the advance is answered 200")
    Do $$$AssertEquals(tAdvance.game.day, 2, "for day 2")
    Do ..AssertLogHoldsNoPassword()
}

/// The staging of DW-117, with real HTTP: the scene's choice cannot be carried out (a ledger line stands where its second line goes), and the scene
/// item is disabled after the scene is ready, so that the scene process's response to the product's completion waits in its queue. Once the
/// completion has answered 200 and the state shows the decision <b>failed</b>, the same option is chosen again: the product answers that task was
/// completed before and <b>OcuRush Choice</b> has the issue analyzed again. With the scene item enabled again, the late response, which has the
/// letter of the new decision, reaches <b>Apply</b> while the new decision's own completion is not under way: it is refused <b>stale-completion</b>, one
/// row, and counted as no error. The new decision's own completion errors once: <b>ApplyErrors</b> is 1 and the scene is still <b>ready</b>, not
/// <b>failed</b>.
Method TestALateCompletionWithTheSameLetterIsRefusedAndNotCounted()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertStatusOK(##class(OcuRush.Test.ChoiceConfirmed).StageApplyError(tUid, tState.game.date), "a ledger line under the uid of the choice's second line is written")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftSceneItem("", "", 0, 1), "the scene item is disabled in the running production")
    Do $$$AssertEquals(##class(OcuRush.Product.Production).HostJobs("OcuRush Scene"), "", "the disabled scene item has no job")
    Do $$$AssertEquals(..Choose(tUid, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, .tFirst), 202, "the markdown is chosen")
    For i = 1:1:75 {
        If ##class(OcuRush.Test.Choice).Completions(tUid, 200) Quit
        Hang 0.2
    }
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).Completions(tUid, 200), 1, "the product's completion has answered 200, and its response waits for the scene process")
    Do $$$AssertTrue(..ReadUntilApplied(.tFailed, , "failed", "", 100, 0.25), "the state shows the decision failed")
    Set tSkip = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    Do $$$AssertEquals(..Choose(tUid, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, .tSecond), 202, "the markdown is chosen again, which replaces the failed decision")
    For i = 1:1:50 {
        If ##class(OcuRush.Test.ChoiceConfirmed).Letters(##class(OcuRush.Test.ChoiceConfirmed).Sequence(tRun, tUid, tIssue, tSkip), "R") Quit
        Hang 0.1
    }
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).Completions(tUid, 400), 1, "the product answered the second completion 400")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceConfirmed).Letters(##class(OcuRush.Test.ChoiceConfirmed).Sequence(tRun, tUid, tIssue, tSkip), "R"), 1, "and the issue's analysis was started again")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftSceneItem("", "", 1, 1), "the scene item is enabled again")
    For i = 1:1:100 {
        If (..LogRows(##class(OcuRush.Engine.Choice).#LOGSOURCE, "stale-completion").%Size() >= 1) && (+##class(OcuRush.Test.ChoiceApplied).Text("SELECT ApplyErrors FROM OcuRush_Store.Scene WHERE SceneId = ?", tUid) >= 1) Quit
        Hang 0.2
    }
    Set tStale = ..LogRows(##class(OcuRush.Engine.Choice).#LOGSOURCE, "stale-completion")
    Do $$$AssertEquals(tStale.%Size(), 1, "the engine log holds one stale-completion row from Apply: " _ ..RowCodes(tStale))
    If tStale.%Size() = 1 Do $$$AssertEquals(tStale.%Get(0).kind _ "|" _ tStale.%Get(0).subject _ "|" _ tStale.%Get(0).run _ "|" _ tStale.%Get(0).day, "refusal|" _ tUid _ "|" _ tRun _ "|1", "it is a refusal that names the scene, the run and the day")
    Do $$$AssertEquals(+##class(OcuRush.Test.ChoiceApplied).Text("SELECT ApplyErrors FROM OcuRush_Store.Scene WHERE SceneId = ?", tUid), 1, "the scene counts one error: the new decision's own completion")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitCompleted(tUid, 100, 3), "the product's completions have answered and the scene process has ended")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitConfirmed(tUid, 130), "and the confirmation has ended")
    Do $$$AssertEquals(+##class(OcuRush.Test.ChoiceApplied).Text("SELECT ApplyErrors FROM OcuRush_Store.Scene WHERE SceneId = ?", tUid), 1, "it still counts one")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status FROM OcuRush_Store.Scene WHERE SceneId = ?", tUid), "ready", "the scene is ready, not failed")
    Do $$$AssertEquals(..LogRows(##class(OcuRush.Engine.Choice).#LOGSOURCE, "stale-completion").%Size(), 1, "and one stale-completion row was written in all")
    Do ..Read(.tAfter)
    Do $$$AssertTrue($IsObject(tAfter.%Get("scenes")) && (tAfter.scenes.%Size() = 2), "the state holds the day's two scenes")
    If $IsObject(tAfter.%Get("scenes")) && (tAfter.scenes.%Size() = 2) {
        Do $$$AssertEquals(tAfter.scenes.%Get(0).status _ "|" _ tAfter.scenes.%Get(0).decision.productStatus, "ready|actionError", "the state shows the scene still ready, and the decision's own completion an action error")
    }
    Do $$$AssertEquals(..Post("/day/advance", .tAdvance), 409, "the advance is refused 409: the scene is still live, so the player may choose again")
    Do $$$AssertEquals($Select($IsObject(tAdvance) && $IsObject(tAdvance.%Get("error")): tAdvance.error.code, 1: ""), "day-in-play", "with the code day-in-play")
    Do ..AssertLogHoldsNoPassword()
}

}
