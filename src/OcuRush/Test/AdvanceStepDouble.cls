/// A double of <class>OcuRush.Engine.Advance</class> whose world step is <class>OcuRush.Test.WorldStepDouble</class>, so that
/// <method>OcuRush.Engine.World.Apply</method> fails on its first quantity write, after the lots of the plan were inserted, and a
/// test can show that the whole advance rolls back. Every other step is the engine's own. This class has no tests of its own.
Class OcuRush.Test.AdvanceStepDouble Extends OcuRush.Engine.Advance
{

Parameter WORLD = "OcuRush.Test.WorldStepDouble";

}
