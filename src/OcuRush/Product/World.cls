/// The gateway's world writes (AD-1 exception (e)): the two writes the day's world step makes to
/// <b>SC_Data.ProductInventory</b>, each one typed method that declares its table and columns. They are the only SQL
/// the step runs; its reads go through the documented data API (<method>OcuRush.Product.Dataset.ListRecords</method>).
/// Each checks <b>SQLCODE</b> and the affected row count and returns an error status in plain words, and neither writes
/// <b>recordCreatedTime</b> or <b>lastUpdatedTime</b>. Neither opens or ends a transaction: the caller's does.
Class OcuRush.Product.World Extends OcuRush.Product.Gateway
{

/// The prefix of the uid of every lot the step inserts (AD-5).
Parameter LOTPREFIX = "OCR-";

/// The unit of measure of a lot the step inserts.
Parameter LOTUOM = "Each";

/// Exception (e), the day's world writes: inserts one lot into the product's stock. <var>uid</var> must start
/// <parameter>LOTPREFIX</parameter>, <var>quantity</var> is a whole number above 0, and <var>expirationDate</var> and
/// <var>storageDate</var> are game dates, ISO <b>YYYY-MM-DD</b>, written as that date at 00:00:00. A <var>uid</var>
/// that already exists fails the write (the uid index, SQLCODE -119), and so does any statement that does not insert
/// exactly one row.
/// Inserts SC_Data.ProductInventory
ClassMethod InsertLot(uid As %String, productId As %String, siteLocationId As %String, quantity As %Integer, expirationDate As %String, storageDate As %String) As %Status
{
    If $Extract(uid, 1, $Length(..#LOTPREFIX)) '= ..#LOTPREFIX {
        Return $$$ERROR($$$GeneralError, "A lot the world step inserts has a uid that starts " _ ..#LOTPREFIX _ "; '" _ uid _ "' does not, so nothing was inserted.")
    }
    If (productId = "") || (siteLocationId = "") {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " needs a part and a location, so nothing was inserted.")
    }
    If '$IsValidNum(quantity, 0, 1) {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " needs a whole quantity above 0; it was given '" _ quantity _ "', so nothing was inserted.")
    }
    For tDate = expirationDate, storageDate {
        If tDate '? 4N1"-"2N1"-"2N {
            Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " needs ISO dates (YYYY-MM-DD); it was given '" _ tDate _ "', so nothing was inserted.")
        }
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO SC_Data.ProductInventory (uid, productId, siteLocationId, quantity, quantityUom, storageDate, expirationDate) VALUES (?, ?, ?, ?, ?, ?, ?)", uid, productId, siteLocationId, quantity, ..#LOTUOM, storageDate _ " 00:00:00", expirationDate _ " 00:00:00")
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " was not inserted: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    If tRS.%ROWCOUNT '= 1 {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " was not inserted: the statement changed " _ tRS.%ROWCOUNT _ " rows, not 1.")
    }
    Return $$$OK
}

/// Exception (e), the day's world writes: lowers or sets the <b>quantity</b> of the lot <var>uid</var> from
/// <var>before</var> to <var>after</var>, both whole numbers of at least 0. In the same method it reads the lot's
/// quantity again, and it changes the row only while the quantity is still <var>before</var>: a lot that is missing,
/// or that holds another quantity, fails the write with an error that names the lot, the quantity planned and the
/// quantity found, and so does an update that does not change exactly one row.
/// Writes SC_Data.ProductInventory: quantity
ClassMethod SetLotQuantity(uid As %String, before As %Integer, after As %Integer) As %Status
{
    If (uid = "") || '$IsValidNum(before, 0, 0) || '$IsValidNum(after, 0, 0) {
        Return $$$ERROR($$$GeneralError, "A lot's quantity is set from a whole number to a whole number of at least 0; it was given the lot '" _ uid _ "' from '" _ before _ "' to '" _ after _ "', so nothing was written.")
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT quantity FROM SC_Data.ProductInventory WHERE uid = ?", uid)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " could not be read: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    If 'tRS.%Next() {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " is not in the stock, though the plan took it from " _ before _ " to " _ after _ "; nothing was written.")
    }
    Set tFound = tRS.%GetData(1)
    If +tFound '= +before {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " holds " _ tFound _ ", not the " _ before _ " the plan took it from; nothing was written.")
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE SC_Data.ProductInventory SET quantity = ? WHERE uid = ? AND quantity = ?", after, uid, before)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " was not written: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    If tRS.%ROWCOUNT '= 1 {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " was not written: the statement changed " _ tRS.%ROWCOUNT _ " rows, not 1.")
    }
    Return $$$OK
}

}
