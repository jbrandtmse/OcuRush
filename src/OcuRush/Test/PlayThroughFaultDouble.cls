/// A double of <class>OcuRush.Test.PlayThroughDouble</class> whose advance target is one millisecond, so that every advance is past its limit,
/// and which reports a scene as unreachable whatever was played, so that a test sees <method>OcuRush.Engine.PlayThrough.Run</method> turn both
/// into faults. Every other step is the engine's own and runs for real, so a test uses it only on a throwaway stack. This class has no tests
/// of its own.
Class OcuRush.Test.PlayThroughFaultDouble Extends OcuRush.Test.PlayThroughDouble
{

Parameter ADVANCETARGET = 0.001;

ClassMethod Unreachable(sceneObjects, events As %DynamicArray) As %DynamicArray
{
    Return [{"id": "never-played", "reason": "a double says so"}]
}

}
