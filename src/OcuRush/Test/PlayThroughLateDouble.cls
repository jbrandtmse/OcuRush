/// A double of <class>OcuRush.Test.PlayThroughGameDouble</class> that waits no time for a decision to read <b>applied</b> and whose decisions
/// read <b>pending</b>, so that the first choice of a game runs past its wait, which <method>OcuRush.Engine.PlayThrough.Game</method> turns
/// into a fault. Every other step is the engine's own and runs for real, so a test uses it only on a throwaway stack. This class has no tests
/// of its own.
Class OcuRush.Test.PlayThroughLateDouble Extends OcuRush.Test.PlayThroughGameDouble
{

Parameter APPLIEDSECONDS = 0;

ClassMethod DecisionStatus(state As %DynamicObject, sceneId As %String) As %String [ Private ]
{
    Return "pending"
}

}
