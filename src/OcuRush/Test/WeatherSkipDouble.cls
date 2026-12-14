/// A double of <class>OcuRush.Engine.Weather</class> for <class>OcuRush.Test.AdvanceDouble</class>: while that double's
/// <method>OcuRush.Test.AdvanceDouble.SkipEarlyCheck</method> is on, <method>Call</method> makes no call and returns OK with no reading, because a game that is
/// being reset would never answer it; otherwise it is the engine's own. This class has no tests of its own.
Class OcuRush.Test.WeatherSkipDouble Extends OcuRush.Engine.Weather
{

/// Makes no call while the early refusal check is skipped; otherwise the real call.
ClassMethod Call(run As %Integer, day As %Integer, date As %String, sample As %String, Output reading As %DynamicObject) As %Status
{
    If $Get(^||OcuRush.Test.AdvanceDouble("skip-early")) {
        Set reading = ""
        Return $$$OK
    }
    Return ##super(run, day, date, sample, .reading)
}

}
