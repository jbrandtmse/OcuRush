/// A double of <class>OcuRush.Engine.Advance</class> for a test that needs the settle step at once and a real analysis: it
/// settles a scene as soon as phase 2 found its issue, and fails a scene still <b>raising</b> at once (<parameter>SCENESECONDS</parameter> is 0), names the analysis process of
/// <class>OcuRush.Test.Issues</class>, which the product does not have, so that phase 2 starts one failed analysis (the engine's own while <method>RealAnalysis</method> is on), and fails the
/// last step of phase 2 (<method>MarkOpen</method>) while <method>Fail</method> is on, so that a test can stop phase 2 before it
/// opens the day, and passes the early refusal check, and the weather call that follows it (<class>OcuRush.Test.WeatherSkipDouble</class>),
/// while <method>SkipEarlyCheck</method> is on. Every other step is the engine's
/// own and runs for real, so a test uses it only on a throwaway stack. This class has no tests of its own.
Class OcuRush.Test.AdvanceDouble Extends OcuRush.Engine.Advance
{

Parameter SCENESECONDS = 0;

Parameter WEATHER = "OcuRush.Test.WeatherSkipDouble";

/// The text of the error <method>MarkOpen</method> returns while <method>Fail</method> is on.
Parameter FAILURE = "The double's day opening failed on purpose.";

/// The analysis process the product does not have, or the engine's own while <method>RealAnalysis</method> is on.
ClassMethod AnalysisService(kind As %String) As %String
{
    If $Get(^||OcuRush.Test.AdvanceDouble("real-analysis")) Return ##super(kind)
    Return ##class(OcuRush.Test.Issues).#NOPROCESS
}

/// Makes <method>AnalysisService</method> name the engine's own analysis process (1) or the one the product does not have (0), for this process, so that a day this double
/// leaves <b>raising</b> holds an analysis the scene process takes up.
ClassMethod RealAnalysis(on As %Boolean)
{
    If on {
        Set ^||OcuRush.Test.AdvanceDouble("real-analysis") = 1
    } Else {
        Kill ^||OcuRush.Test.AdvanceDouble("real-analysis")
    }
}

/// Returns <parameter>FAILURE</parameter> as an error while <method>Fail</method> is on, and changes nothing; otherwise the
/// engine's own step.
ClassMethod MarkOpen(run As %Integer, day As %Integer, issues As %DynamicObject) As %Status [ Private ]
{
    If $Get(^||OcuRush.Test.AdvanceDouble) = "fail-open" Return $$$ERROR($$$GeneralError, ..#FAILURE)
    Return ##super(run, day, issues)
}

/// <method>MarkOpen</method> called from outside, with the same arguments, so that a test can show what it does when the game moved on.
ClassMethod OpenDay(run As %Integer, day As %Integer, issues As %DynamicObject) As %Status
{
    Return ..MarkOpen(run, day, issues)
}

/// Turns the failure of <method>MarkOpen</method> on (1) or off (0), for this process.
ClassMethod Fail(on As %Boolean)
{
    If on {
        Set ^||OcuRush.Test.AdvanceDouble = "fail-open"
    } Else {
        ZKill ^||OcuRush.Test.AdvanceDouble
    }
}

/// While <method>SkipEarlyCheck</method> is on, the refusal check made before the plan (with no plan) lets the advance go on, so
/// that a test reaches the check under the lock through <method>Advance</method>; the check under the lock is the engine's own.
ClassMethod Refusal(game, plan, Output code As %String) As %String [ Private ]
{
    If $Get(^||OcuRush.Test.AdvanceDouble("skip-early")) && '$IsObject(plan) {
        Set code = ""
        Return ""
    }
    Return ##super(game, plan, .code)
}

/// Turns the skip of the early refusal check on (1) or off (0), for this process.
ClassMethod SkipEarlyCheck(on As %Boolean)
{
    If on {
        Set ^||OcuRush.Test.AdvanceDouble("skip-early") = 1
    } Else {
        Kill ^||OcuRush.Test.AdvanceDouble("skip-early")
    }
}

}
