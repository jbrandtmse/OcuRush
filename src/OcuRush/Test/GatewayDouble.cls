/// A double of <class>OcuRush.Product.Cubes</class> and <class>OcuRush.Product.DataModel</class> (and so of
/// <class>OcuRush.Product.Gateway</class>) with its cube task, its synchronization task and its issue cube synchronization task swapped for
/// <class>OcuRush.Test.CubeTaskDouble</class>, so a test can run <method>RebuildAllCubes</method> and
/// <method>SynchAllCubes</method> and <method>RetryOnLock</method> over a task it controls, and with its REST port set to 1, where nothing
/// listens, so that <method>Rest</method> fails in transport. This class has no tests of its own.
Class OcuRush.Test.GatewayDouble Extends (OcuRush.Product.Cubes, OcuRush.Product.DataModel)
{

Parameter CUBETASK = "OcuRush.Test.CubeTaskDouble";

Parameter SYNCHTASK = "OcuRush.Test.CubeTaskDouble";

Parameter ISSUESYNCHTASK = "OcuRush.Test.CubeTaskDouble";

Parameter PORT = 1;

}
