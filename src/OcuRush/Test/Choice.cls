/// Pins <b>POST /ocurush/api/scenes/&lt;sceneId&gt;/choice</b> (<class>OcuRush.Api.Game</class>, AD-3, AD-5, AD-9, AD-13) with real HTTP on an installed
/// instance whose active season is <b>fixture-3day</b>, sent with no credentials to the instance's web server, so that the route consumes
/// <class>OcuRush.Engine.Turn</class>, <class>OcuRush.Engine.Choice</class>, <class>OcuRush.Store.Decision</class>, the polling job of
/// <b>OcuRush Entry</b>, <b>OcuRush Choice</b>, the scene process and the product's workflow. The tests show a choice accepted at once,
/// completed in the product and carried out on the warehouse (the scene and its decision <b>applied</b>), the same option again and another
/// one, the state while the product completes (the cached issue and no read of it) and once the product's confirmation has ended (the decision
/// confirmed, the issue read from the product and closed, and the scene's calls the completion and list reads), the choices
/// that cannot be taken, the turn the route waits for and the engine role it holds for that call only, the poll's latency, a request of an
/// earlier run, a reset of a decision not yet sent and a reset right after a choice, and a choice whose record fails, which rolls back and lets
/// the world lock go. Requests sent are counted as rows of
/// <b>OcuRush_Production.ChoiceRequest</b> before and after, since messages outlive a reset. A wait is a loop of <b>Hang</b>, so that a wait
/// "within 0.5 second" is at most 25 rounds of 0.02 second; the route's timings come from <method>OcuRush.Test.ApiCase.Send</method>. The tests
/// that insert decision rows of an earlier run delete them. It resets and starts games, so it runs only on a throwaway stack.
Class OcuRush.Test.Choice Extends OcuRush.Test.ApiCase
{

/// The path of the product's workflow completion, as the call log holds it before the issue uid.
Parameter COMPLETION = "/api/SC/scbi/v1/completeissueworkflow/";

/// The path of the product's start of an issue's analysis, as the call log holds it before the issue uid.
Parameter ANALYSIS = "/api/SC/scbi/v1/runissueanalysis/";

/// The path of the product's list read of one issue, as the call log holds it before the issue uid.
Parameter LISTPATH = "/api/SC/scdata/v1/issues?pageSize=1000&uid=";

/// The words of the refusal <b>bad-request</b>.
Parameter BADREQUEST = "{""error"":{""code"":""bad-request"",""message"":""The request could not be understood.""}}";

/// The answer body of an error as one text, or the body itself when it is not JSON.
ClassMethod Text(body) As %String
{
    Return $Select($IsObject(body): body.%ToJSON(), 1: body)
}

/// The requests sent so far, as rows of <b>OcuRush_Production.ChoiceRequest</b>.
ClassMethod Requests() As %Integer
{
    Return ..Count("SELECT COUNT(*) FROM OcuRush_Production.ChoiceRequest")
}

/// What a choice that cannot be taken must leave alone, as <b>decisions|cache rows|requests</b>.
ClassMethod Written() As %String
{
    Return ..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision") _ "|" _ ..Count("SELECT COUNT(*) FROM OcuRush_Store.IssueCache") _ "|" _ ..Requests()
}

/// 1 when the decision of the scene <var>sceneId</var> is marked sent.
ClassMethod SentFlag(sceneId As %String) As %Boolean
{
    Return ''..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE SceneId = ? AND Sent = 1", sceneId)
}

/// Waits at most 25 rounds of 0.02 second for the decision of the scene <var>sceneId</var> to be marked sent; returns 1 when it is.
ClassMethod WaitSent(sceneId As %String) As %Boolean
{
    For i = 1:1:25 {
        If ..SentFlag(sceneId) Return 1
        Hang 0.02
    }
    Return ..SentFlag(sceneId)
}

/// Waits at most 25 rounds of 0.02 second for the number of requests sent to be <var>wanted</var>; returns the number.
ClassMethod WaitRequests(wanted As %Integer) As %Integer
{
    For i = 1:1:25 {
        If ..Requests() >= wanted Quit
        Hang 0.02
    }
    Return ..Requests()
}

/// The number of call log rows whose path is the product's workflow completion, of the event <var>eventUid</var> when that is not "" and
/// with the HTTP status <var>httpStatus</var> when that is not "".
ClassMethod Completions(eventUid As %String = "", httpStatus As %Integer = "") As %Integer
{
    Set tSQL = "SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Path %STARTSWITH ?", tArgs = 1, tArgs(1) = ..#COMPLETION
    If eventUid '= "" Set tSQL = tSQL _ " AND EventUid = ?", tArgs = tArgs + 1, tArgs(tArgs) = eventUid
    If httpStatus '= "" Set tSQL = tSQL _ " AND Status = ?", tArgs = tArgs + 1, tArgs(tArgs) = httpStatus
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, tSQL, tArgs...)
    Do tRS.%Next()
    Return +tRS.%GetData(1)
}

/// Waits at most <var>rounds</var> rounds of 0.2 second (8 seconds by default) for the product's completion for the scene <var>sceneId</var> to be
/// in the call log, which it is once the product has answered (about 5 seconds after it started), and for no scene process of that scene to be waiting any
/// more (the scene process reports the action status of its issue while the completion is under way, and ends after it); returns 1 when both
/// hold. A test that makes a real choice ends with it, so that neither the call nor the scene process outlives the test; a choice of an option
/// with no effect waits up to 14 seconds (70 rounds), since the product then sometimes returns the action status after 10 seconds. It waits for
/// <var>completions</var> completions of the scene (1 by default) in the call log, those answered with the HTTP status <var>httpStatus</var> when
/// that is not "": a choice that has the product analyze its issue again has the first completion answered 400.
ClassMethod WaitCompleted(sceneId As %String, rounds As %Integer = 40, completions As %Integer = 1, httpStatus As %Integer = "") As %Boolean
{
    For i = 1:1:rounds {
        If (..Completions(sceneId, httpStatus) >= completions) && (..Waiting(sceneId) = 0) Return 1
        Hang 0.2
    }
    Return (..Completions(sceneId, httpStatus) >= completions) && (..Waiting(sceneId) = 0)
}

/// The scene processes still waiting for the scene <var>sceneId</var>: another scene of the day, one the test did not choose in, keeps its own process waiting.
ClassMethod Waiting(sceneId As %String) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Production.SceneProcess WHERE %IsCompleted = 0 AND SceneId = ?", sceneId)
    Do tRS.%Next()
    Return +tRS.%GetData(1)
}

/// Waits at most <var>rounds</var> rounds of 0.2 second (12 seconds by default) for the decision of the scene <var>sceneId</var> to have a product
/// status other than <b>awaiting</b>, which <b>OcuRush Choice</b> records once the product has closed the issue or 20 seconds after its completion
/// have passed. A test that makes a real choice ends with it, so that the confirmation does not outlive the test. Returns 1 when the product status
/// is no longer <b>awaiting</b>.
ClassMethod WaitConfirmed(sceneId As %String, rounds As %Integer = 60) As %Boolean
{
    For i = 1:1:rounds {
        If ..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE SceneId = ? AND ProductStatus <> 'awaiting'", sceneId) Return 1
        Hang 0.2
    }
    Return ''..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE SceneId = ? AND ProductStatus <> 'awaiting'", sceneId)
}

/// The workflow tasks of the product as <b>status/action</b> of the first, "" when there is none.
ClassMethod FirstTask() As %String
{
    Set tTasks = ##class(OcuRush.Product.Analysis).Tasks()
    If tTasks.%Size() = 0 Return ""
    Return tTasks.%Get(0).status _ "/" _ tTasks.%Get(0).action
}

/// The option ids of the first scene of the state <var>state</var>, as a $List.
ClassMethod OptionIds(state As %DynamicObject) As %List
{
    Set tIds = "", tIter = state.scenes.%Get(0).options.%GetIterator()
    While tIter.%GetNext(, .tOption) {
        Set tIds = tIds _ $ListBuild(tOption.id)
    }
    Return tIds
}

/// The decision a choice of the option <var>optionId</var> with the letter <var>letter</var> answers, as the JSON text of the state's decision.
ClassMethod PendingDecision(optionId As %String, letter As %String) As %String
{
    Return {"status": "pending", "productStatus": "awaiting", "outcome": null, "option": {"id": (optionId), "letter": (letter)}}.%ToJSON()
}

/// Checks that the decision <var>decision</var> fits the decision schema of the shape file.
Method AssertDecisionFits(decision)
{
    $$$ThrowOnError(##class(OcuRush.Test.Shape).LoadState(.tSchema))
    Set tFaults = ##class(OcuRush.Test.Shape).Check(decision, tSchema.properties.scenes.items.properties.decision, .tList)
    Do $$$AssertEquals(tFaults, 0, "the decision fits the shape file's decision: " _ tList.%ToJSON())
}

/// A ready scene's second option chosen through the route: the answer is 202 within 500 ms with <b>{run, scene, decision}</b>, the decision
/// pending and awaiting with the option and its letter <b>B</b> and fitting the shape file; within 0.5 second of the 202 the decision is marked
/// sent and one request went to <b>OcuRush Choice</b>, and within 1 second of it the product's task is completed with the letter <b>B</b> (one
/// loop of rounds of 0.02 second from the 202 notes the round of each); one decision (run-stamped, carried out: <b>applied</b> and still
/// <b>awaiting</b> the product) and one issue cache row (the product's status <b>workflow</b> and the raising KPI) are in the store; within 7 seconds
/// the scene's own calls in the state hold the completion with 200; and the scene process has ended by the end of the 8 seconds, after which the
/// confirmation ends.
Method TestAChoiceIsAcceptedAtOnceAndTheProductCompletesTheWorkflow()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState)
    Set tOption = $List(..OptionIds(tState), 2), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Set tRequests = ..Requests()
    Set tStatus = ..Choose(tUid, tOption, .tBody, .tMs)
    Set tSent = 0, tRequested = 0, tDone = 0, tApplied = 0
    For i = 1:1:50 {
        If 'tSent, ..SentFlag(tUid) Set tSent = i
        If 'tRequested, ..Requests() > tRequests Set tRequested = i
        If 'tDone, (..FirstTask() = "Completed/B") Set tDone = i
        If 'tApplied, ..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE SceneId = ? AND Status = 'applied'", tUid) Set tApplied = i
        If tSent && tRequested && tDone && tApplied Quit
        Hang 0.02
    }
    Do $$$AssertEquals(tStatus, 202, "the choice is accepted: " _ ..Text(tBody))
    Do $$$AssertTrue(tMs < 500, "within 500 ms: " _ tMs)
    Do $$$AssertTrue(tSent && (tSent <= 25), "within 0.5 second of the 202 the poll marked the decision sent (round " _ tSent _ " of 25)")
    Do $$$AssertTrue(tRequested && (tRequested <= 25), "and a request went to OcuRush Choice (round " _ tRequested _ " of 25)")
    Do $$$AssertEquals(..Requests(), tRequests + 1, "one request")
    Do $$$AssertTrue(tDone, "within 1 second of the 202 the product's task is completed with the letter B: " _ ..FirstTask())
    Do $$$AssertTrue(tApplied, "and the decision is applied within that second")
    If '$IsObject(tBody) Return
    Do $$$AssertEquals(tBody.run _ "|" _ tBody.scene, tRun _ "|" _ tUid, "the answer names the run and the scene")
    Do $$$AssertEquals(tBody.decision.%ToJSON(), ..PendingDecision(tOption, "B"), "the decision is pending and awaiting, with the second option and its letter B")
    Do ..AssertDecisionFits(tBody.decision)
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision"), 1, "one decision is stored")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Run, Day, OptionId, Letter, IssueId, Status, ProductStatus FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid)
    Do tRS.%Next()
    Set tStored = tRS.%GetData(1) _ "|" _ tRS.%GetData(2) _ "|" _ tRS.%GetData(3) _ "|" _ tRS.%GetData(4) _ "|" _ tRS.%GetData(5) _ "|" _ tRS.%GetData(6) _ "|" _ tRS.%GetData(7)
    Do $$$AssertEquals(tStored, tRun _ "|1|" _ tOption _ "|B|" _ tIssue _ "|applied|awaiting", "it holds the run, the day, the option, the letter B, the issue, applied and awaiting")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.IssueCache"), 1, "one issue cache row is stored")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Run, Status, Kpi FROM OcuRush_Store.IssueCache WHERE IssueId = ?", tIssue)
    Do tRS.%Next()
    Set tCached = tRS.%GetData(1) _ "|" _ tRS.%GetData(2) _ "|" _ tRS.%GetData(3)
    Do $$$AssertEquals(tCached, tRun _ "|workflow|OcuRushExpiry", "it is the scene's issue, with the run, the product's status and the raising KPI")
    Set tFound = 0
    For i = 1:1:35 {
        Do ..Read(.tAgain)
        If $IsObject(tAgain) && (tAgain.scenes.%Size() = 2) {
            Set tIter = tAgain.scenes.%Get(0).real.calls.%GetIterator()
            While tIter.%GetNext(, .tCall) {
                If (tCall.method = "POST") && (tCall.path = (..#COMPLETION _ tIssue)) Set tFound = tCall.status
            }
        }
        If tFound Quit
        Hang 0.2
    }
    Do $$$AssertEquals(tFound, 200, "within 7 seconds the scene's calls hold the completion with 200")
    Do $$$AssertTrue(..WaitCompleted(tUid), "the scene process has ended within 8 seconds of the choice")
    Do $$$AssertEquals(..Waiting(tUid) _ "|" _ ##class(OcuRush.Product.Analysis).WaitingProcessCount(), "0|1", "no scene process waits for the scene, and the humidity scene's, which was not chosen in, is the one that waits")
    Do $$$AssertTrue(..WaitConfirmed(tUid), "and the product's confirmation has ended")
}

/// The scene's third option, which keeps the lot and has no effect, chosen: the same option posted again answers 202 with the same chosen option
/// and sends no second request; once the state shows the scene applied, the same option answers 202 with the applied decision and its outcome and
/// another option answers 409 <b>choice-made</b> with its words; the stored decision is unchanged, and the lot, the ledger and the scene's own
/// calls to the product are as they were (an option with no effect reads and writes nothing of the warehouse). An option with no effect reports
/// the action status within a millisecond of the product's completion starting, and the product then takes up to 10 seconds to return it,
/// so the scene process is waited for up to 14 seconds. Once the product's confirmation has ended, the scene's calls since the choice are
/// the product's completion and then only reads of the issue through the list.
Method TestTheSameOptionAgainIsAcceptedAndAnotherIsRefused()
{
    Set tUid = ..ReadyScene(.tState)
    Set tIds = ..OptionIds(tState), tOption = $List(tIds, 3), tOther = $List(tIds, 1)
    Set tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tUid), tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tQuantity = ##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot)
    Set tRequests = ..Requests()
    Do $$$AssertEquals(..Choose(tUid, tOption, .tFirst), 202, "the first choice is accepted")
    Set tCalls = ..CallRows(tRun, 1, tUid)
    Do $$$AssertTrue(..WaitSent(tUid), "and sent")
    Do $$$AssertEquals(..WaitRequests(tRequests + 1), tRequests + 1, "as one request")
    Do $$$AssertEquals(..Choose(tUid, tOption, .tAgain), 202, "the same option again is accepted")
    Do $$$AssertEquals(tAgain.decision.option.%ToJSON(), tFirst.decision.option.%ToJSON(), "with the same chosen option")
    Do $$$AssertEquals(..Request("POST", ..#API _ "/scenes/" _ tUid _ "/choice", .tRaw, {"option": (tOption)}.%ToJSON(), .tCookie), 202, "the same option sent once more is accepted")
    Do $$$AssertEquals(tCookie, "", "and the route sets no cookie")
    Do $$$AssertTrue(..ReadUntilApplied(.tRead), "the state shows the scene applied")
    Do $$$AssertEquals(..Choose(tUid, tOption, .tApplied), 202, "once it is applied, the same option is accepted")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("rushevents", tUid, .tEvent), "the event row is read")
    Do $$$AssertEquals(tApplied.decision.%ToJSON(), {"status": "applied", "productStatus": "awaiting", "outcome": ("The lot stays in stock, and packing still takes lot " _ {}.%FromJSON(tEvent.payload).next.lot _ " first."), "option": {"id": (tOption), "letter": "C"}}.%ToJSON(), "with the applied decision and its outcome")
    Do ..AssertDecisionFits(tApplied.decision)
    Do $$$AssertEquals(..Choose(tUid, tOther, .tRefused), 409, "another option is refused")
    Do $$$AssertEquals(..Text(tRefused), "{""error"":{""code"":""choice-made"",""message"":""Another option was already chosen for this scene.""}}", "with choice-made and its words")
    Hang 0.4
    Do $$$AssertEquals(..Requests(), tRequests + 1, "no second request was sent")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE SceneId = ? AND OptionId = ?", tUid, tOption), 1, "and the decision is the first one, unchanged")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision"), 1, "the only one")
    Do $$$AssertTrue(..WaitCompleted(tUid, 70), "the product's completion has answered and the scene process has ended within 14 seconds")
    Do $$$AssertTrue(..WaitConfirmed(tUid), "and the product's confirmation has ended")
    Do $$$AssertEquals(..Completions(tUid), 1, "the product's completion was logged once")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("issues", .tIssues, 1000, , {"uid": (##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId)}), "the product is asked for the issue")
    Do $$$AssertEquals(tIssues.%Get(0).status, "closed", "and its list says the issue is closed")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), tQuantity, "the lot is as it was")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LedgerRows(tUid).%Size(), 0, "no ledger line was written")
    Set tBefore = {}.%FromJSON(tCalls), tAfter = {}.%FromJSON(..CallRows(tRun, 1, tUid))
    Set tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertTrue(tAfter.%Size() >= (tBefore.%Size() + 2), "the scene's calls grew by the completion and at least one read of the issue since the choice was recorded: " _ tAfter.%ToJSON())
    Do $$$AssertEquals(tAfter.%Get(tBefore.%Size()).path, ..#COMPLETION _ tIssue, "the first is the product's completion")
    Set tOthers = ""
    For i = tBefore.%Size() + 1:1:tAfter.%Size() - 1 {
        Set tCall = tAfter.%Get(i)
        If (tCall.method _ " " _ tCall.path) '= ("GET " _ ..#LISTPATH _ tIssue) Set tOthers = tOthers _ " " _ tCall.method _ " " _ tCall.path
    }
    Do $$$AssertEquals(tOthers, "", "and every later one is a read of the issue through the list: no read of the lot, the part or its cost was made, and none of the issue itself")
}

/// Checks that the first scene of the state <var>state</var> shows the chosen option of the answer <var>chosen</var> and shows the issue
/// <var>issue</var> as the cached copy: <b>workflow</b>, raised by the expiry KPI.
Method AssertCached(state As %DynamicObject, chosen As %DynamicObject, issue As %String)
{
    Set tScene = state.scenes.%Get(0)
    Do $$$AssertEquals(tScene.decision.option.%ToJSON(), chosen.decision.option.%ToJSON(), "the chosen option is the answer's")
    Do $$$AssertEquals(tScene.real.issue.%ToJSON(), {"uid": (issue), "status": "workflow", "kpi": "OcuRushExpiry"}.%ToJSON(), "the issue is the cached copy: workflow, raised by the expiry KPI")
}

/// While the product completes the workflow (5 seconds), <b>GET /state</b> 0.2 second after the choice answers 200 within 1 second, and it and
/// the reads until the scene and its decision are <b>applied</b> answer 200 and fit the shape file; its chosen option is the 202's, and the
/// scene's issue is the cached <b>workflow</b> in the first read and the applied one. The applied read shows the scene and the decision <b>applied</b>, the product still awaited, with the chosen
/// option's outcome and the phase <b>outcome</b>. Once the completion has answered, the scene process has ended and the product's confirmation
/// has ended, the decision reads <b>confirmed</b> and the state shows the issue read from the product, <b>closed</b>; the call log since the
/// choice holds, for that issue, the completion and then only reads through the list, never a read of the issue itself. With the cache row's
/// status then set to <b>workflow action triggered</b> and the decision's product status set by SQL, the issue is read from the product, and
/// read <b>closed</b>, for <b>confirmed</b> and <b>repaired</b> and is the cached copy, <b>workflow action triggered</b>, for <b>actionError</b>.
Method TestTheStateShowsTheAppliedDecisionAndTheCachedIssueWithoutWaiting()
{
    Set tUid = ..ReadyScene(.tState)
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'failed', Message = ? WHERE SceneId = ?", ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#FAILEDTEXT), $Replace(tUid, "-expiry-", "-humidity-"))
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the day's humidity scene is put failed, so that the expiry scene alone decides the phase")
    Set tOption = $List(..OptionIds(tState), 1), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..Choose(tUid, tOption, .tChosen), 202, "the choice is accepted")
    Set tLast = ..LastCall()
    Hang 0.2
    Do $$$AssertEquals(..Read(.tEarly, .tEarlyMs), 200, "the state is read 0.2 second after the choice")
    Do $$$AssertTrue(tEarlyMs < 1000, "within 1 second: " _ tEarlyMs)
    Do $$$AssertTrue(..ReadUntilApplied(.tLate, .tLateMs), "the state shows the scene and its decision applied")
    Do ..AssertCached(tEarly, tChosen, tIssue)
    Do ..AssertCached(tLate, tChosen, tIssue)
    Set tScene = tLate.scenes.%Get(0)
    Do $$$AssertEquals(tScene.status _ "|" _ tScene.decision.status _ "|" _ tScene.decision.productStatus, "applied|applied|awaiting", "the read shows the scene and the decision applied, the product still awaited")
    Do $$$AssertEquals(tScene.decision.outcome, "The whole lot is sold at a lower price.", "with the chosen option's outcome")
    Do $$$AssertEquals(tLate.game.phase, "outcome", "and the phase is outcome")
    Do $$$AssertTrue(..WaitCompleted(tUid), "the product's completion has answered and the scene process has ended")
    Do $$$AssertTrue(..WaitConfirmed(tUid), "and the product's confirmation has ended")
    Do ..Read(.tConfirmed)
    Set tScene = tConfirmed.scenes.%Get(0)
    Do $$$AssertEquals(tScene.decision.productStatus, "confirmed", "the decision reads confirmed")
    Do $$$AssertEquals(tScene.real.issue.%ToJSON(), {"uid": (tIssue), "status": "closed", "kpi": "OcuRushExpiry"}.%ToJSON(), "and the issue is read from the product: closed")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Method, Path FROM OcuRush_Store.CallLog WHERE ID > ? AND Path [ ? ORDER BY ID", tLast, tIssue)
    Set tRows = "", tN = 0, tOthers = ""
    While tRS.%Next() {
        Set tN = tN + 1
        Set tRows = tRows _ $Select(tRows = "": "", 1: "; ") _ tRS.%GetData(1) _ " " _ tRS.%GetData(2)
        If (tN = 1) && ((tRS.%GetData(1) _ " " _ tRS.%GetData(2)) '= ("POST " _ ..#COMPLETION _ tIssue)) Set tOthers = tOthers _ " first: " _ tRS.%GetData(2)
        If (tN > 1) && ((tRS.%GetData(1) _ " " _ tRS.%GetData(2)) '= ("GET " _ ..#LISTPATH _ tIssue)) Set tOthers = tOthers _ " " _ tRS.%GetData(2)
    }
    Do $$$AssertTrue(tN >= 2, "the calls about the issue since the choice are the completion and reads of the list: " _ tRows)
    Do $$$AssertEquals(tOthers, "", "the completion first, then only reads through the list, never a read of the issue itself: " _ tRows)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("issues", .tFound, 1000, , {"uid": (tIssue)}), "the product is asked for the issue")
    Do $$$AssertEquals(tFound.%Get(0).status, "closed", "and its own list says closed")
    Do ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.IssueCache SET Status = 'workflow action triggered' WHERE IssueId = ?", tIssue)
    For tProduct = "confirmed", "repaired", "actionError" {
        Do ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET ProductStatus = ? WHERE SceneId = ?", tProduct, tUid)
        Do ..Read(.tAfter)
        Set tWanted = $Select(tProduct = "actionError": "workflow action triggered", 1: "closed")
        Do $$$AssertEquals(tAfter.scenes.%Get(0).real.issue.status, tWanted, "with the product's status " _ tProduct _ " the issue is " _ $Select(tProduct = "actionError": "the cached copy", 1: "read from the product, not the cache"))
    }
}

/// A choice that cannot be taken writes nothing and sends nothing: a body that is missing, is not JSON, is not an object or has no string
/// <b>option</b> is 400 <b>bad-request</b>; an option the scene lacks is 400 <b>no-such-option</b>; a scene that is none of today's is 404
/// <b>not-found</b>; a scene not ready (its item disabled) is 409 <b>not-ready</b>; no game is 409 <b>no-game</b>; and a reset in progress is 409
/// <b>reset-in-progress</b>. Each has the words of <b>docs/api.md</b>, and the decisions, issue cache rows and requests are as they were.
Method TestAChoiceThatCannotBeTakenWritesAndSendsNothing()
{
    Set tUid = ..ReadyScene(.tState)
    Set tOption = $List(..OptionIds(tState), 1), tPath = "/scenes/" _ tUid _ "/choice", tWritten = ..Written()
    For tEntity = "", "not json", "{}", "{""option"": 3}", "{""option"": """"}", "[""whole-lot-markdown""]" {
        Set tStatus = ..Post(tPath, .tBody, , tEntity)
        Do $$$AssertEquals(tStatus, 400, "the body '" _ tEntity _ "' is answered 400")
        Do $$$AssertEquals(..Text(tBody), ..#BADREQUEST, "with bad-request and its words")
    }
    Set tStatus = ..Choose(tUid, "nosuch", .tBody)
    Do $$$AssertEquals(tStatus, 400, "an option the scene lacks is answered 400")
    Do $$$AssertEquals(..Text(tBody), "{""error"":{""code"":""no-such-option"",""message"":""This scene has no such option.""}}", "with no-such-option and its words")
    Set tStatus = ..Choose("OCR-x-D1-expiry-9", tOption, .tBody)
    Do $$$AssertEquals(tStatus, 404, "a scene that is none of today's is answered 404")
    Do $$$AssertEquals(..Text(tBody), "{""error"":{""code"":""not-found"",""message"":""There is no such scene today.""}}", "with not-found and its words")
    Do $$$AssertEquals(..Written(), tWritten, "nothing was written or sent so far: " _ ..Written())
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is marked resetting")
    Set tStatus = ..Choose(tUid, tOption, .tBody)
    Do $$$AssertEquals(tStatus, 409, "a choice during a reset is answered 409")
    Do $$$AssertEquals(..Text(tBody), "{""error"":{""code"":""reset-in-progress"",""message"":""The game is being reset; try again when the reset has finished.""}}", "with reset-in-progress and its words")
    Do $$$AssertEquals(..Written(), tWritten, "and nothing was written or sent: " _ ..Written() _ " (was " _ tWritten _ ")")
    Do $$$AssertStatusOK(##class(OcuRush.Store.Game).%DeleteId(##class(OcuRush.Store.Game).Current().%Id()), "the game row is removed")
    Set tStatus = ..Choose(tUid, tOption, .tBody)
    Do $$$AssertEquals(tStatus, 409, "a choice with no game is answered 409")
    Do $$$AssertEquals(..Text(tBody), "{""error"":{""code"":""no-game"",""message"":""There is no game yet.""}}", "with no-game and its words")
    Do $$$AssertEquals(..Written(), tWritten, "and nothing was written or sent: " _ ..Written() _ " (was " _ tWritten _ ")")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the game is reset")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftSceneItem("", "", 0, 1), "the scene item is disabled in the running production")
    Do ..AdvanceDay(.tAdvance)
    Set tWritten = ..Written()
    Set tUid = "OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-D1-expiry-1"
    Set tStatus = ..Choose(tUid, tOption, .tBody)
    Do $$$AssertEquals(tStatus, 409, "a choice for a scene that is not ready is answered 409")
    Do $$$AssertEquals(..Text(tBody), "{""error"":{""code"":""not-ready"",""message"":""This scene is not open for a choice.""}}", "with not-ready and its words")
    Do $$$AssertEquals(##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).Status, "raised", "the scene is raised, not ready")
    Do $$$AssertEquals(..Written(), tWritten, "and nothing was written or sent: " _ ..Written() _ " (was " _ tWritten _ ")")
}

/// While another process holds the turn, a choice is refused <b>busy</b> after about 5 seconds and writes nothing. Under an application set up
/// like <b>/ocurush/api</b>, a choice made through <class>OcuRush.Engine.Turn</class> once the turn is free records the decision and sends it
/// by the poll, the request holds the player role and not the engine role before, its roles after the call are the roles before, and it cannot
/// write the product's database after the call (AD-13).
Method TestAChoiceWaitsItsTurnAndHoldsTheEngineRoleForThatCallOnly()
{
    Set tUid = ..ReadyScene(.tState)
    Set tOption = $List(..OptionIds(tState), 1), tWritten = ..Written()
    Do $$$AssertStatusOK(##class(OcuRush.Test.WorldLock).StartHolder("OcuRush.Engine.TurnLock"), "another process holds the turn")
    If $Get(^OcuRush.Test.WorldLock) '= "held" Return
    Set tStatus = ..Choose(tUid, tOption, .tBody, .tMs)
    Do $$$AssertEquals(tStatus, 409, "a choice is answered 409")
    Do $$$AssertEquals(..Text(tBody), "{""error"":{""code"":""busy"",""message"":""Another change to the game is still running; try again in a moment.""}}", "with busy and its words")
    Do $$$AssertTrue((tMs >= 4500) && (tMs < 10000), "after about 5 seconds: " _ tMs _ " ms")
    Do $$$AssertEquals(..Written(), tWritten, "and nothing was written or sent: " _ ..Written() _ " (was " _ tWritten _ ")")
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged), "the probe application is made like /ocurush/api")
    Set tRequests = ..Requests()
    Do $$$AssertEquals(..Request("POST", ..#PROBEAPP _ "/engine/choice/" _ tUid _ "/" _ tOption, .tAnswer), 200, "the probe is answered 200")
    Do $$$AssertTrue($IsObject(tAnswer) && tAnswer.ok && (tAnswer.refusal = ""), "the choice was made under the request: " _ ..Text(tAnswer))
    If '$IsObject(tAnswer) Return
    Do $$$AssertEquals(..Text(tAnswer.decision), ..PendingDecision(tOption, "A"), "with the pending decision")
    Do $$$AssertTrue((","_tAnswer.rolesBefore_",") [ ",OcuRushPlayer,", "the request held the player role: " _ tAnswer.rolesBefore)
    Do $$$AssertNotTrue((","_tAnswer.rolesBefore_",") [ (","_##class(OcuRush.Product.Security).#ENGINEROLE_","), "and not the engine role: " _ tAnswer.rolesBefore)
    Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "its roles after the call are the roles before")
    Do $$$AssertEquals(tAnswer.canWriteAfter, 0, "it cannot write the product's database after the call")
    Do $$$AssertEquals(tAnswer.credentialAfter, 0, "it cannot read the credential database after the call")
    Do $$$AssertTrue(..WaitSent(tUid), "the decision it recorded is sent by the poll")
    Do $$$AssertEquals(..WaitRequests(tRequests + 1), tRequests + 1, "as one request")
    Do $$$AssertTrue(..WaitCompleted(tUid), "the product's completion has answered and the scene process has ended")
    Do $$$AssertTrue(..WaitConfirmed(tUid), "and the product's confirmation has ended")
}

/// Eight unsent decisions of the run before the current one, inserted at staggered times, are each marked sent within 0.5 second of their insert
/// and each reaches <b>OcuRush Choice</b> as a request, which refuses it by its run: no completion is sent to the product. The rows are deleted.
Method TestEachDecisionIsSentWithinHalfASecond()
{
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game starts, so that there is an earlier run")
    Set tEarlier = ##class(OcuRush.Engine.Reset).Run() - 1, tPrefix = "OCR-" _ tEarlier _ "-D1-test-"
    Set tRequests = ..Requests(), tCompletions = ..Completions()
    Set tSlow = ""
    For n = 1:1:8 {
        Hang 0.013 * n
        Do $$$AssertEquals(..InsertDecision(tPrefix _ n, tEarlier, "OCR-test-issue-" _ n), 0, "decision " _ n _ " is inserted")
        If '..WaitSent(tPrefix _ n) Set tSlow = tSlow _ " " _ n
    }
    Do $$$AssertEquals(tSlow, "", "each decision is marked sent within 0.5 second of its insert (slow:" _ tSlow _ ")")
    Do $$$AssertEquals(..WaitRequests(tRequests + 8), tRequests + 8, "and each went to OcuRush Choice as a request")
    Hang 1
    Do $$$AssertEquals(..Completions(), tCompletions, "none was completed in the product")
    Do ..DeleteDecisions(tPrefix)
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision"), 0, "the rows are deleted")
}

/// A decision of the run before the current one that carries the ready scene's issue and the letter A is sent, and <b>OcuRush Choice</b> refuses
/// it by its run: no completion is logged, the product's task still waits and the scene processes of the day still wait.
Method TestARequestOfAnEarlierRunSendsNothing()
{
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game starts, so that there is an earlier run")
    Set tUid = ..ReadyScene(.tState)
    Set tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId, tEarlier = ##class(OcuRush.Engine.Reset).Run() - 1
    Set tRequests = ..Requests(), tCompletions = ..Completions()
    Do $$$AssertEquals(..InsertDecision("OCR-" _ tEarlier _ "-D1-test-1", tEarlier, tIssue), 0, "a decision of the earlier run is inserted")
    Do $$$AssertTrue(..WaitSent("OCR-" _ tEarlier _ "-D1-test-1"), "it is marked sent")
    Do $$$AssertEquals(..WaitRequests(tRequests + 1), tRequests + 1, "and one request goes to OcuRush Choice")
    Hang 1.5
    Do $$$AssertEquals(..Completions(), tCompletions, "no completion was logged")
    Set tTask = ..FirstTask()
    Do $$$AssertTrue((tTask '= "") && ($Piece(tTask, "/", 1) '= "Completed"), "the product's task still waits: " _ tTask)
    Do $$$AssertEquals(##class(OcuRush.Product.Analysis).WaitingProcessCount(), 2, "and the two scene processes of the day still wait")
    Do ..DeleteDecisions("OCR-" _ tEarlier _ "-D1-test-")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision"), 0, "the row is deleted")
}

/// The poll runs: a decision of the run before the current one, inserted while no reset is in progress, is marked sent (and refused by its run).
/// Then, with the game marked <b>resetting</b> and an unsent decision of the current run in the store, nothing is claimed or sent (it is still
/// unsent a second later); a new game then leaves no decision row, sends nothing and leaves a clean start.
Method TestAResetClearsADecisionNotYetSent()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tId = "OCR-" _ tRun _ "-D1-test-1", tProbe = "OCR-" _ (tRun - 1) _ "-D1-test-0"
    Set tBefore = ..Requests()
    Do $$$AssertEquals(..InsertDecision(tProbe, tRun - 1, "OCR-test-issue-0"), 0, "a decision of the earlier run is inserted while no reset is in progress")
    Do $$$AssertTrue(..WaitSent(tProbe), "the poll is running: it marks that decision sent")
    Set tRequests = ..WaitRequests(tBefore + 1)
    Do $$$AssertEquals(tRequests, tBefore + 1, "and sends it to OcuRush Choice, which refuses it by its run")
    Do ..DeleteDecisions(tProbe)
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is marked resetting")
    Do $$$AssertEquals(..InsertDecision(tId, tRun, "OCR-test-issue-1"), 0, "an unsent decision of the current run is inserted")
    Hang 1
    Do $$$AssertEquals(..SentFlag(tId), 0, "it is still unsent a second later")
    Do $$$AssertEquals(..Requests(), tRequests, "and nothing was sent")
    Do $$$AssertEquals(..Post("/game", .tBody), 200, "a new game is answered 200")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision"), 0, "no decision row is left")
    Hang 0.5
    Do $$$AssertEquals(..Requests(), tRequests, "nothing was sent after it either")
    Do $$$AssertEquals(..Unclean(), "", "and the start is clean")
}

/// A new game started about 100 ms after a choice of an option that has effects (the first option sells the lot), as soon as the product's
/// completion of it is under way, waits for the product to finish completing it and answers 200; 15 seconds later the start is clean: the starting fingerprint, with no issue, analysis, task or waiting process, and no row in
/// the store. Before the new game the test waits for the claim (the decision marked sent and the request at <b>OcuRush Choice</b>) and for the
/// product's task to be completed with the option's letter, which the product does as soon as the completion call reaches it, so that
/// <b>OcuRush Choice</b> has passed its reset check; it checks that the product's 5 second completion has not been logged yet, so that the new
/// game really overlaps it, and that the new game waited for it (at least 3 seconds, which is the sentence of <b>docs/api.md</b> on
/// <b>POST /game</b>). A reset sent before the claim would run beside the poll instead of beside the completion.
Method TestAResetAHundredMillisecondsAfterAChoiceLeavesTheStartingFingerprint()
{
    Set tUid = ..ReadyScene(.tState)
    Set tOption = $List(..OptionIds(tState), 1), tRequests = ..Requests()
    Do $$$AssertEquals(..Choose(tUid, tOption, .tBody), 202, "the choice is accepted")
    Do $$$AssertTrue(..WaitSent(tUid), "the poll claimed the decision before the reset")
    Do $$$AssertEquals(..WaitRequests(tRequests + 1), tRequests + 1, "and the request reached OcuRush Choice")
    Set tUnderWay = 0
    For i = 1:1:50 {
        Set tUnderWay = (..FirstTask() = "Completed/A")
        If tUnderWay Quit
        Hang 0.02
    }
    Do $$$AssertTrue(tUnderWay, "OcuRush Choice took the request and the product's completion is under way (the task is completed with A): " _ ..FirstTask())
    Do $$$AssertEquals(..Completions(tUid), 0, "the product's completion has not answered yet when the new game starts")
    Set tStatus = ..Post("/game", .tNew, .tMs)
    Do $$$AssertEquals(tStatus, 200, "a new game while the completion is under way is answered 200: " _ ..Text(tNew) _ " after " _ tMs _ " ms")
    Do $$$AssertTrue(tMs >= 3000, "and it waited for the product's completion: " _ tMs _ " ms")
    For i = 1:1:15 {
        Hang 1
    }
    Set tUnclean = ..Unclean()
    Do $$$AssertEquals(tUnclean, "", "15 seconds later the start is clean: " _ tUnclean _ " (decisions " _ ..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision") _ ", waiting processes " _ ##class(OcuRush.Product.Analysis).WaitingProcessCount() _ ", first task '" _ ..FirstTask() _ "', game " _ ..State() _ ")")
}

/// A scene whose issue the product no longer holds is not open for a choice: 409 <b>not-ready</b> with its words, and no decision, issue cache
/// row or request is made.
Method TestAChoiceForAnIssueTheProductNoLongerHoldsWritesNothing()
{
    Set tUid = ..ReadyScene(.tState)
    Set tOption = $List(..OptionIds(tState), 1), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Set tWritten = ..Written()
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("issues", tIssue, {"run": (##class(OcuRush.Engine.Reset).Run())}), "the product's issue is deleted")
    Set tStatus = ..Choose(tUid, tOption, .tBody)
    Do $$$AssertEquals(tStatus, 409, "a choice is answered 409")
    Do $$$AssertEquals(..Text(tBody), "{""error"":{""code"":""not-ready"",""message"":""This scene is not open for a choice.""}}", "with not-ready and its words")
    Do $$$AssertEquals(..Written(), tWritten, "and nothing was written or sent: " _ ..Written() _ " (was " _ tWritten _ ")")
}

/// A choice posted straight after the advance, with no state read between, finishes the day itself (phase 2 and the settling of the scene):
/// it is refused <b>not-ready</b> only while the product has not raised the issue, and within 10 seconds it is accepted and its decision recorded.
Method TestAChoiceRightAfterTheAdvanceFinishesTheDayItself()
{
    Set tUid = "OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-D1-expiry-1"
    Do ..AdvanceDay(.tAdvance)
    Set tStatus = 0, tOthers = ""
    For i = 1:1:40 {
        Set tStatus = ..Choose(tUid, "whole-lot-markdown", .tBody)
        If tStatus '= 409 Quit
        Set tCode = $Select($IsObject(tBody) && $IsObject(tBody.%Get("error")): tBody.error.code, 1: "?")
        If tCode '= "not-ready" Set tOthers = tOthers _ " " _ tCode
        Hang 0.25
    }
    Do $$$AssertEquals(tOthers, "", "every refusal before it was not-ready (others:" _ tOthers _ ")")
    Do $$$AssertEquals(tStatus, 202, "the choice is accepted with no state read before it: " _ ..Text(tBody))
    If '$IsObject(tBody) Return
    Do $$$AssertEquals(tBody.decision.%ToJSON(), ..PendingDecision("whole-lot-markdown", "A"), "with the pending decision")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), 1, "and one decision is stored")
    Do $$$AssertTrue(..WaitCompleted(tUid), "the product's completion has answered and the scene process has ended")
    Do $$$AssertTrue(..WaitConfirmed(tUid), "and the product's confirmation has ended")
}

/// A choice whose record cannot be saved rolls back and lets the world lock go (R14): the scene's stored view is changed by SQL so that the letter of the
/// first option, ABCDEFGHIJ, is longer than the decision holds, and <method>OcuRush.Engine.Choice.Accept</method> of that option, called in this process,
/// returns an error. Afterwards no transaction is open (<b>$TLevel</b> is 0), this process holds no world lock, the store holds no decision, and no issue
/// cache row of the scene's issue (the row <b>Record</b> saves before the decision, inside the transaction that rolled back).
Method TestAChoiceWhoseRecordFailsRollsBackAndReleasesTheLock()
{
    Set tUid = ..ReadyScene(.tState)
    Set tOption = $List(..OptionIds(tState), 1), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Set tView = {}.%FromJSON(##class(OcuRush.Test.ChoiceApplied).Text("SELECT ""View"" FROM OcuRush_Store.Scene WHERE SceneId = ?", tUid))
    Set tIter = tView.options.%GetIterator()
    While tIter.%GetNext(, .tChanged) {
        If tChanged.id = tOption Do tChanged.%Set("letter", "ABCDEFGHIJ")
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET ""View"" = ? WHERE SceneId = ?", tView.%ToJSON(), tUid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the stored view gives the option a letter longer than the decision holds")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision") _ "|" _ ..Count("SELECT COUNT(*) FROM OcuRush_Store.IssueCache WHERE IssueId = ?", tIssue), "0|0", "the store holds no decision and no cache row of the issue before")
    Set tLevel = $TLevel
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Choice).Accept(tUid, tOption, .tResult), "the choice returns an error")
    Do $$$AssertEquals($TLevel, tLevel, "no transaction is left open")
    Do $$$AssertNotTrue(##class(OcuRush.Engine.WorldLock).Held(), "this process holds no world lock")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision"), 0, "the store holds no decision")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.IssueCache WHERE IssueId = ?", tIssue), 0, "and no cache row of the issue: it was saved inside the transaction that rolled back")
}

}
