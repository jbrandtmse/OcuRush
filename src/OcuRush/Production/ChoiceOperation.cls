/// The production item <b>OcuRush Choice</b> (AD-3): the operation that completes the workflow of a chosen scene's issue in the product
/// (<method>OcuRush.Product.Issues.CompleteWorkflow</method>), which answers after about five seconds, and then waits for the product's
/// confirmation (<method>Confirm</method>): it reads the issue through the data API's list every half second, for at most twenty seconds,
/// keeps each status it reads in the issue cache (<class>OcuRush.Store.IssueCache</class>) and records the decision's product status
/// (<class>OcuRush.Store.Decision</class>): <b>confirmed</b> once the issue is <b>closed</b>, <b>actionError</b> once it is in
/// <b>workflow action error</b> or the time is up. It takes no lock and opens no transaction. A request for another run than the current
/// one, or one that arrives while a reset is in progress, is refused: it ends with OK and sends nothing, and the confirmation stops
/// without writing anything more (AD-5). Plain ObjectScript.
Class OcuRush.Production.ChoiceOperation Extends Ens.BusinessOperation
{

Parameter INVOCATION = "Queue";

/// The class whose <b>Now</b> is the elapsed-time counter (AD-19) that times the confirmation.
Parameter COUNTER = "OcuRush.Engine.Advance";

/// The seconds between two reads of the issue while the confirmation waits.
Parameter POLLSECONDS = 0.5;

/// The seconds, from the return of the completion, after which the confirmation gives up and records <b>actionError</b>.
Parameter CONFIRMSECONDS = 20;

/// 1 when the operation refuses a request of the run <var>run</var> (AD-5): while a reset is in progress, or when <var>run</var> is not
/// the current run; else 0. Reads the game row and the run number, with no lock.
ClassMethod Refuses(run As %Integer) As %Boolean
{
    Return ##class(OcuRush.Engine.Reset).InProgress() || (run '= ##class(OcuRush.Engine.Reset).Run())
}

/// The product status of the issue status <var>status</var>: <b>confirmed</b> for <b>closed</b>, <b>actionError</b> for <b>workflow action
/// error</b> (any letter case), and "" for any other status, which is not final. Pure.
ClassMethod ProductStatusOf(status As %String) As %String
{
    Return $Case($ZConvert(status, "L"), ##class(OcuRush.Store.IssueCache).#CLOSED: "confirmed", ##class(OcuRush.Store.IssueCache).#ACTIONERROR: "actionError", : "")
}

/// In order: ends with OK, sending nothing, when <method>Refuses</method> refuses the run <b>pRequest.Run</b>; otherwise completes the
/// workflow of the issue <b>pRequest.IssueId</b> with the option <b>pRequest.Letter</b>, the call logged with the request's run, day and
/// scene, and then, whatever the completion answered, runs <method>Confirm</method>. Returns the status of the completion, with any error
/// of the confirmation's store writes added.
Method Complete(pRequest As OcuRush.Production.ChoiceRequest, Output pResponse As Ens.Response) As %Status
{
    Set tSC = $$$OK
    Try {
        If ..Refuses(pRequest.Run) Return $$$OK
        Set tSC = ##class(OcuRush.Product.Issues).CompleteWorkflow(pRequest.IssueId, pRequest.Letter, {"run": (pRequest.Run), "day": (pRequest.Day), "eventUid": (pRequest.SceneId)})
        Set tSC = $$$ADDSC(tSC, ..Confirm(pRequest))
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

/// Waits for the product to settle the issue of <var>pRequest</var>, starting as soon as the completion has returned. Each round, in
/// order: stops, writing nothing more, when <method>Refuses</method> refuses the run; reads the issue through the data API's list, the
/// call logged with the request's run, day and scene (a read that fails or finds no issue is a round that is not final and changes
/// nothing); keeps the status it read in the issue cache (<method>OcuRush.Store.IssueCache.Note</method>); and asks
/// <method>ProductStatusOf</method> for the decision's product status. A final value is written with
/// <method>OcuRush.Store.Decision.MarkProduct</method> from <b>awaiting</b> and ends the wait. Otherwise it waits
/// <parameter>POLLSECONDS</parameter> and reads again until <parameter>CONFIRMSECONDS</parameter> have passed
/// (<method>OcuRush.Engine.Advance.Now</method>), and then records <b>actionError</b>. Returns the error of a store write, if any.
Method Confirm(pRequest As OcuRush.Production.ChoiceRequest) As %Status [ Private ]
{
    Set tSC = $$$OK
    Try {
        Set tContext = {"run": (pRequest.Run), "day": (pRequest.Day), "eventUid": (pRequest.SceneId)}
        Set tBegan = $ClassMethod(..#COUNTER, "Now")
        Set tFinal = ""
        While tFinal = "" {
            If ..Refuses(pRequest.Run) Return $$$OK
            If $$$ISOK(##class(OcuRush.Product.Dataset).ListRecords("issues", .tFound, 1000, tContext, {"uid": (pRequest.IssueId)})) && (tFound.%Size() = 1) {
                Set tStatus = tFound.%Get(0).%Get("status")
                Do ##class(OcuRush.Store.IssueCache).Note(pRequest.IssueId, pRequest.Run, tStatus)
                Set tFinal = ..ProductStatusOf(tStatus)
            }
            If tFinal '= "" Quit
            If $ClassMethod(..#COUNTER, "Now") - tBegan >= ..#CONFIRMSECONDS Set tFinal = "actionError" Quit
            Hang ..#POLLSECONDS
        }
        Do ##class(OcuRush.Store.Decision).MarkProduct(pRequest.SceneId, pRequest.Run, "awaiting", tFinal)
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
