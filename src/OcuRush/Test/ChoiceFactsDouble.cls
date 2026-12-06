/// A double of <class>OcuRush.Engine.Choice</class> that makes the private <method>OcuRush.Engine.Choice.Facts</method> callable, so that a test can
/// read what it answers for a kind of scene with no facts without a season scene of that kind. This class has no tests of its own.
Class OcuRush.Test.ChoiceFactsDouble Extends OcuRush.Engine.Choice
{

/// <method>OcuRush.Engine.Choice.Facts</method> for the scene <var>sceneId</var> of run <var>run</var> with <var>seen</var> as <method>OcuRush.Engine.Choice.Seen</method> gives it.
ClassMethod FactsOf(sceneId As %String, run As %Integer, seen As %DynamicObject, Output facts As %DynamicObject) As %Status
{
    Return ..Facts(sceneId, run, seen, .facts)
}

}
