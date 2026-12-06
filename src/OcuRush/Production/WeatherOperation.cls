/// The production item <b>OcuRush Weather</b> (AD-14): the operation that makes the day's weather reading. It has no adapter and no
/// polling: <b>OcuRush Entry</b> sends it an <class>OcuRush.Production.WeatherRequest</class> for each weather call the advance
/// recorded (<class>OcuRush.Store.WeatherCall</class>). For a request it calls <method>OcuRush.Engine.Weather.Take</method>, which
/// holds the logic (refusals under AD-5, the live fetch, the fallback, the write), and records the outcome it returns with
/// <method>OcuRush.Store.WeatherCall.Finish</method>, which the advance waits for. It holds no lock and makes no product call of its own.
/// Plain ObjectScript.
Class OcuRush.Production.WeatherOperation Extends Ens.BusinessOperation
{

Parameter INVOCATION = "Queue";

/// The class whose <b>Take</b> makes the reading; a test double may name another.
Parameter ENGINE = "OcuRush.Engine.Weather";

/// Makes the reading of <var>pRequest</var> and records the outcome of its call. Returns an error only when the outcome could not be
/// recorded: a refusal or a failed write is an outcome, not an error.
Method Take(pRequest As OcuRush.Production.WeatherRequest, Output pResponse As Ens.Response) As %Status
{
    Set tSC = $$$OK
    Try {
        Do $ClassMethod(..#ENGINE, "Take", pRequest.Run, pRequest.Day, pRequest.GameDate, pRequest.Mode, pRequest.Sample, .tOutcome)
        Do ##class(OcuRush.Store.WeatherCall).Finish(pRequest.CallId, tOutcome)
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="OcuRush.Production.WeatherRequest">
    <Method>Take</Method>
  </MapItem>
</MapItems>
}

}
