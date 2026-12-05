/// Test support for <class>OcuRush.Test.ContentLoader</class>: a content loader whose day checks fail with a
/// runtime error, so that a test can see <method>OcuRush.Content.Loader.Load</method> turn an unexpected error into
/// one fault. It reads no file itself, and nothing but that test uses it.
Class OcuRush.Test.FailingLoader Extends OcuRush.Content.Loader
{

/// Fails with a division by zero.
Method CheckDays(season As %DynamicObject) [ Private ]
{
    Set tZero = 0
    Set tResult = 1 / tZero
}

}
