/// Pins the reset registry (AD-5) and the check of the world-write declarations (AD-1 (e)): every method of the
/// gateway that names the exception letter (e) declares what it writes and the registry lists it, a write the
/// registry does not list is a fault that names its method, each registry entry is a table of the product that
/// the data API reads, every custom object of the game is in the registry, and the registry's signature changes with
/// its columns. Needs an installed instance.
Class OcuRush.Test.ResetRegistry Extends OcuRush.Test.ScratchCase
{

/// The sample class that holds one registered and five unregistered declarations.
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

/// The sample class gives exactly five faults, one for an unregistered column, one for an unregistered table inserted
/// into, one for an unregistered table written to, one for the unregistered second column of a two-column line and
/// one for a method with no declaration, each naming class and method; the registered sample and the registered
/// first column are not faults.
Method TestAnUnregisteredWriteIsAFault()
{
    Do ##class(OcuRush.Engine.ResetRegistry).CheckDeclarations([(..#DOUBLE)], .tFaults, .tChecked)
    Do $$$AssertEquals(tChecked, 6, "the six samples name the letter (e)")
    Do $$$AssertEquals(tFaults.%Size(), 5, "five faults: " _ tFaults.%ToJSON())
    Set tText = tFaults.%ToJSON()
    Do $$$AssertTrue(tText [ (..#DOUBLE _ ":UnregisteredColumn writes SC_Data.ProductInventory.expirationDate"), "the unregistered column is named: " _ tText)
    Do $$$AssertTrue(tText [ (..#DOUBLE _ ":UnregisteredTable inserts into SC_Data.Location"), "the unregistered table inserted into is named: " _ tText)
    Do $$$AssertTrue(tText [ (..#DOUBLE _ ":UnregisteredWriteTable writes SC_Data.Location, which is not in the reset registry"), "the unregistered table written to is named: " _ tText)
    Do $$$AssertTrue(tText [ (..#DOUBLE _ ":TwoColumns writes SC_Data.ProductInventory.expirationDate"), "the second column of a two-column line is checked: " _ tText)
    Do $$$AssertTrue(tText '[ (..#DOUBLE _ ":TwoColumns writes SC_Data.ProductInventory.quantity"), "the registered first column is not a fault: " _ tText)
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
        Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords(tEntry.api, .tRows, 1000, "", tEntry.%Get("scope")), tEntry.api _ " is read")
        Do $$$AssertEquals(##class(OcuRush.Engine.ResetRegistry).Entry(tEntry.table).api, tEntry.api, tEntry.table _ " is found by its name")
    }
    Do $$$AssertEquals(tSeen, 5, "the registry lists five tables")
}

/// Every custom object of the game (<method>OcuRush.Install.CustomObjects.List</method>) is a table that the engine
/// inserts into through the data API, so the registry lists it as <b>SC_Data.&lt;objectName&gt;</b> and a reset deletes
/// its game rows.
Method TestEveryCustomObjectIsInTheRegistry()
{
    Set tIter = ##class(OcuRush.Install.CustomObjects).List().objects.%GetIterator()
    Set tSeen = 0
    While tIter.%GetNext(, .tObject) {
        Set tSeen = tSeen + 1
        Do $$$AssertTrue($IsObject(##class(OcuRush.Engine.ResetRegistry).Entry("SC_Data." _ tObject.objectName)), tObject.objectName _ " is in the reset registry")
    }
    Do $$$AssertTrue(tSeen > 0, "the custom objects were read: " _ tSeen)
}

/// The registry's signature is the JSON text of its tables, so a registry that differs from it in one column of one
/// entry (<class>OcuRush.Test.ResetRegistryDouble</class>) has another signature, and a snapshot taken before such a
/// change reads as stale.
Method TestTheSignatureFollowsTheColumns()
{
    Set tSignature = ##class(OcuRush.Engine.ResetRegistry).Signature()
    Do $$$AssertEquals(tSignature, ##class(OcuRush.Engine.ResetRegistry).Tables().%ToJSON(), "the signature is the registry's tables as JSON text")
    Do $$$AssertNotEquals(##class(OcuRush.Test.ResetRegistryDouble).Signature(), tSignature, "one more column gives another signature")
}

}
