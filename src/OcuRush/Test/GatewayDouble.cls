/// <class>OcuRush.Product.Gateway</class> with its cube task swapped for
/// <class>OcuRush.Test.CubeTaskDouble</class>, so a test can run <method>RebuildAllCubes</method> and
/// <method>RetryOnLock</method> over a task it controls. This class has no tests of its own.
Class OcuRush.Test.GatewayDouble Extends OcuRush.Product.Gateway
{

Parameter CUBETASK = "OcuRush.Test.CubeTaskDouble";

}
