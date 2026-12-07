/// The production item <b>OcuRush Scene</b> (AD-2): the analysis process the product runs for the issue of a game event, because the
/// event's KPI names it as its <b>analysisService</b>. It looks its scene up by the issue's record uid, has the composer fill the
/// scene from the product (<class>OcuRush.Engine.Composer</class>), keeps the view in the store, writes the scene into the issue's
/// analysis and options (<class>OcuRush.Product.Analysis</class>) and waits on a task to <b>OcuRush Workflow</b>. When the product
/// completes the task, it has <class>OcuRush.Engine.Choice</class> carry the choice out, reports the action status of the workflow and
/// notes the closed issue in the issue cache (<method>OnResponse</method>). It never chooses content, takes the world lock only through <method>OcuRush.Engine.Choice.Apply</method>,
/// and never opens the issue object. A request for a scene of another run, for a scene that is gone, for a scene that is already settled
/// (<b>applied</b> or <b>failed</b>), for another issue than the scene's, or while the game is being reset ends the process at once and writes
/// nothing (AD-5). Plain ObjectScript.
Class OcuRush.Production.SceneProcess Extends Ens.BusinessProcess [ ClassType = persistent ]
{

/// The <b>Source</b> of the engine log's rows of <method>OnRequest</method>.
Parameter LOGSOURCE = "OcuRush.Production.SceneProcess:OnRequest";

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

/// The task's answer. For the completion key <b>decision</b> it has <method>OcuRush.Engine.Choice.Apply</method> carry out the choice of
/// the scene <b>SceneId</b> of run <b>Run</b> with the letter <b>callresponse.%Action</b>, and when that applied the choice it reports the
/// action status OK of the issue <b>IssueUid</b> (<method>OcuRush.Product.Analysis.ReportAction</method>), after the engine's commit and
/// outside its lock; the report waits until the product's completion returns, about 5 seconds and sometimes 10, and then the product closes the issue.
/// When the report returned OK, it notes <b>closed</b> in the issue's <class>OcuRush.Store.IssueCache</class> row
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
        If tResult.applied {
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
