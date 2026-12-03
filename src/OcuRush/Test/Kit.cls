/// Tests of the kit steps (<class>OcuRush.Install.Kit</class>), the manifest and the gateway's
/// lock retry. Each test makes its own scratch folder and state. The tests that read the
/// kit tables need an installed instance (a built image); they change nothing that outlives
/// the test.
Class OcuRush.Test.Kit Extends %UnitTest.TestCase
{

/// Scratch folders made by the running test, removed after it.
Property Dirs As %String [ MultiDimensional ];

Method OnAfterOneTest() As %Status
{
    Set tN = ""
    For {
        Set tN = $Order(i%Dirs(tN))
        Quit:tN=""
        Do ##class(%File).RemoveDirectoryTree(i%Dirs(tN))
    }
    Kill i%Dirs
    Kill ^||OcuRush.Test.Calls
    Return $$$OK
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

/// A new empty scratch folder (name with a trailing separator).
Method NewDir() As %String
{
    Set tN = $Increment(i%Dirs)
    Set tDir = ##class(%File).NormalizeDirectory(##class(%File).ManagerDirectory() _ "ocurush-test-" _ $JOB _ "-" _ tN)
    Do ##class(%File).RemoveDirectoryTree(tDir)
    Do ##class(%File).CreateDirectoryChain(tDir)
    Set i%Dirs(tN) = tDir
    Return tDir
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

/// Writes <var>text</var> to the file <var>path</var>, replacing it.
Method WriteFile(path As %String, text As %String)
{
    Do ##class(%File).Delete(path)
    Open path:"WNS":5
    Use path Write text
    Close path
}

/// Reads the file <var>path</var> whole.
Method ReadFile(path As %String) As %String
{
    Set tStream = ##class(%Stream.FileBinary).%New()
    Do tStream.LinkToFile(path)
    Return tStream.Read(1000000)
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
    Do $$$AssertEquals(##class(OcuRush.Install.Kit).State(), "loaded", "the state is loaded")
}

Method TestCheckCountsOneRaised()
{
    Do ##class(OcuRush.Install.Kit).ExpectedCounts(.tExpected)
    Set tExpected("SC_Data.ProductInventory") = tExpected("SC_Data.ProductInventory") + 1
    Set tSC = ##class(OcuRush.Install.Kit).CheckCounts(.tExpected)
    Do $$$AssertStatusNotOK(tSC, "one count raised by 1 fails")
    Do $$$AssertEquals($System.Status.GetOneStatusText(tSC), "SC_Data.ProductInventory holds 120 rows; the kit has 121", "the message names the table and both counts")
}

Method TestPartialStateInsideATransaction()
{
    Do $$$AssertEquals(##class(OcuRush.Install.Kit).State(), "loaded", "precondition: the kit is loaded")
    Set tLevel = $TLevel
    TSTART
    Try {
        &sql(SELECT MIN(ID) INTO :tID FROM SC_Data.Carrier)
        &sql(DELETE FROM SC_Data.Carrier WHERE ID = :tID)
        Do $$$AssertEquals(SQLCODE, 0, "one carrier row is deleted inside the transaction")
        Do $$$AssertEquals(##class(OcuRush.Install.Kit).State(.tDetail), "partial", "the state is partial")
        Do $$$AssertEquals(tDetail, "SC_Data.Carrier holds 2 rows; the kit has 3", "the table is named")
        Set tSC = ##class(OcuRush.Install.Installer).StepLoadKit("/opt/ocurush/", "test")
        Do $$$AssertStatusNotOK(tSC, "the load step stops on a partly loaded kit")
        Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "SC_Data.Carrier", "the stop names the table: " _ $System.Status.GetOneStatusText(tSC))
        &sql(SELECT COUNT(*) INTO :tRows FROM SC_Data.Carrier)
        Do $$$AssertEquals(tRows, 2, "the step loaded and deleted nothing")
    } Catch ex {
        Do $$$AssertTrue(0, "exception: " _ ex.DisplayString())
    }
    While $TLevel > tLevel {
        TROLLBACK 1
    }
    Do $$$AssertEquals(##class(OcuRush.Install.Kit).State(), "loaded", "after the rollback the kit is loaded again")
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
    Set tSC = ##class(OcuRush.Product.Gateway).RetryOnLock($CLASSNAME(), "LockOnce", 5, 0, .tAttempts)
    Do $$$AssertStatusOK(tSC, "success after a retry is success")
    Do $$$AssertEquals(tAttempts, 2, "two calls were made")
}

Method TestRetryOnLockReturnsAnotherErrorAtOnce()
{
    Set tSC = ##class(OcuRush.Product.Gateway).RetryOnLock($CLASSNAME(), "OtherError", 5, 0, .tAttempts)
    Do $$$AssertStatusNotOK(tSC, "another error is returned")
    Do $$$AssertEquals(tAttempts, 1, "no retry")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "another reason", "the error text is kept")
}

Method TestRetryOnLockGivesUpWithAPlainMessage()
{
    Set tSC = ##class(OcuRush.Product.Gateway).RetryOnLock($CLASSNAME(), "AlwaysLocked", 3, 0, .tAttempts)
    Do $$$AssertStatusNotOK(tSC, "a lock that never clears fails")
    Do $$$AssertEquals(tAttempts, 3, "every attempt was made")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "locked on all 3 attempts", "the message says so: " _ tText)
    Do $$$AssertTrue(tText '[ "ERROR #", "no error prefix is repeated: " _ tText)
}

Method TestLoadKitRefusesLoadData()
{
    Set tSC = ##class(OcuRush.Product.Gateway).LoadKit(..NewDir(), ["LoadData"])
    Do $$$AssertStatusNotOK(tSC, "LoadData is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "LoadData", "the message names it")
}

Method TestKitTableCountsRefusesOtherTables()
{
    Set tSC = ##class(OcuRush.Product.Gateway).KitTableCounts(["%Dictionary.ClassDefinition"], .tCounts)
    Do $$$AssertStatusNotOK(tSC, "a table outside SC_Data is refused")
}

}
