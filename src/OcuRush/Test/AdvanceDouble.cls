/// A double of <class>OcuRush.Engine.Advance</class> for a test that needs the settle step at once and a real analysis: it
/// settles a scene as soon as phase 2 found its issue (<parameter>SCENESECONDS</parameter> is 0), names the analysis process of
/// <class>OcuRush.Test.Issues</class>, which the product does not have, so that phase 2 starts one failed analysis, and fails the
/// last step of phase 2 (<method>MarkOpen</method>) while <method>Fail</method> is on, so that a test can stop phase 2 before it
/// opens the day. Every other step is the engine's own and runs for real, so a test uses it only on a throwaway stack. This class
/// has no tests of its own.
Class OcuRush.Test.AdvanceDouble Extends OcuRush.Engine.Advance
{

Parameter SCENESECONDS = 0;

/// The text of the error <method>MarkOpen</method> returns while <method>Fail</method> is on.
Parameter FAILURE = "The double's day opening failed on purpose.";

/// The analysis process the product does not have.
ClassMethod AnalysisService(kind As %String) As %String
{
    Return ##class(OcuRush.Test.Issues).#NOPROCESS
}

/// Returns <parameter>FAILURE</parameter> as an error while <method>Fail</method> is on, and changes nothing; otherwise the
/// engine's own step.
ClassMethod MarkOpen(run As %Integer, day As %Integer, issues As %DynamicObject) As %Status [ Private ]
{
    If $Get(^||OcuRush.Test.AdvanceDouble) = "fail-open" Return $$$ERROR($$$GeneralError, ..#FAILURE)
    Return ##super(run, day, issues)
}

/// Turns the failure of <method>MarkOpen</method> on (1) or off (0), for this process.
ClassMethod Fail(on As %Boolean)
{
    If on {
        Set ^||OcuRush.Test.AdvanceDouble = "fail-open"
    } Else {
        Kill ^||OcuRush.Test.AdvanceDouble
    }
}

}
