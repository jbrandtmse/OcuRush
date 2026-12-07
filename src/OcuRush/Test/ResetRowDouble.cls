/// A double of <class>OcuRush.Engine.Reset</class> that changes the rows one table's restore is given, so that a test can show what the reset does
/// when the product's tables and the restore disagree. <method>Phantom</method> adds a game row to the rows <b>SC_Data.RushEvent</b> lists, a row the
/// product does not hold, so that its delete through the data API fails in a worker. <method>Lowered</method> makes the listed quantity of one kit lot
/// read one below what the product holds, so that the SQL restore finds the lot holding another quantity than the one listed. Every other step is the
/// engine's own and runs for real, so a test uses it only on a throwaway stack. <method>Clear</method> turns both off. This class has no tests of its own.
Class OcuRush.Test.ResetRowDouble Extends OcuRush.Engine.Reset
{

/// The uid of the game row the product does not hold.
Parameter PHANTOMUID = "OCR-0-D0-phantom-1";

/// Makes the restore of <b>SC_Data.RushEvent</b> list one more game row, <parameter>PHANTOMUID</parameter>.
ClassMethod Phantom()
{
    Set ^||OcuRush.Test.ResetRowDouble("phantom") = 1
}

/// Makes the restore of <b>SC_Data.ProductInventory</b> list the lot <var>uid</var> with a quantity one below the one it holds.
ClassMethod Lowered(uid As %String)
{
    Set ^||OcuRush.Test.ResetRowDouble("lowered") = uid
}

/// Turns the changes off.
ClassMethod Clear()
{
    Kill ^||OcuRush.Test.ResetRowDouble
}

/// Changes the listed rows as asked, then restores the table as the engine does.
ClassMethod RestoreTable(entry As %DynamicObject, rows As %DynamicArray, context As %DynamicObject) As %Status [ Private ]
{
    If $Get(^||OcuRush.Test.ResetRowDouble("phantom")) && (entry.table = "SC_Data.RushEvent") {
        Do rows.%Push({"uid": (..#PHANTOMUID)})
    }
    Set tUid = $Get(^||OcuRush.Test.ResetRowDouble("lowered"))
    If (tUid '= "") && (entry.table = "SC_Data.ProductInventory") {
        Set tIter = rows.%GetIterator()
        While tIter.%GetNext(, .tRow) {
            If tRow.uid = tUid Do tRow.%Set("quantity", tRow.quantity - 1)
        }
    }
    Return ##super(entry, rows, context)
}

}
