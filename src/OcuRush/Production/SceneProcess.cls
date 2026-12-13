/// The production item <b>OcuRush Scene</b> (AD-2): the analysis process the product runs for the issue of a game event, because the
/// event's KPI names it as its <b>analysisService</b>. It looks its scene up by the issue's record uid, has the composer fill the
/// scene from the product (<class>OcuRush.Engine.Composer</class>), keeps the view in the store, writes the scene into the issue's
/// analysis and options (<class>OcuRush.Product.Analysis</class>) and waits on a task to <b>OcuRush Workflow</b>. When the product
/// completes the task, it has <class>OcuRush.Engine.Choice</class> carry the choice out, waits in its own code for the product to be ready for the action status, reports it and
/// notes the closed issue in the issue cache (<method>OnResponse</method>); a reset ends that wait. It never chooses content, takes the world lock only through <method>OcuRush.Engine.Choice.Apply</method>,
/// and never opens the issue object. A request for a scene of another run, for a scene that is gone, for a scene that is already settled
/// (<b>applied</b> or <b>failed</b>), for another issue than the scene's, or while the game is being reset ends the process at once and writes
/// nothing (AD-5). Plain ObjectScript.
Class OcuRush.Production.SceneProcess Extends Ens.BusinessProcess [ ClassType = persistent ]
{

/// The <b>Source</b> of the engine log's rows of <method>OnRequest</method>.
Parameter LOGSOURCE = "OcuRush.Production.SceneProcess:OnRequest";

/// The <b>Source</b> of the engine log's row of the wait in <method>OnResponse</method>.
Parameter REPORTSOURCE = "OcuRush.Production.SceneProcess:OnResponse";

/// The class whose <b>Now</b> is the elapsed-time counter (AD-19) that times the wait.
Parameter COUNTER = "OcuRush.Engine.Advance";

/// The seconds, from the end of <b>Apply</b>, after which the wait gives up on the signal and the report is made as it would be with none.
Parameter REPORTSECONDS = 15;

/// The seconds between two looks at the issue cache while the wait runs.
Parameter REPORTPOLL = 0.1;

/// The uid of the product's issue the process analyzes.
Property IssueUid As %String(MAXLEN = 256);

/// The id of the scene, the issue's impacted object.
Property SceneId As %String(MAXLEN = 64);

/// The run the scene belongs to.
Property Run As %Integer;

/// The analysis request of the product. In order: ends with OK, changing nothing, while a reset is in progress; reads the issue
/// <b>pRequest.issueId</b> through the data API's list of issues (the product answers a read of one issue with HTTP 500 while its analysis
/// runs), whose <b>impactedObjectId</b> is the scene id; ends the same way when the product holds no such issue, the store holds no
/// scene of that id or the scene's run is not the current run; keeps the issue, scene and run in the process's properties; composes the
/// scene; keeps the view in the store (ending as above when no row of the scene and run is left); writes the scene into the
/// analysis <b>pRequest.issueAnalysisId</b> and its options; and sends the task of the scene to <b>OcuRush Workflow</b>, completion key
/// <b>decision</b>. Each of the endings with OK above writes one refusal row of <class>OcuRush.Engine.Log</class>, with the code
/// <b>resetting</b>, <b>issue-gone</b> (the list does not hold exactly one issue), <b>stale-run</b> (no scene row of the impacted object, or
/// the scene of another run), <b>scene-settled</b> (the scene is <b>applied</b> or <b>failed</b>), <b>not-its-issue</b> (the scene holds an issue,
/// and it is not <b>pRequest.issueId</b>) or <b>scene-gone</b> (no row was left to keep the view). The two checks that follow the run check
/// compose, keep and send nothing. An error is returned as the status, so the product marks the analysis failed.
Method OnRequest(pRequest As SC.Core.BP.Message.IssueAnalysisRequest, Output pResponse As Ens.Response) As %Status
{
    Set tSC = $$$OK
    Try {
        Set tRun = ##class(OcuRush.Engine.Reset).Run()
        Set tGame = ##class(OcuRush.Store.Game).Current()
        Set tDay = $Select($IsObject(tGame): tGame.Day, 1: "")
        If ##class(OcuRush.Engine.Reset).InProgress() {
            Do ##class(OcuRush.Engine.Log).Refusal(..#LOGSOURCE, "resetting", "The scene request for the issue " _ pRequest.issueId _ " was ended: a reset is in progress.", tRun, tDay, pRequest.issueId)
            Return $$$OK
        }
        Set tContext = {"run": (tRun), "day": ($Select(tDay = "": 0, 1: tDay))}
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("issues", .tFound, 1000, tContext, {"uid": (pRequest.issueId)}))
        If tFound.%Size() '= 1 {
            Do ##class(OcuRush.Engine.Log).Refusal(..#LOGSOURCE, "issue-gone", "The scene request was ended: the product's list holds " _ tFound.%Size() _ " issues with the uid " _ pRequest.issueId _ ", not 1.", tRun, tDay, pRequest.issueId)
            Return $$$OK
        }
        Set tSceneId = tFound.%Get(0).impactedObjectId
        Set tScene = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tSceneId)
        If '$IsObject(tScene) || (tScene.Run '= tRun) {
            Do ##class(OcuRush.Engine.Log).Refusal(..#LOGSOURCE, "stale-run", "The scene request was ended: the store holds no scene " _ tSceneId _ " of run " _ tRun _ " for the issue " _ pRequest.issueId _ ".", tRun, tDay, tSceneId)
            Return $$$OK
        }
        If (tScene.Status = "applied") || (tScene.Status = "failed") {
            Do ##class(OcuRush.Engine.Log).Refusal(..#LOGSOURCE, "scene-settled", "The scene request was ended: the scene " _ tSceneId _ " is already " _ tScene.Status _ ".", tRun, tDay, tSceneId)
            Return $$$OK
        }
        If (tScene.IssueId '= "") && (tScene.IssueId '= pRequest.issueId) {
            Do ##class(OcuRush.Engine.Log).Refusal(..#LOGSOURCE, "not-its-issue", "The scene request was ended: the issue " _ pRequest.issueId _ " is not the issue of the scene " _ tSceneId _ ".", tRun, tDay, tSceneId)
            Return $$$OK
        }
        Set ..IssueUid = pRequest.issueId, ..SceneId = tScene.SceneId, ..Run = tScene.Run
        $$$ThrowOnError(##class(OcuRush.Engine.Composer).Compose(tScene, .tView))
        If '##class(OcuRush.Store.Scene).KeepView(..SceneId, ..Run, tView) {
            Do ##class(OcuRush.Engine.Log).Refusal(..#LOGSOURCE, "scene-gone", "The scene request was ended: no row of the scene " _ ..SceneId _ " of run " _ ..Run _ " was left to keep its view, or it is settled.", ..Run, tDay, ..SceneId)
            Return $$$OK
        }
        $$$ThrowOnError(##class(OcuRush.Product.Analysis).WriteScene(pRequest.issueAnalysisId, pRequest.targetProcess, tView, .tTask))
        $$$ThrowOnError(..SendRequestAsync("OcuRush Workflow", tTask, 1, "decision"))
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

/// What the wait of <method>OnResponse</method> does next, from whether the run is <var>refused</var> (a reset is in progress, or the run is not the current one), the status
/// <var>cached</var> that <class>OcuRush.Store.IssueCache</class> holds for the issue ("" when there is no row) and the <var>seconds</var> the wait has run, one of <b>end</b>, <b>report</b> or <b>wait</b>:
/// <b>end</b> for a refused run, <b>closed</b> and <b>workflow action error</b> (the product has settled the issue, so there is nothing to report); <b>report</b> for <b>workflow action triggered</b> (the product's
/// completion has returned, so the report is answered at once), for no row, and once <parameter>REPORTSECONDS</parameter> have passed; <b>wait</b> otherwise. The letter case of the status does not matter. Pure.
ClassMethod ReportStep(refused As %Boolean, cached As %String, seconds As %Numeric) As %String
{
    If refused Return "end"
    Set tCached = $ZConvert(cached, "L")
    If (tCached = ##class(OcuRush.Store.IssueCache).#CLOSED) || (tCached = ##class(OcuRush.Store.IssueCache).#ACTIONERROR) Return "end"
    If (tCached = ##class(OcuRush.Store.IssueCache).#TRIGGERED) || (tCached = "") || (seconds >= ..#REPORTSECONDS) Return "report"
    Return "wait"
}

/// The wait that stands between the carried-out choice and the report: every <parameter>REPORTPOLL</parameter> seconds, timed with <method>OcuRush.Engine.Advance.Now</method>, asks <method>ReportStep</method> what to do
/// with the run's state (a reset in progress or another run, read from <class>OcuRush.Engine.Reset</class>) and the issue's cache row, and returns <b>report</b> or <b>end</b>. It reads the store only, never the product (AD-3).
/// For an <b>end</b> that a refused run caused, it writes one refusal row of <class>OcuRush.Engine.Log</class> (<b>resetting</b> or <b>stale-run</b>) with this scene as the subject. Throws a status when a read fails.
Method AwaitReport() As %String [ Private ]
{
    Set tBegan = $ClassMethod(..#COUNTER, "Now")
    For {
        Set tCode = $Select(##class(OcuRush.Engine.Reset).InProgress(): "resetting", ..Run '= ##class(OcuRush.Engine.Reset).Run(): "stale-run", 1: "")
        Set tStep = ..ReportStep(tCode '= "", $Select(tCode '= "": "", 1: ##class(OcuRush.Store.IssueCache).StatusOf(..IssueUid, ..Run)), $ClassMethod(..#COUNTER, "Now") - tBegan)
        If tStep '= "wait" Quit
        Hang ..#REPORTPOLL
    }
    If (tStep = "end") && (tCode '= "") {
        Set tGame = ##class(OcuRush.Store.Game).Current()
        Do ##class(OcuRush.Engine.Log).Refusal(..#REPORTSOURCE, tCode, "The report of the action status of the issue " _ ..IssueUid _ " was ended: " _ $Select(tCode = "resetting": "a reset is in progress.", 1: "the current run is not " _ ..Run _ "."), ..Run, $Select($IsObject(tGame): tGame.Day, 1: ""), ..SceneId)
    }
    Return tStep
}

/// The task's answer. For the completion key <b>decision</b> it has <method>OcuRush.Engine.Choice.Apply</method> carry out the choice of
/// the scene <b>SceneId</b> of run <b>Run</b> with the letter <b>callresponse.%Action</b>, and when that applied the choice it waits
/// (<method>AwaitReport</method>), in this process's own code, until the issue cache says that the product's completion has returned
/// (<b>workflow action triggered</b>, which <b>OcuRush Choice</b> notes with its first read after the completion), and then reports the action
/// status OK of the issue <b>IssueUid</b> (<method>OcuRush.Product.Analysis.ReportAction</method>), after the engine's commit and outside its lock; the product answers at
/// once then and closes the issue. The wait ends without a report, returning OK, when a reset is in progress or the run is not the current one, or when the cache says the issue is <b>closed</b> or in <b>workflow action error</b>; with no cache row, or no signal after
/// <parameter>REPORTSECONDS</parameter>, the report is made as if the signal had come, and its answer is returned. When the report returned OK, it notes <b>closed</b> in the issue's <class>OcuRush.Store.IssueCache</class> row
/// (<method>OcuRush.Store.IssueCache.Note</method>), so that a read of the state, which uses the cache until the product status is final, shows
/// it closed. An error from
/// <b>Apply</b> is returned and nothing is reported, so the issue stays where it is; <b>Apply</b> counts that error for the scene, and the second
/// one on the scene's own decision marks the scene and the decision <b>failed</b>. A refusal of <b>Apply</b> returns OK and reports
/// nothing; for the refusal <b>expired</b> (the decision was still <b>pending</b> 15 seconds or more after it was recorded) <b>Apply</b> has stored
/// the decision <b>failed</b>, and nothing else is written or reported. Another completion key does nothing. The issue object is never opened.
Method OnResponse(request As Ens.Request, ByRef response As Ens.Response, callrequest As Ens.Request, callresponse As Ens.Response, pCompletionKey As %String) As %Status
{
    If pCompletionKey '= "decision" Return $$$OK
    Set tSC = $$$OK
    Try {
        $$$ThrowOnError(##class(OcuRush.Engine.Choice).Apply(..SceneId, ..Run, callresponse.%Action, .tResult))
        If tResult.applied && (..AwaitReport() = "report") {
            Set tSC = ##class(OcuRush.Product.Analysis).ReportAction(..IssueUid, $$$OK)
            If $$$ISOK(tSC) Do ##class(OcuRush.Store.IssueCache).Note(..IssueUid, ..Run, ##class(OcuRush.Store.IssueCache).#CLOSED)
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

Storage Default
{
<Data name="SceneProcessDefaultData">
<Subscript>"SceneProcess"</Subscript>
<Value name="1">
<Value>IssueUid</Value>
</Value>
<Value name="2">
<Value>SceneId</Value>
</Value>
<Value name="3">
<Value>Run</Value>
</Value>
</Data>
<DefaultData>SceneProcessDefaultData</DefaultData>
<Type>%Storage.Persistent</Type>
}

}
