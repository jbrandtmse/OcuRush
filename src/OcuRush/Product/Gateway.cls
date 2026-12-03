/// The one place OcuRush calls the product (AD-1). Every method that reaches into the
/// product in-process names its exception letter in its doc comment. Nothing here writes
/// to the current device: whatever the product prints is captured into a temporary file
/// and discarded.
Class OcuRush.Product.Gateway Extends %RegisteredObject
{

/// The product's data loader.
Parameter LOADER = "SC.Core.Util.DataLoader";

/// The product's cube rebuild task.
Parameter CUBETASK = "SC.Core.Tasks.BuildCubes";

/// The product's error number for a cube lock that is held by another process.
Parameter LOCKERROR = 20005;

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

/// Exception (c), the dataset load's cube rebuild: runs the product's own rebuild of every
/// product cube (<parameter>CUBETASK</parameter>, its OnTask method), retrying when another process
/// holds a cube lock (see <method>RetryOnLock</method>: 5 attempts, 2 seconds apart).
ClassMethod BuildProductCubes() As %Status
{
    Set tCapture = ..CaptureStart()
    Set tSC = ..RetryOnLock(..#CUBETASK, "OnTask", 5, 2)
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Creates an instance of <var>class</var> and calls its <var>method</var> (no arguments, returning
/// a status), up to <var>maxAttempts</var> times. A status whose error numbers include the lock
/// error 20005 is retried after <var>pauseSeconds</var>; any other status or error is returned at
/// once. <var>attempts</var> returns how many calls were made. When every attempt hit the lock the
/// status says so in plain words. The product call this makes falls under its caller's exception:
/// (c) when <method>BuildProductCubes</method> calls it.
ClassMethod RetryOnLock(class As %String, method As %String, maxAttempts As %Integer, pauseSeconds As %Integer, Output attempts As %Integer) As %Status
{
    Set attempts = 0
    Set tSC = $$$OK
    While attempts < maxAttempts {
        Set attempts = attempts + 1
        Try {
            Set tObj = $ClassMethod(class, "%New")
            Set tSC = $Method(tObj, method)
        } Catch ex {
            Set tSC = ex.AsStatus()
        }
        If $$$ISOK(tSC) Return tSC
        If ("," _ $System.Status.GetErrorCodes(tSC) _ ",") '[ ("," _ ..#LOCKERROR _ ",") Return tSC
        If attempts < maxAttempts Hang pauseSeconds
    }
    Return $$$ERROR($$$GeneralError, "The cube build " _ class _ ":" _ method _ " was locked on all " _ maxAttempts _ " attempts, " _ pauseSeconds _ " seconds apart.")
}

/// Sends the current device's output to a temporary file; returns what
/// <method>CaptureStop</method> needs to undo it.
ClassMethod CaptureStart() As %List [ Private ]
{
    Set tFile = ##class(%File).TempFilename("txt")
    Set tIO = $IO
    Open tFile:"WS":5
    If '$Test Return $ListBuild(tIO, "")
    Use tFile
    Return $ListBuild(tIO, tFile)
}

/// Restores the device saved by <method>CaptureStart</method> and discards the captured output.
ClassMethod CaptureStop(capture As %List) [ Private ]
{
    Set tIO = $ListGet(capture, 1), tFile = $ListGet(capture, 2)
    If tFile = "" Return
    Use tIO
    Close tFile
    Do ##class(%File).Delete(tFile)
}

}
