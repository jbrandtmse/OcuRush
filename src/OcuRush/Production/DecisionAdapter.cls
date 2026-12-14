/// The inbound adapter of <b>OcuRush Entry</b> (AD-3, AD-14): it polls the store for decisions and weather calls not yet sent and hands each
/// one to the service.
/// Each pass, unless a reset is in progress, takes the ids <method>OcuRush.Store.Decision.Unsent</method> lists in order; for each
/// one that <method>OcuRush.Store.Decision.Claim</method> takes, it builds an <class>OcuRush.Production.ChoiceRequest</class> from the
/// claimed row and calls the service's <b>ProcessInput</b>, stopping at the first error. It then does the same for the ids
/// <method>OcuRush.Store.WeatherCall.Unsent</method> lists, building an <class>OcuRush.Production.WeatherRequest</class> from each row
/// <method>OcuRush.Store.WeatherCall.Claim</method> takes; it hands over weather calls of both kinds, a day's reading and a forecast fetched
/// ahead. It then waits <property>PollSeconds</property> (0.02 s by default, so that a click waits at most that long, plus the rest of the pass, to be sent)
/// itself and asks the service to call it again at once, because the service never waits less than one second between calls. A
/// claim is not undone by the adapter: a request whose send failed is not sent again (a forecast request the item cannot take yet is put back
/// by the item, <method>OcuRush.Store.WeatherCall.Unclaim</method>). Before its pass, when <method>OcuRush.Engine.Restart.Due</method> says the production has started since
/// the last start duty, it runs the duty (<method>OcuRush.Engine.Restart.Run</method>), which makes product calls and takes the turn and the world lock; the pass itself takes no lock, opens no
/// transaction and makes no product call. It returns the error, if any, for the service to log.
Class OcuRush.Production.DecisionAdapter Extends Ens.InboundAdapter
{

/// The seconds the adapter waits between two passes.
Property PollSeconds As %Numeric(MINVAL = 0.01) [ InitialExpression = 0.02 ];

/// The adapter's own wait replaces the inherited call interval, which the service raises to at least one second.
Parameter SETTINGS = "PollSeconds:Basic,-CallInterval";

/// One pass over the unsent decisions and weather calls, then the wait described in the class description. Returns the first error of the pass.
Method OnTask() As %Status
{
    Set tSC = $$$OK
    Try {
        If ##class(OcuRush.Engine.Restart).Due() Do ##class(OcuRush.Engine.Restart).Run()
        If '##class(OcuRush.Engine.Reset).InProgress() {
            Set tIds = ##class(OcuRush.Store.Decision).Unsent(), tPointer = 0
            While $ListNext(tIds, tPointer, tId) {
                If '##class(OcuRush.Store.Decision).Claim(tId, .tRow) Continue
                Set tRequest = ##class(OcuRush.Production.ChoiceRequest).%New()
                Set tRequest.Run = tRow.run, tRequest.Day = tRow.day, tRequest.SceneId = tRow.sceneId, tRequest.IssueId = tRow.issueId, tRequest.Letter = tRow.letter, tRequest.ChosenAt = tRow.chosenAt
                Set tSC = ..BusinessHost.ProcessInput(tRequest)
                If $$$ISERR(tSC) Quit
            }
            If $$$ISOK(tSC) {
                Set tIds = ##class(OcuRush.Store.WeatherCall).Unsent(), tPointer = 0
                While $ListNext(tIds, tPointer, tId) {
                    If '##class(OcuRush.Store.WeatherCall).Claim(tId, .tRow) Continue
                    Set tRequest = ##class(OcuRush.Production.WeatherRequest).%New()
                    Set tRequest.CallId = tRow.id, tRequest.Run = tRow.run, tRequest.Day = tRow.day, tRequest.GameDate = tRow.gameDate, tRequest.Mode = tRow.mode, tRequest.Sample = tRow.sample, tRequest.Kind = tRow.kind
                    Set tSC = ..BusinessHost.ProcessInput(tRequest)
                    If $$$ISERR(tSC) Quit
                }
            }
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Hang ..PollSeconds
    Set ..BusinessHost.%WaitForNextCallInterval = 0
    Return tSC
}

}
