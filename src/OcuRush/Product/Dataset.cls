/// The gateway's dataset load (AD-1 exception (c)): the product's data loader and the row counts that check it.
Class OcuRush.Product.Dataset Extends OcuRush.Product.Gateway
{

/// The product's data loader.
Parameter LOADER = "SC.Core.Util.DataLoader";

/// Exception (c), the dataset load: calls the <parameter>LOADER</parameter> method named by each
/// entry of <var>loaders</var> (a dynamic array of method names, for example "LoadLocation"),
/// in order, on the folder <var>dir</var>, and stops at the first error status. Each loader
/// reads its fixed file name from <var>dir</var> and reports success even when the file is
/// missing or rows are rejected, so the caller checks row counts with <method>KitTableCounts</method>.
/// Only Load* names other than LoadData are accepted.
ClassMethod LoadKit(dir As %String, loaders As %DynamicArray) As %Status
{
    Set tSC = $$$OK
    Set tDir = ##class(%File).NormalizeDirectory(dir)
    Set tCapture = ..CaptureStart()
    Try {
        Set tIter = loaders.%GetIterator()
        While tIter.%GetNext(, .tName) {
            If (tName = "LoadData") || (tName '? 1"Load".A) {
                Set tSC = $$$ERROR($$$GeneralError, "The kit loader '" _ tName _ "' is not a loader the installer may call.")
                Quit
            }
            Set tSC = $ClassMethod(..#LOADER, tName, tDir)
            If $$$ISERR(tSC) {
                Set tSC = $$$ERROR($$$GeneralError, "The product's loader " _ tName _ " failed on the folder " _ tDir _ ": " _ $System.Status.GetOneStatusText(tSC))
                Quit
            }
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (c), the dataset load's check: counts the rows of each table named in
/// <var>tables</var> (a dynamic array of names such as "SC_Data.Location") and returns them
/// in <var>counts</var>, subscripted by table name.
ClassMethod KitTableCounts(tables As %DynamicArray, Output counts) As %Status
{
    Kill counts
    Set tIter = tables.%GetIterator()
    While tIter.%GetNext(, .tTable) {
        If tTable '? 1"SC_Data."1A.AN {
            Return $$$ERROR($$$GeneralError, "The table name '" _ tTable _ "' is not a table in SC_Data.")
        }
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM " _ tTable)
        If tRS.%SQLCODE < 0 {
            Return $$$ERROR($$$GeneralError, "Counting the rows of " _ tTable _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
        }
        Do tRS.%Next()
        Set counts(tTable) = tRS.%GetData(1)
    }
    Return $$$OK
}

}
