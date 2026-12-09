/// Tests of the kit steps (<class>OcuRush.Install.Kit</class>), the manifest and the gateway's
/// lock retry. Each test makes its own scratch folder and state. The tests that read the
/// kit tables need an installed instance (a built image); they change nothing that outlives
/// the test.
Class OcuRush.Test.Kit Extends OcuRush.Test.ScratchCase
{

/// Each test starts with no counters or settings of the doubles.
Method OnBeforeOneTest(testname As %String) As %Status
{
    Do ..KillDoubles()
    Return $$$OK
}

/// Removes the test's scratch folders and the doubles' counters and settings.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ..KillDoubles()
    Return ##super(testname)
}

/// Clears what the doubles count and read.
Method KillDoubles()
{
    Kill ^||OcuRush.Test.Calls, ^||OcuRush.Test.Downloads, ^||OcuRush.Test.Url, ^||OcuRush.Test.Reason, ^||OcuRush.Test.FailFirst
}

/// The tests read the installed kit (files and tables); a run on an instance without it stops here
/// with a message that says what is missing.
Method OnBeforeAllTests() As %Status
{
    Set tState = ##class(OcuRush.Install.Kit).State(.tDetail)
    If tState '= "loaded" {
        Return $$$ERROR($$$GeneralError, "OcuRush.Test.Kit needs an installed instance: the kit state is " _ tState _ " (" _ tDetail _ ").")
    }
    Set tSC = ##class(OcuRush.Install.Kit).Verify(##class(OcuRush.Install.Kit).KitDir())
    If $$$ISERR(tSC) {
        Return $$$ERROR($$$GeneralError, "OcuRush.Test.Kit needs the installed kit files: " _ $System.Status.GetOneStatusText(tSC))
    }
    Return $$$OK
}

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// A scratch folder holding a copy of the installed kit files.
Method KitCopy() As %String
{
    Set tDir = ..NewDir()
    Set tIter = ##class(OcuRush.Install.KitManifest).Get().files.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tFrom = ##class(%File).NormalizeFilename(tEntry.file, ##class(OcuRush.Install.Kit).KitDir())
        Do $$$AssertTrue(##class(%File).CopyFile(tFrom, ##class(%File).NormalizeFilename(tEntry.file, tDir), 1), "copy " _ tEntry.file)
    }
    Return tDir
}

/// Writes <var>text</var> to the file <var>path</var>, replacing it; the current device is kept.
Method WriteFile(path As %String, text As %String)
{
    Do ##class(%File).Delete(path)
    Set tIO = $IO
    Open path:"WNS":5
    If '$Test {
        Do $$$AssertTrue(0, "cannot open " _ path)
        Return
    }
    Use path Write text
    Use tIO
    Close path
}

/// Reads the file <var>path</var> whole.
Method ReadFile(path As %String) As %String
{
    Set tStream = ##class(%Stream.FileBinary).%New()
    Do tStream.LinkToFile(path)
    Return tStream.Read(1000000)
}

/// Calls the class method <var>method</var> of <var>class</var> with <var>args</var> through
/// <method>CallText</method>; returns the call's status and, in <var>size</var>, how many characters the
/// call wrote to the current device.
Method CallCaptured(class As %String, method As %String, Output size As %Integer, args...) As %Status
{
    Set tSC = ..CallText(class, method, .tText, args...)
    Set size = $Length(tText)
    Return tSC
}

Method TestManifestShape()
{
    Set tManifest = ##class(OcuRush.Install.KitManifest).Get()
    Do $$$AssertEquals(tManifest.commit, "90f15b90705043aab2cd79092db925acc3604a62", "the pinned commit")
    Do $$$AssertEquals(tManifest.files.%Size(), 17, "17 files")
    Set tIter = tManifest.files.%GetIterator()
    Set tLoadAs = 0
    While tIter.%GetNext(, .tEntry) {
        Do $$$AssertTrue(tEntry.sha256 ? 64(1N,1L), tEntry.file _ " has a 64-character hash")
        Do $$$AssertTrue(tEntry.rows > 0, tEntry.file _ " has a row count")
        Do $$$AssertTrue(tEntry.table ? 1"SC_Data."1A.AN, tEntry.file _ " names a table in SC_Data")
        Do $$$AssertTrue(tEntry.loader ? 1"Load".A, tEntry.file _ " names a loader")
        Do $$$AssertTrue(tEntry.api ? 1.L, tEntry.file _ " names its data API")
        If tEntry.%IsDefined("loadAs") Set tLoadAs = tLoadAs + 1
    }
    Do $$$AssertEquals(tLoadAs, 1, "one file is loaded under another name")
}

Method TestVerifyPasses()
{
    Set tDir = ..KitCopy()
    Do $$$AssertStatusOK(##class(OcuRush.Install.Kit).Verify(tDir), "an intact copy verifies")
}

Method TestVerifyAlteredByte()
{
    Set tDir = ..KitCopy()
    Set tPath = ##class(%File).NormalizeFilename("locations.csv", tDir)
    Set tText = ..ReadFile(tPath)
    Do ..WriteFile(tPath, "X" _ $Extract(tText, 2, *))
    Set tSC = ##class(OcuRush.Install.Kit).Verify(tDir)
    Do $$$AssertStatusNotOK(tSC, "an altered byte fails")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "locations.csv", "the message names the file: " _ tText)
    Do $$$AssertTrue(tText [ "does not match the manifest", "the message says it does not match: " _ tText)
}

Method TestVerifyMissingFile()
{
    Set tDir = ..KitCopy()
    Do ##class(%File).Delete(##class(%File).NormalizeFilename("carriers.csv", tDir))
    Set tSC = ##class(OcuRush.Install.Kit).Verify(tDir)
    Do $$$AssertStatusNotOK(tSC, "a missing file fails")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ "carriers.csv") && (tText [ "missing"), "the message names the file and says it is missing: " _ tText)
}

Method TestFetchKeepsMatchingFiles()
{
    Set tDir = ..KitCopy()
    Do $$$AssertStatusOK(##class(OcuRush.Install.Kit).Fetch(tDir, .tFetched, .tKept), "fetch on an intact copy")
    Do $$$AssertEquals(tFetched, 0, "nothing is fetched again")
    Do $$$AssertEquals(tKept, 17, "17 files are kept")
}

Method TestDownloadFailureNamesTheReason()
{
    Set tDir = ..NewDir()
    Set tPath = ##class(%File).NormalizeFilename("x.csv", tDir)
    Set tProblem = ##class(OcuRush.Install.Kit).Download("https://127.0.0.1:9/x.csv", tPath, 2)
    Do $$$AssertNotEquals(tProblem, "", "an unreachable address returns a reason: " _ tProblem)
    Do $$$AssertNotTrue(##class(%File).Exists(tPath), "no file is left")
    Do $$$AssertNotTrue(##class(%File).Exists(tPath _ ".part"), "no partial file is left")
}

Method TestFetchRetriesAFailedDownload()
{
    Set ^||OcuRush.Test.Reason = "HTTP 503 Service Unavailable", ^||OcuRush.Test.FailFirst = 1
    Set tDir = ..NewDir()
    Do $$$AssertStatusOK(##class(OcuRush.Test.KitDouble).Fetch(tDir, .tFetched, .tKept), "one failed download is tried again and the fetch succeeds")
    Do $$$AssertEquals(tFetched, 17, "all 17 files are fetched")
    Do $$$AssertEquals(^||OcuRush.Test.Downloads, 18, "the failed file was requested twice, the others once")
    Do $$$AssertEquals(^||OcuRush.Test.Url(1), ^||OcuRush.Test.Url(2), "the retry asks for the same address")
}

Method TestFetchGivesUpNamingTheFileAddressAndReason()
{
    Set ^||OcuRush.Test.Reason = "HTTP 503 Service Unavailable"
    Set tDir = ..NewDir()
    Set tSC = ##class(OcuRush.Test.KitDouble).Fetch(tDir, .tFetched, .tKept)
    Do $$$AssertStatusNotOK(tSC, "a download that fails on every attempt fails the fetch")
    Do $$$AssertEquals(^||OcuRush.Test.Downloads, 2, "two attempts were made, and the fetch stopped at the first file")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "locations.csv", "the message names the file: " _ tText)
    Do $$$AssertTrue(tText [ "/dataset/locations.csv", "the message names the address: " _ tText)
    Do $$$AssertTrue(tText [ "HTTP 503 Service Unavailable", "the message gives the reason: " _ tText)
    Do $$$AssertTrue(tText [ "after 2 attempts", "the message gives the attempts: " _ tText)
    Do $$$AssertTrue(tText '[ "ERROR #", "no error prefix is repeated: " _ tText)
    Do $$$AssertEquals(tFetched, 0, "nothing counts as fetched")
}

/// The product's loaders print to the current device. With the device pointed at a file, the
/// gateway's load of an empty folder (the loader prints a message and loads no row) leaves the
/// file empty. The load runs inside a transaction that is rolled back.
Method TestLoadKitWritesNothingToTheCurrentDevice()
{
    Set tDir = ..NewDir()
    Set tLevel = $TLevel
    TSTART
    Set tSC = ..CallCaptured("OcuRush.Product.Dataset", "LoadKit", .tSize, tDir, ["LoadLocation"])
    While $TLevel > tLevel {
        TROLLBACK 1
    }
    Do $$$AssertStatusOK(tSC, "the load of an empty folder reports success")
    Do $$$AssertEquals(tSize, 0, "the gateway wrote nothing to the current device")
    Do $$$AssertEquals(##class(OcuRush.Install.Kit).State(), "loaded", "the load of an empty folder changed no row")
}

/// The product's cube task prints each cube's progress; the gateway's rebuild of the product
/// cubes leaves the current device untouched.
Method TestBuildProductCubesWritesNothingToTheCurrentDevice()
{
    Set tSC = ..CallCaptured("OcuRush.Product.Cubes", "BuildProductCubes", .tSize)
    Do $$$AssertStatusOK(tSC, "the product cubes are rebuilt")
    Do $$$AssertEquals(tSize, 0, "the gateway wrote nothing to the current device")
}

/// A run that finds the kit loaded with no record of built product cubes (an earlier run's
/// cube build failed) builds them and records it. The record is put back afterwards.
Method TestLoadStepBuildsCubesAnEarlierRunLeftUnbuilt()
{
    Set tBefore = ##class(OcuRush.Engine.Config).ProductCubesBuilt()
    Do ##class(OcuRush.Engine.Config).SetProductCubesBuilt(0)
    Set tSC = ..CallCaptured("OcuRush.Install.Installer", "StepLoadKit", .tSize, ##class(OcuRush.Engine.Config).Root(), ##class(OcuRush.Engine.Config).Profile())
    Set tBuilt = ##class(OcuRush.Engine.Config).ProductCubesBuilt()
    Do ##class(OcuRush.Engine.Config).SetProductCubesBuilt(tBefore)
    Do $$$AssertStatusOK(tSC, "the load step succeeds on a loaded kit")
    Do $$$AssertEquals(tBuilt, 1, "the load step built the product cubes and recorded it")
}

/// A kit file that is present but differs from the manifest is downloaded again; the others are kept.
Method TestFetchReplacesAnAlteredFile()
{
    Set tDir = ..KitCopy()
    Set tPath = ##class(%File).NormalizeFilename("locations.csv", tDir)
    Do ..WriteFile(tPath, "X" _ $Extract(..ReadFile(tPath), 2, *))
    Do $$$AssertStatusOK(##class(OcuRush.Test.KitDouble).Fetch(tDir, .tFetched, .tKept), "fetch over a folder with one altered file")
    Do $$$AssertEquals(tFetched, 1, "the altered file is fetched again")
    Do $$$AssertEquals(tKept, 16, "the other 16 files are kept")
    Do $$$AssertEquals($Get(^||OcuRush.Test.Downloads), 1, "one download was made")
    Do $$$AssertTrue($Get(^||OcuRush.Test.Url(1)) [ "/dataset/locations.csv", "the download asks for locations.csv: " _ $Get(^||OcuRush.Test.Url(1)))
}

Method TestFixBOMOnASample()
{
    Set tDir = ..NewDir()
    Set tSrc = ##class(%File).NormalizeFilename("BOM.csv", tDir)
    Set tDst = ##class(%File).NormalizeFilename("bom.csv", tDir)
    Set tCRLF = $Char(13, 10)
    Do ..WriteFile(tSrc, "bomid,ProductId,ItemId,Parent Item Id,Quantity,Unit of Measure,Is Alternate,SubstituteFor" _ tCRLF _ "B1,P1,I1,,2,EACH,NO," _ tCRLF _ "B2,P1,I2,I1,1,EACH,YES,I3" _ tCRLF)
    Do $$$AssertEquals(##class(OcuRush.Install.Kit).FixBOM(tSrc, tDst), "", "the sample is fixed")
    Do $$$AssertEquals(..ReadFile(tDst), "bomid,ProductId,ItemId,ParentItemId,Quantity,UnitofMeasure,IsAlternate,SubstituteFor" _ tCRLF _ "B1,P1,I1,,2,EACH,0," _ tCRLF _ "B2,P1,I2,I1,1,EACH,1,I3" _ tCRLF, "headers without spaces, 1 and 0, CRLF kept")
    Do ..WriteFile(tSrc, "bomid,Is Alternate" _ tCRLF _ "B1,MAYBE" _ tCRLF)
    Set tProblem = ##class(OcuRush.Install.Kit).FixBOM(tSrc, tDst)
    Do $$$AssertTrue((tProblem [ "MAYBE") && (tProblem [ "YES or NO"), "a value that is not YES or NO is named: " _ tProblem)
}

Method TestPrepareLoadWritesTheLoaderFolder()
{
    Set tKit = ..KitCopy()
    Set tLoad = ..NewDir() _ "load"
    Do $$$AssertStatusOK(##class(OcuRush.Install.Kit).PrepareLoad(tKit, tLoad), "prepare")
    Set tLoad = ##class(%File).NormalizeDirectory(tLoad)
    Set tCount = 0
    Set tRS = ##class(%ResultSet).%New("%File:FileSet")
    Do tRS.Execute(tLoad, "*.csv", "Name")
    While tRS.Next() {
        Set tCount = tCount + 1
    }
    Do $$$AssertEquals(tCount, 17, "17 files are in the load folder")
    Do $$$AssertTrue(##class(%File).Exists(##class(%File).NormalizeFilename("bom.csv", tLoad)), "bom.csv is there")
    Do $$$AssertEquals($Piece(..ReadFile(##class(%File).NormalizeFilename("bom.csv", tLoad)), $Char(13, 10), 1), "bomid,ProductId,ItemId,ParentItemId,Quantity,UnitofMeasure,IsAlternate,SubstituteFor", "the fixed header")
}

Method TestClassify()
{
    Do ##class(OcuRush.Install.Kit).ExpectedCounts(.tExpected)
    Merge tCounts = tExpected
    Do $$$AssertEquals(##class(OcuRush.Install.Kit).Classify(.tCounts, .tExpected, .tDetail), "loaded", "every table at its count is loaded")
    Set tTable = ""
    For {
        Set tTable = $Order(tCounts(tTable))
        Quit:tTable=""
        Set tCounts(tTable) = 0
    }
    Do $$$AssertEquals(##class(OcuRush.Install.Kit).Classify(.tCounts, .tExpected, .tDetail), "empty", "every table at 0 is empty")
    Merge tCounts = tExpected
    Set tCounts("SC_Data.SalesOrder") = 5
    Set tCounts("SC_Data.Carrier") = 1
    Do $$$AssertEquals(##class(OcuRush.Install.Kit).Classify(.tCounts, .tExpected, .tDetail), "partial", "a mixture is partial")
    Do $$$AssertEquals(tDetail, "SC_Data.Carrier holds 1 rows; the kit has 3", "the first table out of line, in load order, is named")
}

Method TestCheckCountsAtTheManifest()
{
    Do $$$AssertStatusOK(##class(OcuRush.Install.Kit).CheckCounts(), "an installed instance holds the manifest counts")
}

Method TestCheckCountsOneRaised()
{
    Do ##class(OcuRush.Install.Kit).ExpectedCounts(.tExpected)
    Set tExpected("SC_Data.ProductInventory") = tExpected("SC_Data.ProductInventory") + 1
    Set tSC = ##class(OcuRush.Install.Kit).CheckCounts(.tExpected)
    Do $$$AssertStatusNotOK(tSC, "one count raised by 1 fails")
    Do $$$AssertEquals($System.Status.GetOneStatusText(tSC), "SC_Data.ProductInventory holds 120 rows; the kit has 121", "the message names the table and both counts")
}

/// DW-26: the load step stops on a partly loaded kit, names the table and loads and deletes nothing. The
/// partial state is made up (<method>OcuRush.Install.Installer.LoadKitFrom</method> takes the state and its
/// detail), so no product table is written; the counts before and after are the same.
Method TestPartialStateStopsTheLoadStep()
{
    Do $$$AssertEquals(##class(OcuRush.Install.Kit).State(), "loaded", "precondition: the kit is loaded")
    Do ##class(OcuRush.Install.Kit).ExpectedCounts(.tExpected)
    Set tTables = []
    Set tTable = ""
    For {
        Set tTable = $Order(tExpected(tTable))
        Quit:tTable=""
        Do tTables.%Push(tTable)
    }
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).KitTableCounts(tTables, .tBefore), "the tables are counted before")
    Set tSC = ##class(OcuRush.Install.Installer).LoadKitFrom("partial", "SC_Data.Carrier holds 2 rows; the kit has 3")
    Do $$$AssertStatusNotOK(tSC, "the load step stops on a partly loaded kit")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "SC_Data.Carrier", "the stop names the table: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "partly loaded", "the stop says the kit is partly loaded: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals($System.Status.GetOneStatusText(tSC) [ "Cannot read", 0, "and not that it could not be read")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).KitTableCounts(tTables, .tAfter), "the tables are counted after")
    Set tTable = ""
    For {
        Set tTable = $Order(tBefore(tTable))
        Quit:tTable=""
        Do $$$AssertEquals($Get(tAfter(tTable)), tBefore(tTable), tTable _ " holds the same rows after the stop")
    }
    Do $$$AssertEquals(##class(OcuRush.Install.Kit).State(), "loaded", "the kit is still loaded")
}

/// A double for the product's cube build: fails with the lock error on its first call, then succeeds.
Method LockOnce() As %Status
{
    Set tCalls = $Increment(^||OcuRush.Test.Calls)
    If tCalls = 1 Return $System.Status.Error(20005, "the cube is locked")
    Return $$$OK
}

/// A double that fails with an error that is not the lock error.
Method OtherError() As %Status
{
    Set tCalls = $Increment(^||OcuRush.Test.Calls)
    Return $$$ERROR($$$GeneralError, "the cube build failed for another reason")
}

/// A double that always fails with the lock error.
Method AlwaysLocked() As %Status
{
    Set tCalls = $Increment(^||OcuRush.Test.Calls)
    Return $System.Status.Error(20005, "the cube is locked")
}

Method TestRetryOnLockSucceedsAfterOneLock()
{
    Set tSC = ##class(OcuRush.Product.Cubes).RetryOnLock($CLASSNAME(), "LockOnce", 5, 0, .tAttempts)
    Do $$$AssertStatusOK(tSC, "success after a retry is success")
    Do $$$AssertEquals(tAttempts, 2, "two calls were made")
}

Method TestRetryOnLockReturnsAnotherErrorAtOnce()
{
    Set tSC = ##class(OcuRush.Product.Cubes).RetryOnLock($CLASSNAME(), "OtherError", 5, 0, .tAttempts)
    Do $$$AssertStatusNotOK(tSC, "another error is returned")
    Do $$$AssertEquals(tAttempts, 1, "no retry")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "another reason", "the error text is kept")
}

Method TestRetryOnLockGivesUpWithAPlainMessage()
{
    Set tSC = ##class(OcuRush.Product.Cubes).RetryOnLock($CLASSNAME(), "AlwaysLocked", 3, 0, .tAttempts)
    Do $$$AssertStatusNotOK(tSC, "a lock that never clears fails")
    Do $$$AssertEquals(tAttempts, 3, "every attempt was made")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "locked on all 3 attempts", "the message says so: " _ tText)
    Do $$$AssertTrue(tText '[ "ERROR #", "no error prefix is repeated: " _ tText)
}

Method TestLoadKitRefusesLoadData()
{
    Set tSC = ##class(OcuRush.Product.Dataset).LoadKit(..NewDir(), ["LoadData"])
    Do $$$AssertStatusNotOK(tSC, "LoadData is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "LoadData", "the message names it")
}

Method TestKitTableCountsRefusesOtherTables()
{
    Set tSC = ##class(OcuRush.Product.Dataset).KitTableCounts(["%Dictionary.ClassDefinition"], .tCounts)
    Do $$$AssertStatusNotOK(tSC, "a table outside SC_Data is refused")
}

}
