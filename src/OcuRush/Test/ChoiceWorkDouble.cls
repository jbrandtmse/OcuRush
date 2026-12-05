/// A double of <class>OcuRush.Engine.Choice</class> whose work always returns an error and refuses nothing, so that a test can make
/// <method>OcuRush.Engine.Choice.Apply</method> return an error while a reset is under way or for a run that is no longer the current one.
/// Every other step is the engine's own. This class has no tests of its own.
Class OcuRush.Test.ChoiceWorkDouble Extends OcuRush.Engine.Choice
{

/// The text of the error <method>Work</method> returns.
Parameter FAILURE = "The double's work failed on purpose.";

/// Returns <parameter>FAILURE</parameter> as an error, with day 1 as the scene's day.
ClassMethod Work(sceneId As %String, run As %Integer, letter As %String, Output result As %DynamicObject, Output day As %String) As %Status [ Private ]
{
    Set day = 1, result = {"refusal": ""}
    Return $$$ERROR($$$GeneralError, ..#FAILURE)
}

}
