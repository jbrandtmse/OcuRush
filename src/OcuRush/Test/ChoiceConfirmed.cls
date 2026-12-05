/// Pins the product's confirmation of a choice (AD-3, AD-5; Story 2.6c) with real HTTP on an installed instance whose active season is
/// <b>fixture-3day</b>, sent with no credentials to the instance's web server, so that the route consumes <class>OcuRush.Engine.Turn</class>,
/// <class>OcuRush.Engine.Choice</class>, the polling job of <b>OcuRush Entry</b>, <b>OcuRush Choice</b> (<method>OcuRush.Production.ChoiceOperation.Confirm</method>),
/// the scene process, the product's workflow and <class>OcuRush.Engine.State</class>. The tests show a choice the product closes
/// (<b>confirmed</b>, then the state reads the issue from the product), a choice whose action status nobody reports, so that the issue stays
/// at <b>workflow action triggered</b> (<b>actionError</b> twenty seconds after the completion, the cached issue meanwhile, and no repair of a
/// choice that was not carried out), an issue the product puts in <b>workflow action error</b> (<b>actionError</b> at once), and a reset during
/// the confirmation (the confirmation stops and writes nothing of the old run). The tests read the product only through
/// <method>OcuRush.Product.Dataset.ListRecords</method>, and the store and the call log by SQL; one test also reports an error action status
/// itself (<method>OcuRush.Product.Analysis.ReportAction</method>). A wait is a loop of <b>Hang</b>, so that "within 12 seconds" is a bounded
/// number of rounds whose time is also checked; the route's timings come from
/// <method>OcuRush.Test.ApiCase.Send</method>. Each test that makes a real choice ends once the completion has answered, the scene process has
/// ended and the confirmation has ended. It resets and starts games, so it runs only on a throwaway stack.
Class OcuRush.Test.ChoiceConfirmed Extends OcuRush.Test.ApiCase
{

/// Writes a ledger line under the uid <b>&lt;sceneId&gt;-L2</b> of the game date <var>date</var>, the uid the second line of the markdown's
/// choice takes, so that <method>OcuRush.Engine.Choice.Apply</method> fails when it writes that line, rolls back, and nothing reports the
/// action status. Returns the status of the write.
ClassMethod StageApplyError(sceneId As %String, date As %String) As %Status
{
    Return ##class(OcuRush.Product.World).InsertLedger(sceneId _ "-L2", ##class(OcuRush.Engine.Reset).Run(), 1, date, sceneId, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, "sell-lot", "sales", 1, "", "{}")
}

/// The scene's calls to the product from the row number <var>skip</var> on (<method>OcuRush.Test.ApiCase.CallRows</method> counts them from 0),
/// as one letter each: <b>F</b> for a read of a fact of the choice (the event, the lot or the part's cost), <b>C</b> for the completion of the
/// workflow of the issue <var>issue</var>, <b>R</b> for the start of its analysis (<b>runissueanalysis</b>), <b>L</b> for a read of that issue
/// through the list and <b>?</b> for any other call, a read of the issue itself among them.
ClassMethod Sequence(run As %Integer, sceneId As %String, issue As %String, skip As %Integer) As %String
{
    Set tRows = {}.%FromJSON(..CallRows(run, 1, sceneId)), tText = ""
    For i = skip:1:tRows.%Size() - 1 {
        Set tCall = tRows.%Get(i), tLine = tCall.method _ " " _ tCall.path
        If tLine = ("POST " _ ##class(OcuRush.Test.Choice).#COMPLETION _ issue) {
            Set tText = tText _ "C"
        } ElseIf tLine = ("POST " _ ##class(OcuRush.Test.Choice).#ANALYSIS _ issue) {
            Set tText = tText _ "R"
        } ElseIf tLine = ("GET " _ ##class(OcuRush.Test.Choice).#LISTPATH _ issue) {
            Set tText = tText _ "L"
        } ElseIf (tCall.method = "GET") && ((tCall.path [ "rushevents/") || (tCall.path [ "productinventories/") || (tCall.path [ "purchaseorderlines")) {
            Set tText = tText _ "F"
        } Else {
            Set tText = tText _ "?"
        }
    }
    Return tText
}

/// The number of letters <var>letter</var> in the text <var>text</var>.
ClassMethod Letters(text As %String, letter As %String) As %Integer
{
    Return $Length(text) - $Length($Translate(text, letter))
}

/// The first option of the first ready scene, which sells the lot, chosen through the route: within 12 seconds of the click the state shows the
/// scene and its decision <b>applied</b> and the decision <b>confirmed</b>, and that read shows the issue read from the product, <b>closed</b>,
/// raised by the expiry KPI, and the reply fits the shape file. The cache row reads <b>closed</b>. Once the completion has answered and the scene
/// process has ended, the scene's calls since the choice are the three reads of the choice's facts, the completion and then one to 41 reads of the
/// issue through the list, and no read of the issue itself.
Method TestTheProductConfirmsAChoiceAndTheStateThenReadsTheIssue()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..Choose(tUid, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, .tBody), 202, "the choice is accepted")
    Set tSkip = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    Do $$$AssertTrue(..ReadUntilApplied(.tConfirmed, .tMs, "applied", "confirmed", 55, 0.2), "within 12 seconds of the click the state shows the decision applied and confirmed")
    Do $$$AssertTrue(tMs < 12000, "the reads and their pauses took less than 12 seconds: " _ tMs _ " ms")
    If '$IsObject(tConfirmed) Return
    Set tScene = tConfirmed.scenes.%Get(0)
    Do $$$AssertEquals(tScene.decision.status _ "|" _ tScene.decision.productStatus, "applied|confirmed", "the decision is applied and confirmed")
    Do $$$AssertEquals(tScene.real.issue.%ToJSON(), {"uid": (tIssue), "status": "closed", "kpi": "OcuRushExpiry"}.%ToJSON(), "and the state reads the issue from the product: closed")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status FROM OcuRush_Store.IssueCache WHERE IssueId = ?", tIssue), "closed", "the cache row reads closed")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT ProductStatus FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), "confirmed", "and the stored decision is confirmed")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitCompleted(tUid), "the product's completion has answered and the scene process has ended")
    Set tSequence = ..Sequence(tRun, tUid, tIssue, tSkip)
    Do $$$AssertEquals($Extract(tSequence, 1, 4), "FFFC", "the scene's calls since the choice start with the three reads of the facts and the completion: " _ tSequence)
    Set tReads = $Extract(tSequence, 5, $Length(tSequence))
    Do $$$AssertTrue(($Length(tReads) >= 1) && ($Length(tReads) <= 41), "then come one to 41 reads of the issue: " _ $Length(tReads))
    Do $$$AssertEquals($Translate(tReads, "L"), "", "and nothing but reads of the issue through the list, never a read of the issue itself: " _ tSequence)
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitConfirmed(tUid), "the confirmation has ended")
}

/// The same choice with a ledger line staged under the uid of the choice's second line, so that carrying the choice out fails and nothing reports
/// the action status: the issue stays at <b>workflow action triggered</b>. Fifteen seconds after the click the decision reads <b>failed</b>
/// (the 15 second rule), <b>awaiting</b>, and the state shows the cached issue, <b>workflow action triggered</b>; within 28 seconds of the click
/// its product status is <b>actionError</b>, with some 20 to 41 reads of the issue behind it and no read after it (the scene's calls do not grow in the next two
/// seconds). The cache row and the product's list say <b>workflow action triggered</b>. <b>POST /day/advance</b> then answers 409
/// <b>day-in-play</b> and repairs nothing: the decision stays <b>actionError</b> and the issue <b>workflow action triggered</b>, since a
/// choice that was not carried out is not reported. The stored status stays <b>pending</b>: only the scene process stores <b>failed</b>.
Method TestAnIssueTheProductDoesNotCloseIsAnActionErrorAfterTwentySeconds()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertStatusOK(..StageApplyError(tUid, tState.game.date), "a ledger line under the uid of the choice's second line is written")
    Do $$$AssertEquals(..Choose(tUid, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, .tBody), 202, "the choice is accepted")
    Set tSkip = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    For i = 1:1:15 {
        Hang 1
    }
    Set tStatus15 = ..Read(.tAt15, .tMs15)
    Do $$$AssertEquals(tStatus15, 200, "the read 15 seconds after the click is answered 200")
    Do $$$AssertTrue(tMs15 < 1000, "within 1 second: " _ tMs15 _ " ms")
    If '$IsObject(tAt15) Return
    Set tScene = tAt15.scenes.%Get(0)
    Do $$$AssertEquals(tScene.status _ "|" _ tScene.decision.status _ "|" _ tScene.decision.productStatus, "ready|failed|awaiting", "15 seconds after the click the scene is ready and the decision failed and awaiting")
    Do $$$AssertEquals(tScene.real.issue.%ToJSON(), {"uid": (tIssue), "status": (##class(OcuRush.Test.SceneResponse).#TRIGGERED), "kpi": "OcuRushExpiry"}.%ToJSON(), "and the state shows the cached issue: workflow action triggered")
    Do $$$AssertTrue(..ReadUntilApplied(.tError, , "failed", "actionError", 65, 0.2), "within 28 seconds of the click the decision is an action error")
    Set tCount = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    Set tSequence = ..Sequence(tRun, tUid, tIssue, tSkip)
    Do $$$AssertEquals($Extract(tSequence, 1, 4), "FFFC", "the scene's calls since the choice start with the three reads of the facts and the completion: " _ tSequence)
    Do $$$AssertTrue((..Letters(tSequence, "L") >= 20) && (..Letters(tSequence, "L") <= 41), "and then hold the confirmation's 20 to 41 reads of the issue: " _ ..Letters(tSequence, "L"))
    Do $$$AssertEquals(..Letters(tSequence, "?"), 0, "and nothing else: " _ tSequence)
    Hang 2
    Do $$$AssertEquals({}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size(), tCount, "no read of the issue follows")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status FROM OcuRush_Store.IssueCache WHERE IssueId = ?", tIssue), ##class(OcuRush.Test.SceneResponse).#TRIGGERED, "the cache row says workflow action triggered")
    Do $$$AssertEquals(##class(OcuRush.Test.SceneResponse).IssueStatus(tIssue), ##class(OcuRush.Test.SceneResponse).#TRIGGERED, "and so does the product's list")
    Do $$$AssertEquals(..Post("/day/advance", .tAdvance), 409, "the advance is answered 409")
    Do $$$AssertEquals(tAdvance.error.code, "day-in-play", "day-in-play: the scene's choice was not carried out")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status || '|' || ProductStatus FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), "pending|actionError", "the decision stays pending and an action error")
    Do $$$AssertEquals(##class(OcuRush.Test.SceneResponse).IssueStatus(tIssue), ##class(OcuRush.Test.SceneResponse).#TRIGGERED, "and the advance reported nothing: the issue stays at workflow action triggered")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitCompleted(tUid), "the product's completion has answered and the scene process has ended")
}

/// The same choice with a staged error, so that nothing reports the action status and the confirmation keeps polling the issue at <b>workflow
/// action triggered</b>; about a second after the completion has answered, the test reports an error status for the action
/// (<method>OcuRush.Product.Analysis.ReportAction</method>), which puts the issue in <b>workflow action error</b>, as the product itself would. The
/// confirmation then records <b>actionError</b> at once, within 3 seconds of that report and far before its twenty seconds are up: the stored
/// decision is <b>pending</b> and <b>actionError</b>, the cache row and the product's list say <b>workflow action error</b>, the state (checked
/// with the shape file) shows the cached issue, <b>workflow action error</b>, and the scene's calls hold no read of the issue after that.
Method TestAWorkflowActionErrorOfTheProductIsAnActionErrorAtOnce()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertStatusOK(..StageApplyError(tUid, tState.game.date), "a ledger line under the uid of the choice's second line is written")
    Do $$$AssertEquals(..Choose(tUid, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, .tBody), 202, "the choice is accepted")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitCompleted(tUid), "the product's completion has answered and the scene process has ended")
    Hang 1
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT ProductStatus FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), "awaiting", "the confirmation is still waiting")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Analysis).ReportAction(tIssue, $$$ERROR($$$GeneralError, "Reported as an error by the test.")), "the action status is reported as an error")
    Set tRounds = 0
    For i = 1:1:12 {
        Set tRounds = i
        If ##class(OcuRush.Test.ChoiceApplied).Text("SELECT ProductStatus FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid) '= "awaiting" Quit
        Hang 0.25
    }
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status || '|' || ProductStatus FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), "pending|actionError", "within 12 rounds of 0.25 second (3 seconds) of the report, not after twenty, the decision is pending and an action error: round " _ tRounds)
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status FROM OcuRush_Store.IssueCache WHERE IssueId = ?", tIssue), "workflow action error", "the cache row says workflow action error")
    Do $$$AssertEquals(##class(OcuRush.Test.SceneResponse).IssueStatus(tIssue), "workflow action error", "and so does the product's list")
    Do ..Read(.tAfter)
    If $IsObject(tAfter) {
        Do $$$AssertEquals(tAfter.scenes.%Get(0).decision.productStatus, "actionError", "the state shows an action error")
        Do $$$AssertEquals(tAfter.scenes.%Get(0).real.issue.status, "workflow action error", "and the cached issue, workflow action error")
    }
    Set tCount = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    Hang 2
    Do $$$AssertEquals({}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size(), tCount, "no read of the issue follows")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitConfirmed(tUid), "the confirmation has ended")
}

/// The same choice with a staged error, so that the confirmation keeps polling after the completion; about a second after the completion has
/// answered, with at least one read of the issue made, <b>POST /game</b> starts a new game and answers 200. The confirmation then stops: three seconds
/// later the call log holds no row of the old run, and the store holds no decision and no cache row, and the start is clean. The engine log
/// holds one refusal row from the confirmation, <b>resetting</b> or <b>stale-run</b>.
Method TestAResetDuringTheConfirmationStopsIt()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertStatusOK(..StageApplyError(tUid, tState.game.date), "a ledger line under the uid of the choice's second line is written")
    Do $$$AssertEquals(..Choose(tUid, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, .tBody), 202, "the choice is accepted")
    Set tSkip = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitCompleted(tUid), "the product's completion has answered and the scene process has ended")
    Hang 1
    Do $$$AssertTrue(..Letters(..Sequence(tRun, tUid, tIssue, tSkip), "L") >= 1, "the confirmation is reading the issue")
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200: " _ ##class(OcuRush.Test.Choice).Text(tNew))
    Hang 3
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Run = ?", tRun), 0, "three seconds later the call log holds no row of the old run")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision"), 0, "the store holds no decision")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.IssueCache"), 0, "and no cache row")
    Do $$$AssertEquals(..Unclean(), "", "and the start is clean")
    Set tRows = ..LogRows("OcuRush.Production.ChoiceOperation:Confirm")
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one row from the confirmation: " _ ..RowCodes(tRows))
    Do $$$AssertTrue((tRows.%Get(0).kind = "refusal") && ((tRows.%Get(0).code = "resetting") || (tRows.%Get(0).code = "stale-run")) && (tRows.%Get(0).subject = tUid) && (tRows.%Get(0).run = tRun), "it is a refusal, resetting or stale-run, that names the scene and the run: " _ ..RowCodes(tRows))
    Do $$$AssertEquals(tRows.%Get(0).day, 1, "and the day of the request")
    Do ..AssertLogHoldsNoPassword()
}

}
