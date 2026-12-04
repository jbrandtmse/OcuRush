/// The production item <b>OcuRush Choice</b> (AD-3): the operation that completes the workflow of a chosen scene's issue in the product
/// (<method>OcuRush.Product.Issues.CompleteWorkflow</method>), which answers after about five seconds. It writes nothing in the store,
/// takes no lock and opens no transaction. A request for another run than the current one, or one that arrives while a reset is in
/// progress, is refused: it ends with OK and sends nothing (AD-5). Plain ObjectScript.
Class OcuRush.Production.ChoiceOperation Extends Ens.BusinessOperation
{

Parameter INVOCATION = "Queue";

/// In order: ends with OK, sending nothing, while a reset is in progress or when <b>pRequest.Run</b> is not the current run; otherwise
/// completes the workflow of the issue <b>pRequest.IssueId</b> with the option <b>pRequest.Letter</b>, the call logged with the request's
/// run, day and scene. Returns the status of the completion.
Method Complete(pRequest As OcuRush.Production.ChoiceRequest, Output pResponse As Ens.Response) As %Status
{
    Set tSC = $$$OK
    Try {
        If ##class(OcuRush.Engine.Reset).InProgress() || (pRequest.Run '= ##class(OcuRush.Engine.Reset).Run()) Return $$$OK
        Set tSC = ##class(OcuRush.Product.Issues).CompleteWorkflow(pRequest.IssueId, pRequest.Letter, {"run": (pRequest.Run), "day": (pRequest.Day), "eventUid": (pRequest.SceneId)})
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
