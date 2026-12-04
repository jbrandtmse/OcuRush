/// A double of <class>OcuRush.Engine.World</class> that writes through <class>OcuRush.Test.WorldGatewayDouble</class>, so
/// a test can make <method>OcuRush.Engine.World.Apply</method> fail part-way. This class has no tests of its own.
Class OcuRush.Test.WorldStepDouble Extends OcuRush.Engine.World
{

Parameter GATEWAY = "OcuRush.Test.WorldGatewayDouble";

}
