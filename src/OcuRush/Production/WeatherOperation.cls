/// The production item <b>OcuRush Weather</b> (AD-14): the operation that makes the day's weather reading. It has no adapter and no
/// polling: <b>OcuRush Entry</b> sends it an <class>OcuRush.Production.WeatherRequest</class> for each weather call the engine
/// recorded (<class>OcuRush.Store.WeatherCall</class>). For a day's <b>reading</b> it calls <method>OcuRush.Engine.Weather.Take</method>,
/// which holds the logic (refusals under AD-5, the reading from the kept forecast or the sample, the write), and records the outcome it
/// returns with <method>OcuRush.Store.WeatherCall.Finish</method>, which the advance waits for. For a <b>forecast</b> it calls
/// <method>OcuRush.Engine.Weather.Prefetch</method>, which fetches the forecast in this job, keeps it and records its own outcome. The item
/// has two jobs, so a reading is answered while the other job fetches. It holds no lock and makes no product call of its own.
/// Plain ObjectScript.
Class OcuRush.Production.WeatherOperation Extends Ens.BusinessOperation
{

Parameter INVOCATION = "Queue";

/// The class whose <b>Take</b> makes the reading; a test double may name another.
Parameter ENGINE = "OcuRush.Engine.Weather";

/// Makes the reading of <var>pRequest</var> and records the outcome of its call, or, for a <b>forecast</b> request, fetches and keeps the
/// forecast (<method>OcuRush.Engine.Weather.Prefetch</method> records that outcome itself). Returns an error only when the outcome could
/// not be recorded: a refusal or a failed write is an outcome, not an error.
Method Take(pRequest As OcuRush.Production.WeatherRequest, Output pResponse As Ens.Response) As %Status
{
    Set tSC = $$$OK
    Try {
        If pRequest.Kind = "forecast" {
            Do $ClassMethod(..#ENGINE, "Prefetch", pRequest.CallId, pRequest.Run, pRequest.Day, .tOutcome)
        } Else {
            Do $ClassMethod(..#ENGINE, "Take", pRequest.Run, pRequest.Day, pRequest.GameDate, pRequest.Mode, pRequest.Sample, .tOutcome)
            Do ##class(OcuRush.Store.WeatherCall).Finish(pRequest.CallId, tOutcome)
        }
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
