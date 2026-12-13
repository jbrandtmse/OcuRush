/// The gateway's issue analysis, its scene and the work a scene leaves behind (AD-1, AD-2, AD-5): the status stamp, the write of
/// a scene into an analysis, the report of a carried-out choice's action status, the clearing and counting of waiting scene processes and workflow tasks, and the reads of the scene item's
/// requests and of the tasks that check them. Every method that
/// reaches into the product in-process names its exception letter in its doc comment.
Class OcuRush.Product.Analysis Extends OcuRush.Product.Gateway
{

/// The product's task that moves an analysis whose process has sent a workflow task to <b>workflow</b>.
Parameter STAMPTASK = "SC.Core.Tasks.CheckIssueAnalysisStatus";

/// The workflow role of the tasks the scene process sends; the name of the production item that makes them.
Parameter ROLE = "OcuRush Workflow";

/// The start of the name of every production item OcuRush adds.
Parameter ITEMPREFIX = "OcuRush ";

/// The error code of a lock that was not acquired within its time (the deletion of a process that is still running gives up after about 10 seconds with it).
Parameter LOCKTIMEOUT = 5803;

/// The seconds, over the whole of <method>ClearSceneWork</method>, for which the deletion of a still running process is tried again; above the 25 seconds of the product's own wait for an action status.
Parameter CLEARSECONDS = 30;

/// Exception (a), analysis-status stamping: runs the product's status task (<parameter>STAMPTASK</parameter>, its OnTask
/// method; the product has no REST call for it) once. It moves each analysis that waits on a workflow task, and its issue, to
/// <b>workflow</b>, which the product otherwise does once a minute. A caller whose roles lack SQL <b>SELECT</b> on
/// <b>Ens.MessageHeader</b> gets an OK status and an analysis marked <b>failed</b>, so the engine role holds that grant. Nothing
/// is written to the current device: what the task prints is captured and discarded.
ClassMethod StampAnalyses() As %Status
{
    Set tSC = $$$OK
    Set tCapture = ..CaptureStart()
    Try {
        Set tSC = $Method($ClassMethod(..#STAMPTASK, "%New"), "OnTask")
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (f), the report of a carried-out choice, called by the scene process and, for a choice whose confirmation ended in
/// <b>actionError</b>, by the advance's repair (<method>OcuRush.Engine.Advance.RepairOne</method>, AD-3), which calls it only for an issue the
/// product's list of issues shows at <b>workflow action triggered</b>: on a <b>closed</b> issue the product blocks for 25 seconds and fails. Calls the product's
/// <b>SC.Core.Util.IssueUtil.WorkflowActionStatus</b> with the issue <var>issueUid</var> and the run status <var>status</var> of the
/// workflow action (<b>$$$OK</b> closes the issue; an error status puts it in <b>workflow action error</b>), without opening the
/// issue object. Called outside the world lock, and by the scene process after the choice's effects are committed and the issue cache says that the product's completion has returned
/// (<method>OcuRush.Production.SceneProcess.AwaitReport</method>). The product answers only once its completion of the workflow has returned and waits for it for at most 25 seconds, so a caller that
/// reports before that waits until then. Nothing is written to the current
/// device: what the product prints is captured and discarded. An empty <var>issueUid</var> is an error and nothing is called.
ClassMethod ReportAction(issueUid As %String, status As %Status) As %Status
{
    If issueUid = "" Return $$$ERROR($$$GeneralError, "The action status of a workflow needs the issue's uid, so nothing was reported.")
    Set tCapture = ..CaptureStart()
    Try {
        Set tSC = ##class(SC.Core.Util.IssueUtil).WorkflowActionStatus(issueUid, status)
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (b), writing analysis content inside the scene process, which the product allows only there: opens the analysis
/// <var>analysisId</var> (the ID of the request's <b>issueAnalysisId</b>) and sets its <b>processName</b>, its
/// <b>rootCauseAnalysis</b> (the view's situation), <b>impactAnalysis</b> (stakes) and <b>recommendation</b>, its
/// <b>supportingData</b> (<b>{sceneId, run, art, mood}</b>) and one option (<b>SC.Core.Data.Internal.ActionScenario</b>) for each
/// of the view's options: <b>optionNumber</b> its letter, <b>optionName</b> its label, <b>description</b> its outcome,
/// <b>feasibility</b> 1 and <b>recommended</b> 0. It saves the analysis and returns the workflow task request for the scene in
/// <var>task</var>: <b>%Actions</b> the letters joined by commas, <b>%Subject</b> the scene id and <b>%Message</b> the situation.
/// <b>severity</b> and <b>urgency</b> are not set. <var>view</var> is the dynamic object <method>OcuRush.Engine.Composer.Compose</method>
/// makes. An analysis that is not there is an error.
ClassMethod WriteScene(analysisId As %Integer, processName As %String, view As %DynamicObject, Output task) As %Status
{
    Set task = ""
    Try {
        Set tAnalysis = ##class(SC.Core.Data.Internal.IssueAnalysis).%OpenId(analysisId)
        If '$IsObject(tAnalysis) {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "The product holds no issue analysis " _ analysisId _ ", so the scene " _ view.sceneId _ " was not written."))
        }
        Set tAnalysis.processName = processName
        Set tAnalysis.rootCauseAnalysis = view.situation
        Set tAnalysis.impactAnalysis = view.stakes
        Set tAnalysis.recommendation = view.recommendation
        Set tAnalysis.supportingData = {"sceneId": (view.sceneId), "run": (view.run), "art": (view.art), "mood": (view.mood)}.%ToJSON()
        Set tLetters = ""
        Set tIter = view.options.%GetIterator()
        While tIter.%GetNext(, .tOption) {
            Set tScenario = ##class(SC.Core.Data.Internal.ActionScenario).%New()
            Set tScenario.optionNumber = tOption.letter
            Set tScenario.optionName = tOption.label
            Set tScenario.description = tOption.outcome
            Set tScenario.feasibility = 1
            Set tScenario.recommended = 0
            $$$ThrowOnError(tAnalysis.addScenario(tScenario))
            Set tLetters = tLetters _ $Select(tLetters = "": "", 1: ",") _ tOption.letter
        }
        $$$ThrowOnError(tAnalysis.%Save())
        Set tTask = ##class(EnsLib.Workflow.TaskRequest).%New()
        Set tTask.%Actions = tLetters
        Set tTask.%Subject = view.sceneId
        Set tTask.%Message = view.situation
        Set task = tTask
    } Catch ex {
        Set task = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// Exception (g), reset's clearing of the work a scene leaves: in order, aborts the queue of each production item named by
/// <method>OcuRush.Install.ProductionItems.List</method> whose queue holds a message; deletes each waiting process (an
/// <b>Ens.BusinessProcess</b> whose <b>%ConfigName</b> starts <parameter>ITEMPREFIX</parameter> and that is not completed); and deletes each
/// workflow task of the role <parameter>ROLE</parameter>, its worklist rows first. <var>cleared</var> returns
/// <b>{queues, processes, tasks}</b>, the number of each removed. A first error stops the clearing and is returned; a second
/// call finishes what it left. The deletion of a process waits while the process is still running (a scene process in its
/// <b>OnResponse</b>, which ends by itself once it sees the reset, or, blocked in the product's own wait for an action status, within 25 seconds) and then fails because the process has ended and its row is gone: a
/// deletion that fails and leaves no such row counts as removed. One that fails with a lock timeout (<parameter>LOCKTIMEOUT</parameter>, after about 10 seconds) while the row is still there is tried again, for at most
/// <parameter>CLEARSECONDS</parameter> seconds over the whole call; any other failure with the row still there, and the time running out, is the error. The engine role needs <b>%Ens_Queues:W</b> for the queue abort and SQL <b>SELECT</b> on the
/// process, task and worklist tables.
ClassMethod ClearSceneWork(Output cleared As %DynamicObject) As %Status
{
    Set cleared = {"queues": 0, "processes": 0, "tasks": 0}
    Set tBegan = $ZHorolog
    Set tCapture = ..CaptureStart()
    Set tSC = $$$OK
    Try {
        Set tIter = ##class(OcuRush.Install.ProductionItems).List().items.%GetIterator()
        While tIter.%GetNext(, .tItem) {
            If +##class(Ens.Queue).GetCount(tItem.name) > 0 {
                $$$ThrowOnError(##class(Ens.Queue).AbortQueue(tItem.name))
                Set cleared.queues = cleared.queues + 1
            }
        }
        Set tList = ..Ids("SELECT ID FROM Ens.BusinessProcess WHERE %ConfigName %STARTSWITH ? AND %IsCompleted = 0", ..#ITEMPREFIX), tPointer = 0
        While $ListNext(tList, tPointer, tId) {
            For {
                Set tDelete = ##class(Ens.BusinessProcess).%DeleteId(tId)
                If $$$ISOK(tDelete) || '##class(Ens.BusinessProcess).%ExistsId(tId) Quit
                If '$System.Status.Equals(tDelete, ..#LOCKTIMEOUT) || ($ZHorolog - tBegan >= ..#CLEARSECONDS) $$$ThrowStatus(tDelete)
            }
            Set cleared.processes = cleared.processes + 1
        }
        Set tTasks = ..Ids("SELECT ID FROM EnsLib_Workflow.TaskResponse WHERE %RoleName = ?", ..#ROLE), tTaskPointer = 0
        While $ListNext(tTasks, tTaskPointer, tTask) {
            Set tRows = ..Ids("SELECT ID FROM EnsLib_Workflow.Worklist WHERE Task = ?", tTask), tRowPointer = 0
            While $ListNext(tRows, tRowPointer, tRow) {
                $$$ThrowOnError(##class(EnsLib.Workflow.Worklist).%DeleteId(tRow))
            }
            $$$ThrowOnError(##class(EnsLib.Workflow.TaskResponse).%DeleteId(tTask))
            Set cleared.tasks = cleared.tasks + 1
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (g), the check of reset's clearing: the number of processes that wait, whatever their class: every
/// <b>Ens.BusinessProcess</b> whose <b>%ConfigName</b> starts <parameter>ITEMPREFIX</parameter> and that is not completed. Throws a status
/// when the table cannot be read.
ClassMethod WaitingProcessCount() As %Integer
{
    Return ..Count("SELECT COUNT(*) FROM Ens.BusinessProcess WHERE %ConfigName %STARTSWITH ? AND %IsCompleted = 0", ..#ITEMPREFIX)
}

/// Exception (g), the check of reset's clearing: the number of workflow tasks of the role <parameter>ROLE</parameter> (rows of
/// <b>EnsLib_Workflow.TaskResponse</b>), complete or not. Throws a status when the table cannot be read.
ClassMethod TaskCount() As %Integer
{
    Return ..Count("SELECT COUNT(*) FROM EnsLib_Workflow.TaskResponse WHERE %RoleName = ?", ..#ROLE)
}

/// Exception (g), the check of reset's purge: the number of requests to the item <b>OcuRush Scene</b> whose message header
/// (<b>Ens.MessageHeader</b>) has the status <var>status</var> (the product's numbers: 2 queued, 7 aborted, 9 completed). Throws a status
/// when the table cannot be read.
ClassMethod SceneRequestCount(status As %Integer) As %Integer
{
    Return ..Count("SELECT COUNT(*) FROM Ens.MessageHeader WHERE TargetConfigName = '" _ ##class(OcuRush.Install.ProductionItems).#SCENEITEM _ "' AND Status = ?", status)
}

/// Exception (g), the check of the workflow tasks reset deletes: the tasks of the role <parameter>ROLE</parameter> (rows of
/// <b>EnsLib_Workflow.TaskResponse</b>) in the order they were made, each as <b>{role, actions, subject, message, status, action}</b> (<b>status</b> the task's <b>%Status</b>, <b>action</b> its <b>%Action</b>, the option letter once completed). Throws a status
/// when the table cannot be read.
ClassMethod Tasks() As %DynamicArray
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT %RoleName, %Actions, %Subject, %Message, %Status, %Action FROM EnsLib_Workflow.TaskResponse WHERE %RoleName = ? ORDER BY ID", ..#ROLE)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the workflow tasks failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Set tTasks = []
    While tRS.%Next() {
        Do tTasks.%Push({"role": (tRS.%GetData(1)), "actions": (tRS.%GetData(2)), "subject": (tRS.%GetData(3)), "message": (tRS.%GetData(4)), "status": (tRS.%GetData(5)), "action": (tRS.%GetData(6))})
    }
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the workflow tasks failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Return tTasks
}

/// Exception (g): the values of the first column of the rows <var>sql</var> selects with the one argument <var>argument</var>, as a
/// $List, so that a deletion does not run under the cursor. Throws a status when the statement fails, also while its rows are read.
/// Reads only.
ClassMethod Ids(sql As %String, argument As %String) As %List [ Private ]
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, sql, argument)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the work a scene leaves failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Set tList = ""
    While tRS.%Next() {
        Set tList = tList _ $ListBuild(tRS.%GetData(1))
    }
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the work a scene leaves failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Return tList
}

/// Exception (g): the number a counting <var>sql</var> with the one argument <var>argument</var> returns. Throws a status when the
/// statement fails.
ClassMethod Count(sql As %String, argument As %String) As %Integer [ Private ]
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, sql, argument)
    If (tRS.%SQLCODE < 0) || 'tRS.%Next() $$$ThrowStatus($$$ERROR($$$GeneralError, "Counting the work a scene leaves failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Return +tRS.%GetData(1)
}

}
