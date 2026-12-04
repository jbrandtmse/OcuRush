/// Tests of <class>OcuRush.Install.Installer</class>'s arguments and class list. Each test makes
/// its own scratch tree and removes it.
Class OcuRush.Test.Installer Extends OcuRush.Test.ScratchCase
{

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

Method TestLateClassFilesListsOnlyLate()
{
    Set tRoot = ..NewDir()
    Do ..Touch(tRoot, "BI/Late/X.cls")
    Do ..Touch(tRoot, "BI/Late/Sub/Z.cls")
    Do ..Touch(tRoot, "BI/Late/notes.txt")
    Do ..Touch(tRoot, "BI/Cube.cls")
    Do ..Touch(tRoot, "Install/Installer.cls")
    Do ..Touch(tRoot, "Engine/Y.cls")
    Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).ClassFiles(tRoot, .tList, 1), "list the late files")
    Do $$$AssertEquals(tList, 2, "two late class files")
    For i = 1:1:tList {
        Set tFound(tList(i)) = ""
    }
    Do $$$AssertTrue($Data(tFound("BI/Late/X.cls")), "BI/Late/X.cls is listed")
    Do $$$AssertTrue($Data(tFound("BI/Late/Sub/Z.cls")), "BI/Late/Sub/Z.cls is listed")
    Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).ClassFiles(tRoot, .tAll), "list the normal files")
    Do $$$AssertEquals(tAll, 2, "the normal list is unchanged: it leaves out the late folder and the installer")
}

/// The steps run in AD-15's order: the custom objects after the kit load, the cube classes right after
/// the objects, the production after the cubes, the season's activation right after the web applications, and the
/// new game right after the activation, as the last step.
Method TestStepOrder()
{
    Set tSteps = $ListFromString(##class(OcuRush.Install.Installer).#STEPS, ",")
    Set tLoad = $ListFind(tSteps, "StepLoadKit"), tObjects = $ListFind(tSteps, "StepCustomObjects")
    Set tCubes = $ListFind(tSteps, "StepLateCubes"), tProduction = $ListFind(tSteps, "StepProduction")
    Do $$$AssertTrue(tLoad > 0, "the kit load is a step")
    Do $$$AssertEquals(tObjects, tLoad + 1, "the custom objects come right after the kit load")
    Do $$$AssertEquals(tCubes, tObjects + 1, "the cube classes come right after the objects")
    Do $$$AssertEquals(tProduction, tCubes + 1, "the production comes right after the cubes")
    Set tWeb = $ListFind(tSteps, "StepWebApps"), tSeason = $ListFind(tSteps, "StepActivateSeason")
    Do $$$AssertTrue(tWeb > 0, "the web applications are a step")
    Do $$$AssertEquals(tSeason, tWeb + 1, "the season's activation comes right after the web applications")
    Set tGame = $ListFind(tSteps, "StepNewGame")
    Do $$$AssertTrue(tGame > 0, "the new game is a step")
    Do $$$AssertEquals(tGame, tSeason + 1, "the new game comes right after the season's activation")
    Do $$$AssertEquals(tGame, $ListLength(tSteps), "the new game is the last step")
}

/// Each install profile names exactly one season, and a profile that names none stops the step with a message that
/// names the step.
Method TestEveryProfileNamesOneSeason()
{
    Set tProfiles = $ListFromString(##class(OcuRush.Install.Installer).#PROFILES, ",")
    Set tPairs = $ListFromString(##class(OcuRush.Install.Installer).#SEASONS, ",")
    Do $$$AssertTrue($ListLength(tProfiles) > 0, "there are profiles")
    Do $$$AssertEquals($ListLength(tPairs), $ListLength(tProfiles), "one pair for each profile")
    Set tPointer = 0
    While $ListNext(tProfiles, tPointer, tProfile) {
        Set tCount = 0, tPair = 0
        While $ListNext(tPairs, tPair, tText) {
            If $Piece(tText, ":", 1) = tProfile {
                Set tCount = tCount + 1
                Do $$$AssertTrue($Piece(tText, ":", 2) '= "", tProfile _ " names a season")
            }
        }
        Do $$$AssertEquals(tCount, 1, tProfile _ " is named once")
    }
    Set tSC = ##class(OcuRush.Install.Installer).StepActivateSeason("/nowhere/", "no-such-profile")
    Do $$$AssertStatusNotOK(tSC, "a profile with no season stops the step")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "StepActivateSeason", "the message names the step")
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
