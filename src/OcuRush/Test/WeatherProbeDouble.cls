/// A double of <class>OcuRush.Engine.Weather</class> whose <method>Call</method> first records what the advance holds when it calls the
/// weather (whether this process holds the world lock, the game's status and how many <class>OcuRush.Store.Scene</class> rows the day has
/// already), in the process-private global <b>^||OcuRush.WeatherProbe</b>, and then makes the real call. <method>Probe</method> returns the
/// record. While <method>Quiet</method> is on, the game is first marked <b>resetting</b>, so that the polling job of <b>OcuRush Entry</b> claims nothing and
/// the call is never answered; the test puts the game row back. This class has no tests of its own.
Class OcuRush.Test.WeatherProbeDouble Extends OcuRush.Engine.Weather
{

/// Records the state, then makes the real call.
ClassMethod Call(run As %Integer, day As %Integer, date As %String, sample As %String, Output reading As %DynamicObject) As %Status
{
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.Scene WHERE Run = ? AND Day = ?", run, day)
    Set ^||OcuRush.WeatherProbe = $Increment(^||OcuRush.WeatherProbe)
    Set ^||OcuRush.WeatherProbe("held") = ##class(OcuRush.Engine.WorldLock).Held()
    Set ^||OcuRush.WeatherProbe("status") = $Select($IsObject(tGame): tGame.Status, 1: "")
    Set ^||OcuRush.WeatherProbe("scenes") = $Select(tRS.%Next(): +tRS.%GetData(1), 1: -1)
    Set ^||OcuRush.WeatherProbe("day") = day
    If $Get(^||OcuRush.WeatherProbe("quiet")) Do ##class(OcuRush.Test.ChoiceHosts).PausePoll()
    Return ##super(run, day, date, sample, .reading)
}

/// What the last <method>Call</method> of this process recorded, as <b>{calls, held, status, scenes, day}</b>.
ClassMethod Probe() As %DynamicObject
{
    Return {"calls": (+$Get(^||OcuRush.WeatherProbe)), "held": (+$Get(^||OcuRush.WeatherProbe("held"))), "status": ($Get(^||OcuRush.WeatherProbe("status"))), "scenes": (+$Get(^||OcuRush.WeatherProbe("scenes"), -1)), "day": ($Get(^||OcuRush.WeatherProbe("day")))}
}

/// Turns on (1) or off (0) the pause of the polling job that makes the call unanswered, for this process. <method>Clear</method> turns it off.
ClassMethod Quiet(on As %Boolean)
{
    Set ^||OcuRush.WeatherProbe("quiet") = +on
}

/// Forgets the record, and turns <method>Quiet</method> off.
ClassMethod Clear()
{
    Kill ^||OcuRush.WeatherProbe
}

}
