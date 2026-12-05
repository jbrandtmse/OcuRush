/// A double of <class>OcuRush.Engine.Advance</class> whose start of an issue's analysis returns an error, so that a test can show what phase 2 does
/// with an issue it found and cannot start the analysis of. Every other step is the engine's own. This class has no tests of its own.
Class OcuRush.Test.AdvanceRaiseDouble Extends OcuRush.Engine.Advance
{

/// The text of the error <method>Analyze</method> returns.
Parameter FAILURE = "The double's analysis start failed on purpose.";

/// Returns <parameter>FAILURE</parameter> as an error, whatever the issue.
ClassMethod Analyze(issue As %String, kind As %String, context As %DynamicObject) As %Status [ Private ]
{
    Return $$$ERROR($$$GeneralError, ..#FAILURE)
}

}
