/// A double of <class>OcuRush.Engine.Weather</class> for the guards of <method>OcuRush.Engine.Weather.Prefetch</method> and <method>OcuRush.Engine.Weather.Ahead</method>
/// (<class>OcuRush.Test.WeatherGuard</class>). It makes no request to the forecast service: <method>Fetch</method> answers with the text of a recorded sample, and
/// the mode in <b>^||OcuRush.WeatherGuard("mode")</b> (process-private; <method>Behave</method> sets it, <method>Clear</method> kills it) says what else it does.
/// <b>resetting</b>: <method>Fetch</method> marks the game resetting. <b>stale-run</b>: <method>Fetch</method> adds one to the run. <b>throw-fetch</b>: <method>Fetch</method> throws.
/// <b>throw-late</b>: the first <method>Stale</method> that this process makes while it holds the world lock throws (<method>ThrewLate</method>). <b>throw-needs</b>: <method>Needs</method> throws.
/// With no mode it does what the engine does. <method>Fetches</method> counts the calls of <method>Fetch</method>, and <method>Checks</method> says, for each call of <method>Stale</method>,
/// whether this process held the world lock. This class has no tests of its own.
Class OcuRush.Test.WeatherGuardDouble Extends OcuRush.Engine.Weather
{

/// The sample whose text <method>Fetch</method> answers with.
Parameter SAMPLE = "nws-2026-12-07";

/// Sets the mode of this process and zeroes the counts.
ClassMethod Behave(mode As %String)
{
    Do ..Clear()
    Set ^||OcuRush.WeatherGuard("mode") = mode
}

/// Kills the mode and the counts of this process.
ClassMethod Clear()
{
    Kill ^||OcuRush.WeatherGuard
}

/// The number of calls of <method>Fetch</method> since <method>Behave</method>.
ClassMethod Fetches() As %Integer
{
    Return +$Get(^||OcuRush.WeatherGuard("fetches"))
}

/// Counts the call, does what the mode says, and answers with a recorded sample's text, as the service would.
ClassMethod Fetch(url As %String, seconds As %Integer, agent As %String) As %String [ Language = objectscript ]
{
    Set tCalls = $Increment(^||OcuRush.WeatherGuard("fetches"))
    Set tMode = $Get(^||OcuRush.WeatherGuard("mode"))
    If tMode = "throw-fetch" $$$ThrowStatus($$$ERROR($$$GeneralError, "the double stopped the fetch"))
    If tMode = "resetting" Do ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    If tMode = "stale-run" Set ^OcuRush.Run = $Get(^OcuRush.Run) + 1
    Return {"status": 200, "text": (##class(OcuRush.Test.Weather).SampleText(..#SAMPLE))}.%ToJSON()
}

/// The world lock at each call of <method>Stale</method> since <method>Behave</method>, in order: 1 when this process held it, else 0 (for example <b>01</b>).
ClassMethod Checks() As %String
{
    Return $Get(^||OcuRush.WeatherGuard("held"))
}

/// 1 when, in the mode <b>throw-late</b>, a call of <method>Stale</method> threw while this process held the world lock, else 0.
ClassMethod ThrewLate() As %Boolean
{
    Return +$Get(^||OcuRush.WeatherGuard("late"))
}

/// The engine's check, recorded in <method>Checks</method>; in the mode <b>throw-late</b> the first call made while this process holds the world lock throws.
ClassMethod Stale(run As %Integer) As %String [ Private ]
{
    Set tHeld = ##class(OcuRush.Engine.WorldLock).Held()
    Set ^||OcuRush.WeatherGuard("held") = $Get(^||OcuRush.WeatherGuard("held")) _ tHeld
    If ($Get(^||OcuRush.WeatherGuard("mode")) = "throw-late") && tHeld && '$Get(^||OcuRush.WeatherGuard("late")) {
        Set ^||OcuRush.WeatherGuard("late") = 1
        $$$ThrowStatus($$$ERROR($$$GeneralError, "the double stopped the check under the world lock"))
    }
    Return ##super(run)
}

/// The engine's rule, except that in the mode <b>throw-needs</b> it throws.
ClassMethod Needs(forecasts As %DynamicArray, next As %Integer, now As %String = "") As %Boolean
{
    If $Get(^||OcuRush.WeatherGuard("mode")) = "throw-needs" $$$ThrowStatus($$$ERROR($$$GeneralError, "the double stopped the rule"))
    Return ##super(forecasts, next, now)
}

}
