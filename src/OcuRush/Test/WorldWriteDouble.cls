/// The samples of a world-write declaration (AD-1 (e)) that <class>OcuRush.Test.ResetRegistry</class> checks against
/// the reset registry: six methods with empty bodies, each naming the exception letter (e). One is declared and
/// registered, and five each fail one rule. This class has no tests of its own.
Class OcuRush.Test.WorldWriteDouble Extends %RegisteredObject
{

/// Exception (e), a sample whose declaration is in the registry.
/// Writes SC_Data.ProductInventory: quantity
ClassMethod RegisteredWrite()
{
}

/// Exception (e), a sample that writes a column the registry does not list.
/// Writes SC_Data.ProductInventory: expirationDate
ClassMethod UnregisteredColumn()
{
}

/// Exception (e), a sample that inserts into a table the registry does not list.
/// Inserts SC_Data.Location
ClassMethod UnregisteredTable()
{
}

/// Exception (e), a sample that writes a column of a table the registry does not list.
/// Writes SC_Data.Location: locationName
ClassMethod UnregisteredWriteTable()
{
}

/// Exception (e), a sample that writes two columns, the first registered and the second not.
/// Writes SC_Data.ProductInventory: quantity, expirationDate
ClassMethod TwoColumns()
{
}

/// Exception (e), a sample that declares nothing.
ClassMethod NoDeclaration()
{
}

}
