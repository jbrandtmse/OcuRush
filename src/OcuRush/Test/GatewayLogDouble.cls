/// <class>OcuRush.Product.Gateway</class> with its call log swapped for <class>OcuRush.Test.CallLogDouble</class>,
/// so a test can send a real request whose row cannot be written. This class has no tests of its own.
Class OcuRush.Test.GatewayLogDouble Extends OcuRush.Product.Gateway
{

Parameter CALLLOG = "OcuRush.Test.CallLogDouble";

}
