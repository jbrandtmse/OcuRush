/// The production item <b>OcuRush Scene</b> (AD-2): the analysis process the product runs for the issue of a game event, because the
/// event's KPI names it as its <b>analysisService</b>. It looks its scene up by the issue's record uid, has the composer fill the
/// scene from the product (<class>OcuRush.Engine.Composer</class>), keeps the view in the store, writes the scene into the issue's
/// analysis and options (<class>OcuRush.Product.Analysis</class>) and waits on a task to <b>OcuRush Workflow</b>. When the product
/// completes the task, it has <class>OcuRush.Engine.Choice</class> carry the choice out, reports the action status of the workflow and
/// notes the closed issue in the issue cache (<method>OnResponse</method>). It never chooses content, takes the world lock only through <method>OcuRush.Engine.Choice.Apply</method>,
/// and never opens the issue object. A request for a scene of another run, for a scene that is gone, or while the game is being reset ends
/// the process at once and writes nothing (AD-5). Plain ObjectScript.
Class OcuRush.Production.SceneProcess Extends Ens.BusinessProcess [ ClassType = persistent ]
{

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
/// <b>decision</b>. An error is returned as the status, so the product marks the analysis failed.
Method OnRequest(pRequest As SC.Core.BP.Message.IssueAnalysisRequest, Output pResponse As Ens.Response) As %Status
{
    Set tSC = $$$OK
    Try {
        If ##class(OcuRush.Engine.Reset).InProgress() Return $$$OK
        Set tRun = ##class(OcuRush.Engine.Reset).Run()
        Set tGame = ##class(OcuRush.Store.Game).Current()
        Set tContext = {"run": (tRun), "day": ($Select($IsObject(tGame): tGame.Day, 1: 0))}
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("issues", .tFound, 1000, tContext, {"uid": (pRequest.issueId)}))
        If tFound.%Size() '= 1 Return $$$OK
        Set tScene = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tFound.%Get(0).impactedObjectId)
        If '$IsObject(tScene) || (tScene.Run '= tRun) Return $$$OK
        Set ..IssueUid = pRequest.issueId, ..SceneId = tScene.SceneId, ..Run = tScene.Run
        $$$ThrowOnError(##class(OcuRush.Engine.Composer).Compose(tScene, .tView))
        If '##class(OcuRush.Store.Scene).KeepView(..SceneId, ..Run, tView) Return $$$OK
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
/// (<method>OcuRush.Store.IssueCache.Note</method>), so that the advance's repair does not report a closed issue again. An error from
/// <b>Apply</b> is returned and nothing is reported, so the issue stays where it is. A refusal of <b>Apply</b> returns OK and reports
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
