/// The production item <b>OcuRush Scene</b> (AD-2): the analysis process the product runs for the issue of a game event, because the
/// event's KPI names it as its <b>analysisService</b>. It looks its scene up by the issue's record uid, has the composer fill the
/// scene from the product (<class>OcuRush.Engine.Composer</class>), keeps the view in the store, writes the scene into the issue's
/// analysis and options (<class>OcuRush.Product.Analysis</class>) and waits on a task to <b>OcuRush Workflow</b>. It never chooses
/// content, takes no lock, and never opens the issue object. A request for a scene of another run, for a scene that is gone, or while
/// the game is being reset ends the process at once and writes nothing (AD-5). Plain ObjectScript.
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

/// The task's answer. It changes nothing yet; the decision is applied in a later story.
Method OnResponse(request As Ens.Request, ByRef response As Ens.Response, callrequest As Ens.Request, callresponse As Ens.Response, pCompletionKey As %String) As %Status
{
    Return $$$OK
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
