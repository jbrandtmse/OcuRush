/// A double of <class>OcuRush.Engine.Choice</class> whose last write fails: the decision is not marked <b>applied</b>, after the scene was marked and after the choice's later effects were
/// stored as consequence rows, so that a test shows the rows go with the rollback. Every other step is the engine's own. This class has no tests of its own.
Class OcuRush.Test.ChoiceLaterDouble Extends OcuRush.Engine.Choice
{

/// An error for the decision's change to <b>applied</b>, which is the last write of <method>OcuRush.Engine.Choice.Carry</method>; anything else is the engine's own.
ClassMethod MarkApplied(table As %String, sceneId As %String, run As %Integer, from As %String, to As %String = "applied", message As %String = "") As %Status [ Private ]
{
    If (table = "Decision") && (to = "applied") Return $$$ERROR($$$GeneralError, "The double refuses to mark the decision applied.")
    Return ##super(table, sceneId, run, from, to, message)
}

}
