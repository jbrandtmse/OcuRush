/// A double of <class>OcuRush.Engine.Choice</class> that writes through <class>OcuRush.Test.LedgerGatewayDouble</class>, so a test can make
/// <method>OcuRush.Engine.Choice.Apply</method> fail part-way through its transaction. This class has no tests of its own.
Class OcuRush.Test.ChoiceStepDouble Extends OcuRush.Engine.Choice
{

Parameter GATEWAY = "OcuRush.Test.LedgerGatewayDouble";

}
