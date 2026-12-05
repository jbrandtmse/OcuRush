/// A double of <class>OcuRush.Test.PlayThroughDouble</class> whose advance target is one millisecond, so that every advance is past its limit,
/// which reports a scene as unreachable whatever was played, so that a test sees <method>OcuRush.Engine.PlayThrough.Run</method> turn both
/// into faults, and which lists one literal text field whatever the season marks, so that the test sees <b>Run</b> put the list into its report.
/// Every other step is the engine's own and runs for real, so a test uses it only on a throwaway stack. This class has no tests of its own.
Class OcuRush.Test.PlayThroughFaultDouble Extends OcuRush.Test.PlayThroughDouble
{

Parameter ADVANCETARGET = 0.001;

ClassMethod Unreachable(sceneObjects, events As %DynamicArray) As %DynamicArray
{
    Return [{"id": "never-played", "reason": "a double says so"}]
}

ClassMethod Literal(season As %RegisteredObject) As %DynamicArray
{
    Return [{"file": "a-double/season.json", "path": "$"}]
}

}
