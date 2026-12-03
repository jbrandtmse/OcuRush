/// The base of OcuRush's test classes that need scratch folders: <method>NewDir</method> makes
/// one under the instance's manager directory, and every folder a test made is removed after
/// that test. Abstract, so the test manager does not run it.
Class OcuRush.Test.ScratchCase Extends %UnitTest.TestCase [ Abstract ]
{

/// Scratch folders made by the running test, removed after it.
Property Dirs As %String [ MultiDimensional ];

/// Removes the scratch folders the test made.
Method OnAfterOneTest(testname As %String) As %Status
{
    Set tN = ""
    For {
        Set tN = $Order(i%Dirs(tN))
        Quit:tN=""
        Do ##class(%File).RemoveDirectoryTree(i%Dirs(tN))
    }
    Kill i%Dirs
    Return $$$OK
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

/// Calls the class method <var>method</var> of <var>class</var> with <var>args</var> while the
/// current device points at a temporary file; returns the call's status and, in <var>text</var>,
/// what the call wrote to the device (up to 100000 characters).
Method CallText(class As %String, method As %String, Output text As %String, args...) As %Status
{
    Set text = "", tSC = $$$OK
    Set tFile = ##class(%File).TempFilename("txt")
    Set tIO = $IO
    Open tFile:"WS":5
    If '$Test Return $$$ERROR($$$GeneralError, "cannot open the capture file " _ tFile)
    Try {
        Use tFile
        Set tSC = $ClassMethod(class, method, args...)
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Use tIO
    Close tFile
    Set tStream = ##class(%Stream.FileCharacter).%New()
    Do tStream.LinkToFile(tFile)
    Set text = tStream.Read(100000)
    Set tStream = ""
    Do ##class(%File).Delete(tFile)
    Return tSC
}

}
