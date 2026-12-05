/// The production item <b>OcuRush Choice</b> (AD-3): the operation that completes the workflow of a chosen scene's issue in the product
/// (<method>OcuRush.Product.Issues.CompleteWorkflow</method>), which answers after about five seconds, and then waits for the product's
/// confirmation (<method>Confirm</method>): it reads the issue through the data API's list every half second, for at most twenty seconds,
/// keeps each status it reads in the issue cache (<class>OcuRush.Store.IssueCache</class>) and records the decision's product status
/// (<class>OcuRush.Store.Decision</class>): <b>confirmed</b> once the issue is <b>closed</b>, <b>actionError</b> once it is in
/// <b>workflow action error</b> or the time is up. When the product answers the completion that the task was completed before (a re-choice
/// of a choice that was not carried out, <method>CompletedBefore</method>), it has the product analyze the issue again and completes the new
/// task with the new letter (<method>Reanalyze</method>). A decision is known by when it was chosen: the request carries its <b>ChosenAt</b>, and
/// once the decision was replaced, the request completes nothing (<method>Complete</method>) and its confirmation stops and writes nothing.
/// Before it completes the workflow, the operation marks the decision as being completed (<method>OcuRush.Store.Decision.MarkCompleting</method>),
/// so that the scene process can tell the decision's own completion from a late one. It takes no lock and opens no transaction. A request for another
/// run than the current one, or one that arrives while a reset is in progress, is refused: it ends with OK and sends nothing, and the
/// confirmation stops without writing anything more (AD-5). Each such refusal, and each stop of the new analysis or the confirmation
/// because the run changed, a reset began or the decision was replaced or is gone (code <b>replaced</b>), is recorded as one refusal row of
/// <class>OcuRush.Engine.Log</class>; the confirmation's time-out, and a new analysis that stops because its decision (same <b>ChosenAt</b>) is no
/// longer <b>pending</b>, are not refusals and are not logged. Plain ObjectScript.
Class OcuRush.Production.ChoiceOperation Extends Ens.BusinessOperation
{

Parameter INVOCATION = "Queue";

/// The class whose <b>Now</b> is the elapsed-time counter (AD-19) that times the confirmation.
Parameter COUNTER = "OcuRush.Engine.Advance";

/// The <b>Source</b> of the engine log's rows of <method>Complete</method>.
Parameter COMPLETESOURCE = "OcuRush.Production.ChoiceOperation:Complete";

/// The <b>Source</b> of the engine log's rows of <method>Reanalyze</method>.
Parameter REANALYZESOURCE = "OcuRush.Production.ChoiceOperation:Reanalyze";

/// The <b>Source</b> of the engine log's rows of <method>Confirm</method>.
Parameter CONFIRMSOURCE = "OcuRush.Production.ChoiceOperation:Confirm";

/// The seconds between two reads of the issue while the confirmation waits.
Parameter POLLSECONDS = 0.5;

/// The seconds, from the return of the completion, after which the confirmation gives up and records <b>actionError</b>.
Parameter CONFIRMSECONDS = 20;

/// The text of the product's answer to a completion of a task that was completed already (HTTP 400).
Parameter NOTINWORKFLOW = "not in workflow status";

/// The seconds, from the start of the new analysis, after which <method>Reanalyze</method> gives up on the issue reaching <b>workflow</b>.
Parameter ANALYSISSECONDS = 10;

/// The seconds between two rounds of <method>Reanalyze</method>.
Parameter STAMPSECONDS = 0.1;

/// 1 when the operation refuses a request of the run <var>run</var> (AD-5): while a reset is in progress, or when <var>run</var> is not
/// the current run; else 0. Reads the game row and the run number, with no lock.
ClassMethod Refuses(run As %Integer) As %Boolean
{
    Return ##class(OcuRush.Engine.Reset).InProgress() || (run '= ##class(OcuRush.Engine.Reset).Run())
}

/// The code of the refusal of the run <var>run</var> (<method>Refuses</method>): <b>resetting</b> while a reset is in progress, else
/// <b>stale-run</b>.
ClassMethod RefusalCode(run As %Integer) As %String [ Private ]
{
    Return $Select(##class(OcuRush.Engine.Reset).InProgress(): "resetting", 1: "stale-run")
}

/// Records in <class>OcuRush.Engine.Log</class> that the work of <var>pRequest</var> was stopped at <var>source</var>, with the code
/// <var>code</var> (<b>resetting</b>, <b>stale-run</b> or <b>replaced</b>) and the words <var>what</var> for the work. The subject is the
/// request's scene.
ClassMethod Stopped(source As %String, code As %String, pRequest As OcuRush.Production.ChoiceRequest, what As %String) As %Status [ Private ]
{
    Return ##class(OcuRush.Engine.Log).Refusal(source, code, what _ " of the scene " _ pRequest.SceneId _ " of run " _ pRequest.Run _ " was stopped: " _ $Case(code, "resetting": "a reset is in progress.", "stale-run": "the current run is not " _ pRequest.Run _ ".", : "its decision was replaced or is gone."), pRequest.Run, pRequest.Day, pRequest.SceneId)
}

/// The product status of the issue status <var>status</var>: <b>confirmed</b> for <b>closed</b>, <b>actionError</b> for <b>workflow action
/// error</b> (any letter case), and "" for any other status, which is not final. Pure.
ClassMethod ProductStatusOf(status As %String) As %String
{
    Return $Case($ZConvert(status, "L"), ##class(OcuRush.Store.IssueCache).#CLOSED: "confirmed", ##class(OcuRush.Store.IssueCache).#ACTIONERROR: "actionError", : "")
}

/// 1 when the product's answer to a completion, the HTTP status <var>httpStatus</var> and the error text <var>errorText</var>, says that the
/// task was completed before: HTTP 400 with <parameter>NOTINWORKFLOW</parameter> in the text; else 0. Pure.
ClassMethod CompletedBefore(httpStatus As %Integer, errorText As %String) As %Boolean
{
    Return (httpStatus = 400) && (errorText [ ..#NOTINWORKFLOW)
}

/// In order: ends with OK, sending nothing, when <method>Refuses</method> refuses the run <b>pRequest.Run</b>; marks the request's decision
/// (the one whose <b>ChosenAt</b> is <b>pRequest.ChosenAt</b>) as being completed (<method>OcuRush.Store.Decision.MarkCompleting</method>), and
/// when no row changed (the decision was replaced or is gone) ends with OK, sending nothing, after one <b>replaced</b> refusal row; completes
/// the workflow of the issue <b>pRequest.IssueId</b> with the option <b>pRequest.Letter</b>, the call logged with the request's run, day and
/// scene; when the product answered that the task was completed before (<method>CompletedBefore</method>) and the decision is still
/// <b>pending</b> with that <b>ChosenAt</b>, unmarks it and takes the status of <method>Reanalyze</method> in place of the completion's; and then, whatever
/// was answered, runs <method>Confirm</method>. Returns that status, with any error of the confirmation's store writes added.
Method Complete(pRequest As OcuRush.Production.ChoiceRequest, Output pResponse As Ens.Response) As %Status
{
    Set tSC = $$$OK
    Try {
        If ..Refuses(pRequest.Run) {
            Do ..Stopped(..#COMPLETESOURCE, ..RefusalCode(pRequest.Run), pRequest, "The completion of the issue " _ pRequest.IssueId)
            Return $$$OK
        }
        If '##class(OcuRush.Store.Decision).MarkCompleting(pRequest.SceneId, pRequest.Run, pRequest.ChosenAt, 1) {
            Do ..Stopped(..#COMPLETESOURCE, "replaced", pRequest, "The completion of the issue " _ pRequest.IssueId)
            Return $$$OK
        }
        Set tSC = ##class(OcuRush.Product.Issues).CompleteWorkflow(pRequest.IssueId, pRequest.Letter, ..ContextOf(pRequest), .tHttp)
        If $$$ISERR(tSC) && ..CompletedBefore(tHttp, $System.Status.GetErrorText(tSC)) && (##class(OcuRush.Store.Decision).StatusOf(pRequest.SceneId, pRequest.Run, pRequest.ChosenAt) = "pending") {
            Do ##class(OcuRush.Store.Decision).MarkCompleting(pRequest.SceneId, pRequest.Run, pRequest.ChosenAt, 0)
            Set tSC = ..Reanalyze(pRequest, pRequest.ChosenAt)
        }
        Set tSC = $$$ADDSC(tSC, ..Confirm(pRequest, pRequest.ChosenAt))
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

/// The context of the product calls of <var>pRequest</var>: its run, day and scene.
ClassMethod ContextOf(pRequest As OcuRush.Production.ChoiceRequest) As %DynamicObject [ Private ]
{
    Return {"run": (pRequest.Run), "day": (pRequest.Day), "eventUid": (pRequest.SceneId)}
}

/// Has the product analyze the issue of <var>pRequest</var> again, because its workflow task was completed, and completes the new task with
/// <b>pRequest.Letter</b>. In order: the scene's kind comes from the store by SQL and its analysis process from
/// <method>OcuRush.Engine.Advance.AnalysisService</method> (no process is an error that names the scene); the analysis is started
/// (<method>OcuRush.Product.Issues.StartAnalysis</method>; a 400 that says the last analysis is still running counts as started); then, every
/// <parameter>STAMPSECONDS</parameter> for at most <parameter>ANALYSISSECONDS</parameter> (<method>OcuRush.Engine.Advance.Now</method>), each
/// round stops with OK, writing nothing, when <method>Refuses</method> refuses the run or the decision is no longer <b>pending</b> with
/// <var>chosenAt</var> (<method>OcuRush.Store.Decision.StatusOf</method>), and otherwise runs the product's status stamp
/// (<method>OcuRush.Product.Analysis.StampAnalyses</method>) and reads the issue (<method>ReadIssue</method>). At <b>workflow</b> it
/// completes the workflow again and returns that status. When the time is up it returns an error that names the issue. The new analysis runs
/// <b>OcuRush Scene</b> again, which composes the scene again from the product's data as it then stands and keeps that view in the store.
/// Just before the second completion it marks the decision as being completed again (<method>OcuRush.Store.Decision.MarkCompleting</method>); when no row
/// changed (the decision was replaced or is gone) it stops with OK after one <b>replaced</b> refusal row.
Method Reanalyze(pRequest As OcuRush.Production.ChoiceRequest, chosenAt As %String) As %Status [ Private ]
{
    Set tSC = $$$OK
    Try {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Kind FROM OcuRush_Store.Scene WHERE SceneId = ?", pRequest.SceneId)
        If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the scene " _ pRequest.SceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        Set tProcess = $Select(tRS.%Next(): ##class(OcuRush.Engine.Advance).AnalysisService(tRS.%GetData(1)), 1: "")
        If tProcess = "" $$$ThrowStatus($$$ERROR($$$GeneralError, "The scene " _ pRequest.SceneId _ " has no analysis process, so its issue " _ pRequest.IssueId _ " cannot be analyzed again."))
        Set tStarted = ##class(OcuRush.Product.Issues).StartAnalysis(pRequest.IssueId, tProcess, ..ContextOf(pRequest), .tHttp)
        If $$$ISERR(tStarted) && '((tHttp = 400) && ($System.Status.GetErrorText(tStarted) [ ##class(OcuRush.Engine.Advance).#STILLRUNNING)) $$$ThrowStatus(tStarted)
        Set tBegan = $ClassMethod(..#COUNTER, "Now"), tReady = 0
        While 'tReady {
            If ..Refuses(pRequest.Run) {
                Do ..Stopped(..#REANALYZESOURCE, ..RefusalCode(pRequest.Run), pRequest, "The new analysis")
                Return $$$OK
            }
            Set tStatus = ##class(OcuRush.Store.Decision).StatusOf(pRequest.SceneId, pRequest.Run, chosenAt)
            If tStatus '= "pending" {
                If tStatus = "" Do ..Stopped(..#REANALYZESOURCE, "replaced", pRequest, "The new analysis")
                Return $$$OK
            }
            $$$ThrowOnError(##class(OcuRush.Product.Analysis).StampAnalyses())
            Set tReady = ($ZConvert(..ReadIssue(pRequest), "L") = "workflow")
            If tReady Quit
            If $ClassMethod(..#COUNTER, "Now") - tBegan >= ..#ANALYSISSECONDS {
                $$$ThrowStatus($$$ERROR($$$GeneralError, "The issue " _ pRequest.IssueId _ " did not reach workflow within " _ ..#ANALYSISSECONDS _ " seconds of its new analysis, so the choice was not completed."))
            }
            Hang ..#STAMPSECONDS
        }
        If '##class(OcuRush.Store.Decision).MarkCompleting(pRequest.SceneId, pRequest.Run, chosenAt, 1) {
            Do ..Stopped(..#REANALYZESOURCE, "replaced", pRequest, "The new analysis")
            Return $$$OK
        }
        Set tSC = ##class(OcuRush.Product.Issues).CompleteWorkflow(pRequest.IssueId, pRequest.Letter, ..ContextOf(pRequest))
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

/// The status of the issue of <var>pRequest</var> as the data API's list gives it, the call logged with the request's run, day and scene;
/// it is kept in the issue cache (<method>OcuRush.Store.IssueCache.Note</method>). "" when the read failed or found no issue.
Method ReadIssue(pRequest As OcuRush.Production.ChoiceRequest) As %String [ Private ]
{
    If $$$ISERR(##class(OcuRush.Product.Dataset).ListRecords("issues", .tFound, 1000, ..ContextOf(pRequest), {"uid": (pRequest.IssueId)})) || (tFound.%Size() '= 1) Return ""
    Set tStatus = tFound.%Get(0).%Get("status")
    Do ##class(OcuRush.Store.IssueCache).Note(pRequest.IssueId, pRequest.Run, tStatus)
    Return tStatus
}

/// Waits for the product to settle the issue of <var>pRequest</var>, starting as soon as the completion has returned; <var>chosenAt</var> is
/// the <b>ChosenAt</b> of the decision the request works for. Each round, in order: stops, writing nothing more, when
/// <method>Refuses</method> refuses the run or when no decision of the scene has that <b>ChosenAt</b> any more
/// (<method>OcuRush.Store.Decision.StatusOf</method> gives "": it was replaced or is gone); reads the issue (<method>ReadIssue</method>; a
/// read that fails or finds no issue is a round that is not final and changes nothing) and keeps its status in the issue cache; and asks
/// <method>ProductStatusOf</method> for the decision's product status. A final value is written with
/// <method>OcuRush.Store.Decision.MarkProduct</method> from <b>awaiting</b>, for that <b>ChosenAt</b>, and ends the wait. Otherwise it waits
/// <parameter>POLLSECONDS</parameter> and reads again until <parameter>CONFIRMSECONDS</parameter> have passed
/// (<method>OcuRush.Engine.Advance.Now</method>), and then records <b>actionError</b>. Returns the error of a store write, if any.
Method Confirm(pRequest As OcuRush.Production.ChoiceRequest, chosenAt As %String) As %Status [ Private ]
{
    Set tSC = $$$OK
    Try {
        Set tBegan = $ClassMethod(..#COUNTER, "Now")
        Set tFinal = ""
        While tFinal = "" {
            If ..Refuses(pRequest.Run) {
                Do ..Stopped(..#CONFIRMSOURCE, ..RefusalCode(pRequest.Run), pRequest, "The confirmation")
                Return $$$OK
            }
            If ##class(OcuRush.Store.Decision).StatusOf(pRequest.SceneId, pRequest.Run, chosenAt) = "" {
                Do ..Stopped(..#CONFIRMSOURCE, "replaced", pRequest, "The confirmation")
                Return $$$OK
            }
            Set tFinal = ..ProductStatusOf(..ReadIssue(pRequest))
            If tFinal '= "" Quit
            If $ClassMethod(..#COUNTER, "Now") - tBegan >= ..#CONFIRMSECONDS Set tFinal = "actionError" Quit
            Hang ..#POLLSECONDS
        }
        Do ##class(OcuRush.Store.Decision).MarkProduct(pRequest.SceneId, pRequest.Run, "awaiting", tFinal, chosenAt)
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="OcuRush.Production.ChoiceRequest">
    <Method>Complete</Method>
  </MapItem>
</MapItems>
}

}
