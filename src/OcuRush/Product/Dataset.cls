/// The gateway's dataset load (AD-1 exception (c)): the product's data loader and the row counts that check it.
Class OcuRush.Product.Dataset Extends OcuRush.Product.Gateway
{

/// The product's data loader.
Parameter LOADER = "SC.Core.Util.DataLoader";

/// The path of the product's documented data API.
Parameter DATAPATH = "/api/SC/scdata/v1/";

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
/// in <var>counts</var>, subscripted by table name. <var>exclude</var> (a $List of uid prefixes) leaves out
/// the rows whose <b>uid</b> starts with any of them; a non-empty <var>only</var> counts only the rows whose
/// <b>uid</b> starts with it.
ClassMethod KitTableCounts(tables As %DynamicArray, Output counts, exclude As %List = "", only As %String = "") As %Status
{
    Kill counts
    Set tWhere = "", tArgs = 0
    If only '= "" {
        Set tWhere = " WHERE uid %STARTSWITH ?"
        Set tArgs = 1, tArgs(1) = only
    }
    Set tPointer = 0
    While $ListNext(exclude, tPointer, tPrefix) {
        Set tWhere = tWhere _ $Select(tWhere = "": " WHERE", 1: " AND") _ " NOT (uid %STARTSWITH ?)"
        Set tArgs = tArgs + 1, tArgs(tArgs) = tPrefix
    }
    Set tIter = tables.%GetIterator()
    While tIter.%GetNext(, .tTable) {
        If tTable '? 1"SC_Data."1A.AN {
            Return $$$ERROR($$$GeneralError, "The table name '" _ tTable _ "' is not a table in SC_Data.")
        }
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM " _ tTable _ tWhere, tArgs...)
        If tRS.%SQLCODE < 0 {
            Return $$$ERROR($$$GeneralError, "Counting the rows of " _ tTable _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
        }
        Do tRS.%Next()
        Set counts(tTable) = tRS.%GetData(1)
    }
    Return $$$OK
}

/// Reads the records of the documented data API <var>apiName</var> (for example "productinventories"): sends
/// <b>GET /api/SC/scdata/v1/&lt;apiName&gt;?pageSize=&lt;pageSize&gt;</b> through <method>Rest</method> and returns
/// the answer's array in <var>rows</var>. Returns an error when the answer holds <var>pageSize</var> rows, because
/// the API may hold more. Documented REST, so it needs no exception letter.
ClassMethod ListRecords(apiName As %String, Output rows As %DynamicArray, pageSize As %Integer = 1000) As %Status
{
    Set rows = ""
    If (apiName '? 1.L) || (pageSize '? 1.N) || (pageSize < 1) {
        Return $$$ERROR($$$GeneralError, "ListRecords needs a data API name of letters and a page size of at least 1; it was given '" _ apiName _ "' and '" _ pageSize _ "'.")
    }
    Set tSC = ..Rest("GET", ..#DATAPATH _ apiName _ "?pageSize=" _ pageSize, , .tReply)
    If $$$ISERR(tSC) Return tSC
    If '$IsObject(tReply) || 'tReply.%IsA("%Library.DynamicArray") {
        Return $$$ERROR($$$GeneralError, "The product's answer to GET " _ ..#DATAPATH _ apiName _ " is not a JSON array.")
    }
    If tReply.%Size() >= pageSize {
        Return $$$ERROR($$$GeneralError, "GET " _ ..#DATAPATH _ apiName _ " returned " _ tReply.%Size() _ " rows, a full page of " _ pageSize _ "; there may be more. Ask for a larger page.")
    }
    Set rows = tReply
    Return $$$OK
}

}
