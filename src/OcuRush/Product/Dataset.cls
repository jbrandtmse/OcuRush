/// The gateway's dataset load (AD-1 exception (c)): the product's data loader and the row counts that check it.
Class OcuRush.Product.Dataset Extends OcuRush.Product.Gateway
{

/// The product's data loader.
Parameter LOADER = "SC.Core.Util.DataLoader";

/// The path of the product's documented data API.
Parameter DATAPATH = "/api/SC/scdata/v1/";

/// The most rows the data API answers a page (measured: the page is capped at it, <b>pageIndex</b> counts from 0, pages do not overlap, and the answer carries no total), and the page size
/// <method>ListAllRecords</method> reads with.
Parameter PAGEMAX = 1000;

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

/// Exception (c), the removal of a season's rows: returns in <var>uids</var>, a dynamic array, the <b>uid</b> of every row of the table
/// <var>table</var> (a name such as "SC_Data.DemandPlan") whose <b>uid</b> starts <var>prefix</var>, by one SQL read, in uid order. The data API answers at
/// most 1000 rows a page (<method>ListRecords</method>), so it cannot list the uids of a large table. Refuses a table name that is not in SC_Data, as
/// <method>KitTableCounts</method> does, and an empty <var>prefix</var>, so that no call can list a whole table. A row that cannot be read is an
/// error, never a shorter list.
ClassMethod KitTableUids(table As %String, prefix As %String, Output uids As %DynamicArray) As %Status
{
    Set uids = []
    If table '? 1"SC_Data."1A.AN {
        Return $$$ERROR($$$GeneralError, "The table name '" _ table _ "' is not a table in SC_Data.")
    }
    If prefix = "" Return $$$ERROR($$$GeneralError, "Listing the uids of " _ table _ " needs a uid prefix.")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT uid FROM " _ table _ " WHERE uid %STARTSWITH ? ORDER BY uid", prefix)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "Listing the uids of " _ table _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    Set tSC = $$$OK
    While tRS.%Next(.tSC) {
        Do uids.%Push(tRS.%GetData(1))
    }
    If $$$ISERR(tSC) Return tSC
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "Listing the uids of " _ table _ " failed while reading its rows: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    Return $$$OK
}

/// Reads the records of the documented data API <var>apiName</var> (for example "productinventories"): sends
/// <b>GET /api/SC/scdata/v1/&lt;apiName&gt;?pageSize=&lt;pageSize&gt;</b> through <method>Rest</method> and returns
/// the answer's array in <var>rows</var>. Returns an error, and sends nothing, when <var>pageSize</var> is above
/// <parameter>PAGEMAX</parameter>, the most rows the data API answers a page; <method>ListAllRecords</method> reads a table that may hold more. Returns an error when the answer holds <var>pageSize</var> rows, because
/// the API may hold more. <var>context</var> goes to <method>Rest</method> unchanged. <var>filter</var>, a dynamic
/// object, adds <b>&amp;&lt;key&gt;=&lt;value&gt;</b> to the query for each of its members, in order, which the API
/// reads as a search on that column. Each key must be letters and digits (starting with a letter) and not <b>pageSize</b>
/// or <b>pageIndex</b>, and each value a
/// string or a number of letters, digits, <b>-</b> and <b>_</b>; anything else, such as a date-time or a range, is
/// refused and nothing is sent. <var>pageIndex</var>, only for <method>ListAllRecords</method>, adds <b>&amp;pageIndex=&lt;pageIndex&gt;</b>
/// (the first page is 0) and then a full page is not an error. Documented REST, so it needs no exception letter.
ClassMethod ListRecords(apiName As %String, Output rows As %DynamicArray, pageSize As %Integer = 1000, context As %DynamicObject = "", filter As %DynamicObject = "", pageIndex As %Integer = "") As %Status
{
    Set rows = ""
    If (apiName '? 1.L) || (pageSize '? 1.N) || (pageSize < 1) {
        Return $$$ERROR($$$GeneralError, "ListRecords needs a data API name of letters and a page size of at least 1; it was given '" _ apiName _ "' and '" _ pageSize _ "'.")
    }
    If pageSize > ..#PAGEMAX {
        Return $$$ERROR($$$GeneralError, "The data API answers at most " _ ..#PAGEMAX _ " rows a page, so a page of " _ pageSize _ " rows cannot be read in one call; use ListAllRecords.")
    }
    If (pageIndex '= "") && ((pageIndex '? 1.N) || (pageIndex > 100000)) {
        Return $$$ERROR($$$GeneralError, "ListRecords needs a page index that is a whole number from 0; it was given '" _ pageIndex _ "'.")
    }
    Set tSC = ..FilterQuery(filter, .tQuery)
    If $$$ISERR(tSC) Return tSC
    Set tSC = ..Rest("GET", ..#DATAPATH _ apiName _ "?pageSize=" _ pageSize _ $Select(pageIndex = "": "", 1: "&pageIndex=" _ pageIndex) _ tQuery, , .tReply, context)
    If $$$ISERR(tSC) Return tSC
    If '$IsObject(tReply) || 'tReply.%IsA("%Library.DynamicArray") {
        Return $$$ERROR($$$GeneralError, "The product's answer to GET " _ ..#DATAPATH _ apiName _ " is not a JSON array.")
    }
    If (pageIndex = "") && (tReply.%Size() >= pageSize) {
        Return $$$ERROR($$$GeneralError, "GET " _ ..#DATAPATH _ apiName _ " returned " _ tReply.%Size() _ " rows, a full page of " _ pageSize _ "; there may be more. Ask for a larger page.")
    }
    Set rows = tReply
    Return $$$OK
}

/// Reads every record of the documented data API <var>apiName</var> that matches <var>filter</var> (see <method>ListRecords</method>), in pages of
/// <parameter>PAGEMAX</parameter> rows through <method>ListRecords</method>, <b>pageIndex</b> 0, 1 and on, until a page holds fewer rows than that
/// (a page past the end is an empty array, and the answer carries no total), and returns them in <var>rows</var>, a dynamic array. <var>context</var> goes to
/// <method>Rest</method> on every call. Returns the first read error, with <var>rows</var> "", and an error, with <var>rows</var> "", when <var>maxPages</var> full pages were read and
/// there may be more. Documented REST, so it needs no exception letter.
ClassMethod ListAllRecords(apiName As %String, Output rows As %DynamicArray, context As %DynamicObject = "", filter As %DynamicObject = "", maxPages As %Integer = 50) As %Status
{
    Set rows = ""
    Set tAll = []
    For tPage = 0:1:(maxPages - 1) {
        Set tSC = ..ListRecords(apiName, .tPageRows, ..#PAGEMAX, context, filter, tPage)
        If $$$ISERR(tSC) Return tSC
        Set tIter = tPageRows.%GetIterator()
        While tIter.%GetNext(, .tRow) {
            Do tAll.%Push(tRow)
        }
        If tPageRows.%Size() < ..#PAGEMAX {
            Set rows = tAll
            Return $$$OK
        }
    }
    Return $$$ERROR($$$GeneralError, "GET " _ ..#DATAPATH _ apiName _ " still returned a full page after " _ maxPages _ " pages of " _ ..#PAGEMAX _ " rows; there may be more.")
}

/// The query text for <var>filter</var> (see <method>ListRecords</method>) in <var>query</var>: <b>&amp;key=value</b> for
/// each member, "" for no filter. Returns an error naming the member when a key or a value is not allowed. Makes no
/// product call.
ClassMethod FilterQuery(filter As %DynamicObject, Output query As %String) As %Status [ Private ]
{
    Set query = ""
    If filter = "" Return $$$OK
    If '$IsObject(filter) || 'filter.%IsA("%Library.DynamicObject") {
        Return $$$ERROR($$$GeneralError, "The filter of ListRecords must be a dynamic object.")
    }
    Set tIter = filter.%GetIterator()
    While tIter.%GetNext(.tKey, .tValue, .tType) {
        If (tKey '? 1A.AN) || (tKey = "pageSize") || (tKey = "pageIndex") || ((tType '= "string") && (tType '= "number")) || (tValue '? 1.(1AN,1"-",1"_")) {
            Return $$$ERROR($$$GeneralError, "A filter of ListRecords takes keys of letters and digits (not pageSize or pageIndex) and values of letters, digits, dashes and underscores; it was given '" _ tKey _ "' with '" _ tValue _ "'. Nothing was sent.")
        }
        Set query = query _ "&" _ tKey _ "=" _ tValue
    }
    Return $$$OK
}

/// Reads the record <var>uid</var> of the documented data API <var>apiName</var>: sends
/// <b>GET /api/SC/scdata/v1/&lt;apiName&gt;/&lt;uid&gt;</b> through <method>Rest</method> with <var>context</var> and returns
/// the answer in <var>record</var> ("" on an error). <var>httpStatus</var> returns the HTTP status of the answer, 404 when the
/// product holds no such record. Refuses what <method>DeleteRecord</method> refuses. Documented REST, so it needs no exception
/// letter.
ClassMethod GetRecord(apiName As %String, uid As %String, Output record, context As %DynamicObject = "", Output httpStatus As %Integer) As %Status
{
    Set record = "", httpStatus = 0
    Set tSC = ..RecordPath(apiName, uid, .tPath)
    If $$$ISERR(tSC) Return tSC
    Return ..Rest("GET", tPath, , .record, context, .httpStatus)
}

/// Deletes the record <var>uid</var> of the documented data API <var>apiName</var>: sends
/// <b>DELETE /api/SC/scdata/v1/&lt;apiName&gt;/&lt;uid&gt;</b> through <method>Rest</method> with <var>context</var>.
/// Sends nothing and returns an error when <var>apiName</var> is not letters only or <var>uid</var> is not letters,
/// digits, <b>-</b>, <b>_</b> and <b>.</b>, or is <b>.</b> alone or holds <b>..</b>. Documented REST, so it needs no
/// exception letter.
ClassMethod DeleteRecord(apiName As %String, uid As %String, context As %DynamicObject = "") As %Status
{
    Set tSC = ..RecordPath(apiName, uid, .tPath)
    If $$$ISERR(tSC) Return tSC
    Return ..Rest("DELETE", tPath, , , context)
}

/// Changes the record <var>uid</var> of the documented data API <var>apiName</var>: sends
/// <b>PATCH /api/SC/scdata/v1/&lt;apiName&gt;/&lt;uid&gt;</b> with <var>body</var> (a dynamic object holding the
/// columns to change) through <method>Rest</method> with <var>context</var>. Refuses what <method>DeleteRecord</method>
/// refuses. Documented REST, so it needs no exception letter.
ClassMethod PatchRecord(apiName As %String, uid As %String, body As %DynamicObject, context As %DynamicObject = "") As %Status
{
    Set tSC = ..RecordPath(apiName, uid, .tPath)
    If $$$ISERR(tSC) Return tSC
    If '$IsObject(body) || 'body.%IsA("%Library.DynamicObject") {
        Return $$$ERROR($$$GeneralError, "PatchRecord needs the columns to change as a dynamic object.")
    }
    Return ..Rest("PATCH", tPath, body, , context)
}

/// The path of the record <var>uid</var> of the data API <var>apiName</var> in <var>path</var>, or an error when
/// either is not what <method>DeleteRecord</method> accepts. Makes no product call.
ClassMethod RecordPath(apiName As %String, uid As %String, Output path As %String) As %Status [ Private ]
{
    Set path = ""
    If (apiName '? 1.L) || (uid '? 1.(1AN,1"-",1"_",1".")) || (uid = ".") || (uid [ "..") {
        Return $$$ERROR($$$GeneralError, "A data API record needs an API name of letters and a uid of letters, digits, dashes, underscores and dots; it was given '" _ apiName _ "' and '" _ uid _ "'.")
    }
    Set path = ..#DATAPATH _ apiName _ "/" _ uid
    Return $$$OK
}

}
