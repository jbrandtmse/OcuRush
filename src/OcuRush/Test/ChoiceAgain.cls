/// Pins the 15 second rule and the choice made again (AD-3, AD-5, AD-19; Story 2.6d) with real HTTP on an installed instance whose active season is
/// <b>fixture-3day</b>, sent with no credentials to the instance's web server, so that the route consumes <class>OcuRush.Engine.Turn</class>,
/// <class>OcuRush.Engine.Choice</class>, the polling job of <b>OcuRush Entry</b>, <b>OcuRush Choice</b> (<method>OcuRush.Production.ChoiceOperation.Reanalyze</method>
/// and <method>OcuRush.Production.ChoiceOperation.Confirm</method>), the scene process, the product's workflow and <class>OcuRush.Engine.State</class>.
/// The tests show a choice that was not carried out read <b>failed</b> 15 seconds after the click and chosen again with another option, after which
/// the product is asked to analyze the issue again because its task was completed; a claimed choice that was never sent, chosen again with the same
/// option; a late completion of an expired choice, which is not carried out, before the scene is chosen again; a choice still pending, which another option does not replace; and
/// a new game while the product analyzes an issue again. The tests read the product only through
/// <method>OcuRush.Product.Dataset.ListRecords</method> and the data API reads of <class>OcuRush.Test.ChoiceApplied</class>, and the store and the call log
/// by SQL. A wait is a loop of <b>Hang</b>, so that "at 12 seconds" is a number of rounds, and no test reads the clock; the route's timings come from
/// <method>OcuRush.Test.ApiCase.Send</method>. Each test that makes a real choice ends once its completions have answered, its scene process has ended and
/// its confirmation has ended. It resets and starts games, so it runs only on a throwaway stack.
Class OcuRush.Test.ChoiceAgain Extends OcuRush.Test.ApiCase
{

/// The third option of the fixture's scene <b>expiry-whole-lot</b> (letter C): <b>keep</b>, which has no effect.
Parameter KEEP = "whole-lot-keep";

/// The calls of the scene from the row number <var>skip</var> on that are not reads of the issue, as <b>letter+HTTP status</b> joined by commas:
/// <b>C</b> for a completion of the workflow of the issue <var>issue</var> and <b>R</b> for the start of its analysis (see
/// <method>OcuRush.Test.ChoiceConfirmed.Sequence</method>, whose letters they are), <b>F</b> for a read of a fact and <b>?</b> for any other call.
ClassMethod Trace(run As %Integer, sceneId As %String, issue As %String, skip As %Integer) As %String
{
    Set tRows = {}.%FromJSON(..CallRows(run, 1, sceneId)), tText = ""
    Set tSequence = ##class(OcuRush.Test.ChoiceConfirmed).Sequence(run, sceneId, issue, skip)
    For i = skip:1:tRows.%Size() - 1 {
        Set tLetter = $Extract(tSequence, i - skip + 1)
        If tLetter '= "L" Set tText = tText _ $Select(tText = "": "", 1: ",") _ tLetter _ tRows.%Get(i).status
    }
    Return tText
}

/// The paths of the calls of the scene from the row number <var>skip</var> on that <method>OcuRush.Test.ChoiceConfirmed.Sequence</method> marks
/// <b>?</b>, joined by spaces.
ClassMethod Others(run As %Integer, sceneId As %String, issue As %String, skip As %Integer) As %String
{
    Set tRows = {}.%FromJSON(..CallRows(run, 1, sceneId)), tText = ""
    Set tSequence = ##class(OcuRush.Test.ChoiceConfirmed).Sequence(run, sceneId, issue, skip)
    For i = skip:1:tRows.%Size() - 1 {
        If $Extract(tSequence, i - skip + 1) = "?" Set tText = tText _ " " _ tRows.%Get(i).path
    }
    Return tText
}

/// The id of the decision row of the scene <var>sceneId</var>.
ClassMethod IdOf(sceneId As %String) As %String
{
    Return ##class(OcuRush.Test.ChoiceApplied).Text("SELECT ID FROM OcuRush_Store.Decision WHERE SceneId = ?", sceneId)
}

/// The status, the product status and the letter of the decision of the scene <var>sceneId</var> as the store holds them, <b>status|product
/// status|letter</b>.
ClassMethod Stored(sceneId As %String) As %String
{
    Return ##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status || '|' || ProductStatus || '|' || Letter FROM OcuRush_Store.Decision WHERE SceneId = ?", sceneId)
}

/// The number of reads of the issue <var>issue</var> through the list among the calls of the scene <var>sceneId</var> from the row number
/// <var>skip</var> on (the <b>L</b> of <method>OcuRush.Test.ChoiceConfirmed.Sequence</method>).
ClassMethod Reads(run As %Integer, sceneId As %String, issue As %String, skip As %Integer) As %Integer
{
    Return ##class(OcuRush.Test.ChoiceConfirmed).Letters(##class(OcuRush.Test.ChoiceConfirmed).Sequence(run, sceneId, issue, skip), "L")
}

/// A scene whose choice cannot be carried out (a ledger line stands where its second line goes) and whose markdown is chosen through the route. Twelve
/// seconds after the click the state shows the decision <b>pending</b>; by 18 seconds it reads <b>failed</b> and <b>awaiting</b>, the scene is still
/// <b>ready</b> in the phase <b>scenes</b>, each read fits the shape file, <b>POST /day/advance</b> is answered 409 <b>day-in-play</b> and the store still says
/// <b>pending</b>. At about 22 seconds, while the first choice's confirmation still runs, the keep option is chosen through the route: 202 with a new
/// <b>pending</b> and <b>awaiting</b> decision that replaces the failed one (the same row), applied within 2 seconds, with the keep option's outcome and
/// the lot at 1,804 units. The
/// scene's calls since the new choice are, in order, a completion answered 400, the start of the issue's analysis answered 201, the five reads of the
/// scene process that composes the scene again (the event, the part, the lot, the part's purchase order lines and the next good lot) and a completion answered 200, with
/// nothing but reads of the issue through the list besides them and no read of the issue itself. The decision ends <b>applied</b> and
/// <b>confirmed</b> with the letter <b>C</b>, never an action error: the first choice's confirmation stopped.
Method TestAChoiceNotCarriedOutReadsFailedAndAnotherOptionIsThenCarriedOutAndConfirmed()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId, tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tUid)
    Do $$$AssertStatusOK(##class(OcuRush.Test.ChoiceConfirmed).StageApplyError(tUid, tState.game.date), "a ledger line under the uid of the choice's second line is written")
    Do $$$AssertEquals(..Choose(tUid, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, .tBody), 202, "the choice is accepted")
    Set tId = ..IdOf(tUid)
    For i = 1:1:12 {
        Hang 1
    }
    Do ..Read(.tAt12)
    If '$IsObject(tAt12) Return
    Set tScene = tAt12.scenes.%Get(0)
    Do $$$AssertEquals(tScene.status _ "|" _ tScene.decision.status _ "|" _ tScene.decision.productStatus, "ready|pending|awaiting", "12 seconds after the click the decision is still pending")
    Do $$$AssertTrue(..ReadUntilApplied(.tFailed, , "failed", "awaiting", 24, 0.25), "by 18 seconds the state shows the decision failed")
    If '$IsObject(tFailed) Return
    Set tScene = tFailed.scenes.%Get(0)
    Do $$$AssertEquals(tScene.status _ "|" _ tScene.decision.status _ "|" _ tScene.decision.productStatus _ "|" _ tFailed.game.phase, "ready|failed|awaiting|scenes", "the scene is ready, the decision failed and awaiting, and the phase scenes")
    Do $$$AssertEquals(..Post("/day/advance", .tAdvance), 409, "the advance is answered 409")
    Do $$$AssertEquals(tAdvance.error.code, "day-in-play", "day-in-play: the scene is still ready")
    Do $$$AssertEquals(..Stored(tUid), "pending|awaiting|A", "the store still says pending")
    Hang 7
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT ProductStatus FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), "awaiting", "the first choice's confirmation is still running")
    Set tSkip = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    Do $$$AssertEquals(..Choose(tUid, ..#KEEP, .tChosen, .tMs), 202, "another option is accepted")
    Do $$$AssertEquals(tChosen.decision.%ToJSON(), ##class(OcuRush.Test.Choice).PendingDecision(..#KEEP, "C"), "with a new pending decision of the keep option")
    Do $$$AssertTrue(..ReadUntilApplied(.tApplied, .tReadMs), "the state shows the new choice applied")
    Set tTotal = tMs + tReadMs
    Do $$$AssertTrue(tTotal < 2000, "within 2 seconds of the click: " _ tTotal _ " ms")
    If '$IsObject(tApplied) Return
    Set tScene = tApplied.scenes.%Get(0)
    Do $$$AssertEquals(tScene.decision.option.id _ "|" _ tScene.decision.option.letter, ..#KEEP _ "|C", "the decision is the keep option's")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("rushevents", tUid, .tEvent), "the event row is read")
    Do $$$AssertEquals(tScene.decision.outcome, "The lot stays in stock, and packing still takes lot " _ {}.%FromJSON(tEvent.payload).next.lot _ " first.", "with the keep option's outcome")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), 1804, "the lot holds 1,804 units")
    Do $$$AssertEquals(..IdOf(tUid), tId, "the new decision replaced the failed one in the same row")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision"), 1, "and the store holds one decision")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitCompleted(tUid, 100, 2, 200), "both completions have answered 200 and the scene process has ended")
    Set tSequence = ##class(OcuRush.Test.ChoiceConfirmed).Sequence(tRun, tUid, tIssue, tSkip)
    Do $$$AssertEquals($Translate(tSequence, "L"), "CRF?FFFC", "the calls since the new choice are a completion, the start of the analysis, the composer's five reads and a completion, with only reads through the list besides: " _ tSequence)
    Do $$$AssertEquals(..Trace(tRun, tUid, tIssue, tSkip), "C400,R201,F200,?200,F200,F200,F200,C200", "the first completion was answered 400, the analysis 201 and the second completion 200")
    Set tOthers = ..Others(tRun, tUid, tIssue, tSkip)
    Do $$$AssertTrue((tOthers [ "/products/") && (tOthers '[ "/issues"), "the one call that is none of those is the composer's read of the part, not a read of the issue:" _ tOthers)
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitConfirmed(tUid, 100), "the confirmation has ended")
    Do $$$AssertEquals(..Stored(tUid), "applied|confirmed|C", "the decision ends applied and confirmed with the letter C, not an action error")
}

/// A decision of the first option that was claimed and never sent (the row marked sent, no request), with a cache row of its issue at
/// <b>workflow</b>, aged 15 seconds: the state shows it <b>failed</b>, and the same option answers 202 with a new <b>pending</b> and <b>awaiting</b>
/// decision in the same row. The poll sends it: one more request goes to <b>OcuRush Choice</b>, which completes the task once, answered 200, with no new
/// analysis. The lot goes to 0 within 2 seconds, the decision is <b>applied</b> and then <b>confirmed</b>.
Method TestAClaimedChoiceThatWasNeverSentIsChosenAgainWithTheSameOption()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId, tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tUid)
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "A", .tId, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, 1), 0, "a decision of the first option is stored, marked sent")
    Do $$$AssertEquals(..InsertCache(tIssue, tRun, "workflow"), 0, "a cache row of its issue at workflow is stored")
    Do $$$AssertEquals(..AgeDecision(tUid), 1, "the decision is aged 15 seconds")
    Do ..Read(.tBefore)
    If '$IsObject(tBefore) Return
    Do $$$AssertEquals(tBefore.scenes.%Get(0).status _ "|" _ tBefore.scenes.%Get(0).decision.status, "ready|failed", "the state shows the scene ready and the decision failed")
    Set tRequests = ##class(OcuRush.Test.Choice).Requests(), tSkip = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    Do $$$AssertEquals(..Choose(tUid, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, .tChosen, .tMs), 202, "the same option is accepted")
    Do $$$AssertEquals(tChosen.decision.%ToJSON(), ##class(OcuRush.Test.Choice).PendingDecision(##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, "A"), "with a new pending decision")
    Do $$$AssertEquals(..IdOf(tUid), tId, "which replaced the old one in the same row")
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).WaitRequests(tRequests + 1), tRequests + 1, "the poll sent one more request")
    Do $$$AssertTrue(..ReadUntilApplied(.tApplied, .tReadMs), "the state shows the choice applied")
    Set tTotal = tMs + tReadMs
    Do $$$AssertTrue(tTotal < 2000, "within 2 seconds of the click: " _ tTotal _ " ms")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), 0, "the lot goes to 0")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitCompleted(tUid), "the completion has answered and the scene process has ended")
    Set tCalls = ##class(OcuRush.Test.ChoiceConfirmed).Sequence(tRun, tUid, tIssue, tSkip)
    Do $$$AssertEquals($Extract(tCalls, 1, 4), "FFFC", "the scene's calls since the choice start with the three reads of the facts and the completion: the route read nothing of the issue: " _ tCalls)
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).Completions(tUid) _ "|" _ ##class(OcuRush.Test.Choice).Completions(tUid, 200), "1|1", "the task was completed once, answered 200")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceConfirmed).Letters(##class(OcuRush.Test.ChoiceConfirmed).Sequence(tRun, tUid, tIssue, tSkip), "R"), 0, "and no analysis was started")
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).Requests(), tRequests + 1, "and no further request was sent")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitConfirmed(tUid, 100), "the confirmation has ended")
    Do $$$AssertEquals(..Stored(tUid), "applied|confirmed|A", "the decision ends applied and confirmed")
}

/// A decision of the first option aged 15 seconds and then sent, as a decision whose send came late: the product's completion reaches the scene
/// process, whose <b>Apply</b> is refused <b>expired</b> and stores the decision <b>failed</b>. The lot stays at 1,804 units, no ledger line is written,
/// nothing is reported (the issue stays at <b>workflow action triggered</b>) and the response to the scene process is not marked an error. The state
/// shows the decision <b>failed</b>. Sent once more (the row marked unsent again), the failed decision's completion is answered 400, and
/// <b>OcuRush Choice</b> starts no new analysis, since the decision is no longer <b>pending</b>. The donate option is then accepted: it goes through
/// the new analysis of the issue (a completion answered 400, then the start of the analysis, and no read of the issue itself among the scene's calls),
/// so that the lot goes to 902 units, and the decision is <b>applied</b> and then <b>confirmed</b> with the letter <b>B</b>.
Method TestALateCompletionOfAnExpiredChoiceIsNotCarriedOutAndTheSceneIsChosenAgain()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId, tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tUid)
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "A", .tId, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, 1), 0, "a decision of the first option is stored, marked sent")
    Do $$$AssertEquals(..InsertCache(tIssue, tRun, "workflow"), 0, "a cache row of its issue at workflow is stored")
    Do $$$AssertEquals(..AgeDecision(tUid), 1, "the decision is aged 15 seconds")
    Set tErrors = ##class(OcuRush.Test.SceneResponse).Errors()
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET Sent = 0 WHERE SceneId = ?", tUid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the decision is unsent, so the poll sends it")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitCompleted(tUid, 70), "the product's completion has answered and the scene process has ended")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Frozen(tUid, tLot), "1804|0|failed|ready", "the lot, the ledger and the scene are as they were and the decision is stored failed")
    Do $$$AssertEquals(##class(OcuRush.Test.SceneResponse).IssueStatus(tIssue), ##class(OcuRush.Test.SceneResponse).#TRIGGERED, "nothing was reported: the issue stays at workflow action triggered")
    Do $$$AssertEquals(##class(OcuRush.Test.SceneResponse).Errors(), tErrors, "and the refusal is no error: the response to the scene process is not marked an error")
    Set tRows = ..LogRows("OcuRush.Engine.Choice:Apply")
    Do $$$AssertEquals(tRows.%Size() _ "|" _ tRows.%Get(0).kind _ "|" _ tRows.%Get(0).code _ "|" _ tRows.%Get(0).subject, "1|refusal|expired|" _ tUid, "the engine log holds one refusal row, expired, naming the scene: " _ ..RowCodes(tRows))
    Do $$$AssertEquals(tRows.%Get(0).run _ "|" _ tRows.%Get(0).day, tRun _ "|1", "of the run and the scene's day")
    Do ..Read(.tFailed)
    If '$IsObject(tFailed) Return
    Do $$$AssertEquals(tFailed.scenes.%Get(0).status _ "|" _ tFailed.scenes.%Get(0).decision.status, "ready|failed", "the state shows the scene ready and the decision failed")
    Set tSkip = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET Sent = 0 WHERE SceneId = ?", tUid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the failed decision is unsent again, so the poll sends it a second time")
    For i = 1:1:50 {
        If ##class(OcuRush.Test.Choice).Completions(tUid, 400) Quit
        Hang 0.1
    }
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).Completions(tUid, 400), 1, "the product answers that completion 400: its task was completed")
    Hang 0.5
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceConfirmed).Letters(##class(OcuRush.Test.ChoiceConfirmed).Sequence(tRun, tUid, tIssue, tSkip), "R"), 0, "and OcuRush Choice starts no new analysis for a decision that is no longer pending")
    Do $$$AssertEquals(..Stored(tUid), "failed|awaiting|A", "the decision is still stored failed")
    Set tSkip = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    Do $$$AssertEquals(..Choose(tUid, ##class(OcuRush.Test.ChoiceApplied).#DONATE, .tChosen, .tMs), 202, "the donate option is accepted")
    Do $$$AssertEquals(tChosen.decision.%ToJSON(), ##class(OcuRush.Test.Choice).PendingDecision(##class(OcuRush.Test.ChoiceApplied).#DONATE, "B"), "with a new pending decision")
    Do $$$AssertEquals(..IdOf(tUid), tId, "which replaced the failed one in the same row")
    Do $$$AssertTrue(..ReadUntilApplied(.tApplied, .tReadMs), "the state shows the new choice applied")
    Set tTotal = tMs + tReadMs
    Do $$$AssertTrue(tTotal < 2000, "within 2 seconds of the click: " _ tTotal _ " ms")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), 902, "the lot goes to 902 units")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitCompleted(tUid, 100, 2, 200), "both completions that were answered 200 are in the log and the scene process has ended")
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).Completions(tUid, 400), 2, "and the product answered two completions 400")
    Set tSequence = ##class(OcuRush.Test.ChoiceConfirmed).Sequence(tRun, tUid, tIssue, tSkip)
    Do $$$AssertEquals($Extract($Translate(tSequence, "L"), 1, 2), "CR", "the scene's calls since the new choice start with a completion and the start of the analysis: " _ tSequence)
    Set tOthers = ..Others(tRun, tUid, tIssue, tSkip)
    Do $$$AssertTrue(tOthers '[ "/issues", "and none of them is a read of the issue itself:" _ tOthers)
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitConfirmed(tUid, 100), "the confirmation has ended")
    Do $$$AssertEquals(..Stored(tUid), "applied|confirmed|B", "the decision ends applied and confirmed with the letter B")
}

/// A decision <b>pending</b> for less than 15 seconds (staged, marked sent, as fresh as its scene) is not replaced: another option answers 409
/// <b>choice-made</b> with its words and the same option answers 202 with that decision, and neither changes the row (its id, its
/// <b>ChosenAt</b> and its values), sends a request or changes what the state shows.
Method TestAnotherOptionIsRefusedWhileTheChoiceIsStillPending()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "A", .tId, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, 1), 0, "a decision of the first option is stored, marked sent")
    Set tChosenAt = ##class(OcuRush.Test.ChoiceApplied).Text("SELECT ChosenAt FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), tRequests = ##class(OcuRush.Test.Choice).Requests()
    Do ..Read(.tBefore)
    If '$IsObject(tBefore) Return
    Do $$$AssertEquals(tBefore.scenes.%Get(0).status _ "|" _ tBefore.scenes.%Get(0).decision.status, "ready|pending", "the state shows the scene ready and the decision pending")
    Do $$$AssertEquals(..Choose(tUid, ..#KEEP, .tRefused), 409, "another option is refused")
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).Text(tRefused), "{""error"":{""code"":""choice-made"",""message"":""Another option was already chosen for this scene.""}}", "with choice-made and its words")
    Do $$$AssertEquals(..Choose(tUid, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, .tSame), 202, "the same option is accepted")
    Do $$$AssertEquals(tSame.decision.%ToJSON(), ##class(OcuRush.Test.Choice).PendingDecision(##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, "A"), "with the pending decision")
    Do $$$AssertEquals(..IdOf(tUid) _ "|" _ ..Stored(tUid), tId _ "|pending|awaiting|A", "the row is the same, with its values")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT ChosenAt FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), tChosenAt, "and it was not chosen again")
    Hang 0.4
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).Requests(), tRequests, "no request was sent in the next 0.4 seconds")
    Do ..Read(.tAfter)
    If '$IsObject(tAfter) Return
    Do $$$AssertEquals(tAfter.scenes.%Get(0).status _ "|" _ tAfter.scenes.%Get(0).decision.status _ "|" _ tAfter.scenes.%Get(0).decision.option.id, "ready|pending|" _ ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, "the state still shows the first option pending")
}

/// A choice of a scene whose workflow task was completed before starts a new analysis of the issue, which here cannot end (the scene item is
/// disabled, so its request waits in the queue and the issue does not reach <b>workflow</b>): the completion is answered 400, the analysis is
/// started and <b>OcuRush Choice</b> reads the issue through the list round after round. Once the game is marked <b>resetting</b>, the first step
/// of a new game, those reads stop while the decision is still stored (AD-5). The new game is then answered 200, the call log holds no row of
/// the old run 4 seconds later, and 10 seconds after that the start is clean: the starting fingerprint, with no issue, analysis, task or
/// waiting process, and no row in the store. The engine log holds one refusal row from the new analysis, <b>resetting</b> or <b>stale-run</b>.
Method TestANewGameWhileTheIssueIsAnalyzedAgainLeavesTheStartingFingerprint()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).CompleteWorkflow(tIssue, "A", {"run": (tRun), "day": 1, "eventUid": (tUid)}), "the test completes the issue's task, which answers after about 5 seconds")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitCompleted(tUid, 70), "the scene process has ended")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftSceneItem("", "", 0, 1), "the scene item is disabled in the running production")
    Set tSkip = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "A", .tId, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, 0), 0, "a decision of the first option is stored, not sent")
    Do $$$AssertEquals(..InsertCache(tIssue, tRun, "workflow"), 0, "a cache row of its issue at workflow is stored")
    For i = 1:1:100 {
        If ..Reads(tRun, tUid, tIssue, tSkip) >= 3 Quit
        Hang 0.1
    }
    Set tSequence = ##class(OcuRush.Test.ChoiceConfirmed).Sequence(tRun, tUid, tIssue, tSkip)
    Do $$$AssertEquals($Extract($Translate(tSequence, "L"), 1, 2), "CR", "the poll sent the choice, the product answered the completion and OcuRush Choice started the new analysis: " _ tSequence)
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).Completions(tUid, 400), 1, "the completion was answered 400")
    Do $$$AssertTrue(..Reads(tRun, tUid, tIssue, tSkip) >= 3, "and OcuRush Choice reads the issue through the list while it waits for workflow")
    Do $$$AssertTrue(##class(OcuRush.Test.ChoiceHosts).PausePoll(), "the game is marked resetting, the first step of a new game")
    Set tReads = ..Reads(tRun, tUid, tIssue, tSkip)
    Hang 1
    Do $$$AssertEquals(..Reads(tRun, tUid, tIssue, tSkip), tReads, "while the game is resetting OcuRush Choice reads the issue no more")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), 1, "though the decision is still stored")
    Do $$$AssertEquals(..Post("/game", .tNew, .tMs), 200, "a new game is answered 200")
    For i = 1:1:20 {
        Hang 0.2
    }
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Run = ?", tRun), 0, "4 seconds after the new game the call log holds no row of the old run")
    For i = 1:1:10 {
        Hang 1
    }
    Set tUnclean = ..Unclean()
    Do $$$AssertEquals(tUnclean, "", "10 seconds later the start is clean: " _ tUnclean _ " (decisions " _ ..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision") _ ", waiting processes " _ ##class(OcuRush.Product.Analysis).WaitingProcessCount() _ ", first task '" _ ##class(OcuRush.Test.Choice).FirstTask() _ "')")
    Set tRows = ..LogRows("OcuRush.Production.ChoiceOperation:Reanalyze")
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one row from the new analysis: " _ ..RowCodes(tRows))
    Do $$$AssertTrue((tRows.%Get(0).kind = "refusal") && ((tRows.%Get(0).code = "resetting") || (tRows.%Get(0).code = "stale-run")) && (tRows.%Get(0).subject = tUid) && (tRows.%Get(0).run = tRun), "it is a refusal, resetting or stale-run, that names the scene and the run: " _ ..RowCodes(tRows))
    Do $$$AssertEquals(tRows.%Get(0).day, 1, "and the day of the request")
    Do ..AssertLogHoldsNoPassword()
}

}
