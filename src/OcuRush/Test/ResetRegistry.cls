/// Pins the reset registry (AD-5) and the check of the world-write declarations (AD-1 (e)): every method of the
/// gateway that names the exception letter (e) declares what it writes and the registry lists it, a write the
/// registry does not list is a fault that names its method, and each registry entry is a table of the product that
/// the data API reads. Needs an installed instance.
Class OcuRush.Test.ResetRegistry Extends OcuRush.Test.ScratchCase
{

/// The sample class that holds one registered and three unregistered declarations.
Parameter DOUBLE = "OcuRush.Test.WorldWriteDouble";

/// The package whose methods may write into the product's tables.
Parameter PRODUCTPACKAGE = "OcuRush.Product.";

/// Every compiled class of the gateway's package, as a dynamic array of names.
ClassMethod ProductClasses() As %DynamicArray
{
    Set tClasses = []
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Name FROM %Dictionary.CompiledClass WHERE Name %STARTSWITH ? ORDER BY Name", ..#PRODUCTPACKAGE)
    While tRS.%Next() {
        Do tClasses.%Push(tRS.%GetData(1))
    }
    Return tClasses
}

/// The number of own methods of <var>classes</var> whose description names the exception letter (e), counted with
/// the letter reader of <class>OcuRush.Test.Boundary</class>.
ClassMethod LetterE(classes As %DynamicArray) As %Integer
{
    Set tCount = 0
    Set tIter = classes.%GetIterator()
    While tIter.%GetNext(, .tClass) {
        Set tDef = ##class(%Dictionary.ClassDefinition).%OpenId(tClass)
        For i = 1:1:tDef.Methods.Count() {
            Set tText = ##class(OcuRush.Test.Boundary).Text(tDef.Methods.GetAt(i).Description)
            If $ListFind($ListFromString(##class(OcuRush.Test.Boundary).Letters(tText)), "e") Set tCount = tCount + 1
        }
    }
    Return tCount
}

/// Every method of the gateway that names the letter (e) declares only registered tables and columns, and the check
/// counted as many such methods as there are.
Method TestEveryWorldWriteIsInTheRegistry()
{
    Set tClasses = ..ProductClasses()
    Do $$$AssertTrue(tClasses.%Size() > 5, "the gateway's classes were read: " _ tClasses.%Size())
    Do ##class(OcuRush.Engine.ResetRegistry).CheckDeclarations(tClasses, .tFaults, .tChecked)
    Do $$$AssertEquals(tFaults.%Size(), 0, "faults: " _ tFaults.%ToJSON())
    Do $$$AssertEquals(tChecked, ..LetterE(tClasses), "the check read every method that names the letter (e)")
}

/// The sample class gives exactly three faults, one for an unregistered column, one for an unregistered table and one
/// for a method with no declaration, each naming class and method; the registered sample is not a fault.
Method TestAnUnregisteredWriteIsAFault()
{
    Do ##class(OcuRush.Engine.ResetRegistry).CheckDeclarations([(..#DOUBLE)], .tFaults, .tChecked)
    Do $$$AssertEquals(tChecked, 4, "the four samples name the letter (e)")
    Do $$$AssertEquals(tFaults.%Size(), 3, "three faults: " _ tFaults.%ToJSON())
    Set tText = tFaults.%ToJSON()
    Do $$$AssertTrue(tText [ (..#DOUBLE _ ":UnregisteredColumn writes SC_Data.ProductInventory.expirationDate"), "the unregistered column is named: " _ tText)
    Do $$$AssertTrue(tText [ (..#DOUBLE _ ":UnregisteredTable inserts into SC_Data.Location"), "the unregistered table is named: " _ tText)
    Do $$$AssertTrue(tText [ (..#DOUBLE _ ":NoDeclaration names the exception letter (e) and declares"), "the method with no declaration is named: " _ tText)
    Do $$$AssertTrue(tText '[ "RegisteredWrite", "the registered sample is not a fault: " _ tText)
}

/// Each entry names a table of the product (a compiled class of SC.Data), and the data API name it lists reads.
Method TestEachEntryIsAReadableTable()
{
    Set tIter = ##class(OcuRush.Engine.ResetRegistry).Tables().%GetIterator()
    Set tSeen = 0
    While tIter.%GetNext(, .tEntry) {
        Set tSeen = tSeen + 1
        Do $$$AssertTrue(tEntry.table ? 1"SC_Data."1A.AN, tEntry.table _ " is a table of SC_Data")
        Set tClass = "SC.Data." _ $Piece(tEntry.table, ".", 2)
        Do $$$AssertTrue(##class(%Dictionary.CompiledClass).%ExistsId(tClass), tEntry.table _ " is the compiled class " _ tClass)
        Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords(tEntry.api, .tRows), tEntry.api _ " is read")
        Do $$$AssertEquals(##class(OcuRush.Engine.ResetRegistry).Entry(tEntry.table).api, tEntry.api, tEntry.table _ " is found by its name")
    }
    Do $$$AssertEquals(tSeen, 4, "the registry lists four tables")
}

}
