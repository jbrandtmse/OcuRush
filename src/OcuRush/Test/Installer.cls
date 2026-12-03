/// Tests of <class>OcuRush.Install.Installer</class>'s arguments and class list. Each test makes
/// its own scratch tree and removes it.
Class OcuRush.Test.Installer Extends %UnitTest.TestCase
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

/// Makes an empty file at <var>rel</var> under <var>root</var>/src/OcuRush/, with its folders.
Method Touch(root As %String, rel As %String)
{
    Set tPath = ##class(%File).NormalizeFilename("src/OcuRush/" _ rel, root)
    Do ##class(%File).CreateDirectoryChain(##class(%File).GetDirectory(tPath))
    Open tPath:"WNS":5
    Close tPath
}

Method TestBadProfileIsRefusedAndConfigUnchanged()
{
    Set tRoot = ..NewDir()
    Do ..Touch(tRoot, "Engine/Y.cls")
    Set tBefore = ##class(OcuRush.Engine.Config).Profile() _ "|" _ ##class(OcuRush.Engine.Config).Root()
    Set tSC = ##class(OcuRush.Install.Installer).Run(tRoot, "nosuch")
    Do $$$AssertStatusNotOK(tSC, "a bad profile fails")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ "nosuch") && (tText [ "local, demo, test"), "the message names the profile and the choices: " _ tText)
    Do $$$AssertEquals(##class(OcuRush.Engine.Config).Profile() _ "|" _ ##class(OcuRush.Engine.Config).Root(), tBefore, "config is unchanged")
}

Method TestRootWithoutSourceIsRefused()
{
    Set tSC = ##class(OcuRush.Install.Installer).Run(..NewDir(), "test")
    Do $$$AssertStatusNotOK(tSC, "a root with no src/OcuRush fails")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "src/OcuRush", "the message names the folder")
}

Method TestClassFilesLeavesOutLateAndInstaller()
{
    Set tRoot = ..NewDir()
    Do ..Touch(tRoot, "BI/Late/X.cls")
    Do ..Touch(tRoot, "Install/Installer.cls")
    Do ..Touch(tRoot, "Engine/Y.cls")
    Do ..Touch(tRoot, "Engine/notes.txt")
    Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).ClassFiles(tRoot, .tList), "list")
    Do $$$AssertEquals(tList, 1, "one class file")
    Do $$$AssertEquals($Get(tList(1)), "Engine/Y.cls", "it is Engine/Y.cls")
}

Method TestClassFilesFindsNestedFilesInOrder()
{
    Set tRoot = ..NewDir()
    Do ..Touch(tRoot, "Store/B.cls")
    Do ..Touch(tRoot, "BI/Cube.cls")
    Do ..Touch(tRoot, "Api/Sub/A.cls")
    Do ##class(OcuRush.Install.Installer).ClassFiles(tRoot, .tList)
    Do $$$AssertEquals(tList, 3, "three class files")
    Do $$$AssertEquals($Get(tList(1)) _ "," _ $Get(tList(2)) _ "," _ $Get(tList(3)), "Api/Sub/A.cls,BI/Cube.cls,Store/B.cls", "sorted by path")
}

}
