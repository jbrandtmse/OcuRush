/// A reset registry that differs from <class>OcuRush.Engine.ResetRegistry</class> in one column of its first entry, so
/// that <class>OcuRush.Test.ResetRegistry</class> can show that the signature follows the registry's columns. This
/// class has no tests of its own.
Class OcuRush.Test.ResetRegistryDouble Extends OcuRush.Engine.ResetRegistry
{

/// The registry's tables, with the column <b>expirationDate</b> added to the first entry.
ClassMethod Tables() As %DynamicArray
{
    Set tTables = ##class(OcuRush.Engine.ResetRegistry).Tables()
    Do tTables.%Get(0).columns.%Push("expirationDate")
    Return tTables
}

}
