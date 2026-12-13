/// Tests of <class>OcuRush.Install.Installer</class>'s arguments and class list, and of its weather step against a local stub of the forecast
/// service. Each test makes its own scratch tree and removes it.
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
/// the objects, the production after the cubes, the weather settings right after the production, the dashboard and its viewer right after the web
/// applications, the season's activation right after the viewer, the warm-up game right after the activation, the new game right after the warm-up, and the record of the production's start as the last step.
Method TestStepOrder()
{
    Set tSteps = $ListFromString(##class(OcuRush.Install.Installer).#STEPS, ",")
    Set tLoad = $ListFind(tSteps, "StepLoadKit"), tObjects = $ListFind(tSteps, "StepCustomObjects")
    Set tCubes = $ListFind(tSteps, "StepLateCubes"), tProduction = $ListFind(tSteps, "StepProduction")
    Do $$$AssertTrue(tLoad > 0, "the kit load is a step")
    Do $$$AssertEquals(tObjects, tLoad + 1, "the custom objects come right after the kit load")
    Do $$$AssertEquals(tCubes, tObjects + 1, "the cube classes come right after the objects")
    Do $$$AssertEquals(tProduction, tCubes + 1, "the production comes right after the cubes")
    Set tWeather = $ListFind(tSteps, "StepWeather")
    Do $$$AssertEquals(tWeather, tProduction + 1, "the weather settings come right after the production")
    Set tWeb = $ListFind(tSteps, "StepWebApps"), tSeason = $ListFind(tSteps, "StepActivateSeason")
    Set tDashboard = $ListFind(tSteps, "StepDashboard"), tViewer = $ListFind(tSteps, "StepViewer")
    Do $$$AssertTrue(tWeb > 0, "the web applications are a step")
    Do $$$AssertEquals(tDashboard, tWeb + 1, "the dashboard comes right after the web applications")
    Do $$$AssertEquals(tViewer, tDashboard + 1, "the viewer comes right after the dashboard")
    Do $$$AssertEquals(tSeason, tViewer + 1, "the season's activation comes right after the viewer")
    Set tWarm = $ListFind(tSteps, "StepWarm")
    Do $$$AssertTrue(tWarm > 0, "the warm-up game is a step")
    Do $$$AssertEquals(tWarm, tSeason + 1, "the warm-up game comes right after the season's activation")
    Set tGame = $ListFind(tSteps, "StepNewGame")
    Do $$$AssertTrue(tGame > 0, "the new game is a step")
    Do $$$AssertEquals(tGame, tWarm + 1, "the new game comes right after the warm-up game")
    Do $$$AssertEquals($ListFind(tSteps, "StepStart"), tGame + 1, "the record of the production's start comes right after the new game")
    Do $$$AssertEquals($ListFind(tSteps, "StepStart"), $ListLength(tSteps), "the record of the start is the last step")
    Do $$$AssertTrue($ListFind(tSteps, "StepJournal") > 0, "the journal setting is a step")
}

/// Each install profile's configuration step stores its own dashboard link (AD-18): the <b>local</b> profile the link of <class>OcuRush.BI.Dashboard</class>, the <b>demo</b> and
/// <b>test</b> profiles "" (the state then has no link and the result screen no anchor). The instance's own profile and link are put back after the test.
Method TestEachProfileStoresItsDashboardLink()
{
    Set tKept = ##class(OcuRush.Engine.Config).DashboardLink(), tRoot = ##class(OcuRush.Engine.Config).Root(), tInstalled = ##class(OcuRush.Engine.Config).Profile(), tFault = ""
    Try {
        For tProfile = "local", "demo", "test" {
            Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).StepConfig(tRoot, tProfile), "the " _ tProfile _ " profile's configuration step succeeds")
            Set tLink = ##class(OcuRush.Engine.Config).DashboardLink()
            Do $$$AssertEquals(tLink, $Select(tProfile = "local": ##class(OcuRush.BI.Dashboard).#LINK, 1: ""), "the " _ tProfile _ " profile stores " _ $Select(tProfile = "local": "the dashboard's link", 1: "no link"))
        }
        Do $$$AssertEquals(##class(OcuRush.BI.Dashboard).#LINK, "/csp/sc/_DeepSee.UserPortal.DashboardViewer.zen?DASHBOARD=OcuRush/Warehouse.dashboard", "the link is a path to the dashboard viewer of the product's web application")
    } Catch ex {
        Set tFault = ex.DisplayString()
    }
    Do ##class(OcuRush.Install.Installer).StepConfig(tRoot, tInstalled)
    Do $$$AssertEquals(##class(OcuRush.Engine.Config).Profile() _ "|" _ ##class(OcuRush.Engine.Config).DashboardLink(), tInstalled _ "|" _ tKept, "the instance's own configuration is put back")
    Do $$$AssertEquals(tFault, "", "the test ran to its end")
}

/// Each install profile's configuration step stores its own teaser link and the numbers of the new rules (AD-18): the <b>demo</b> profile the video's link, <b>local</b> and <b>test</b> none
/// (so the queue view's <b>teaser</b> is null there), and every profile the idle rule's 300 and 60 seconds, the log's 3 days and the public call cap of 1000. The instance's own values are put back after the test.
Method TestEachProfileStoresItsTeaserLinkAndTheNewLimits()
{
    Set tRoot = ##class(OcuRush.Engine.Config).Root(), tInstalled = ##class(OcuRush.Engine.Config).Profile(), tFault = ""
    Try {
        For tProfile = "local", "demo", "test" {
            Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).StepConfig(tRoot, tProfile), "the " _ tProfile _ " profile's configuration step succeeds")
            Do $$$AssertEquals(##class(OcuRush.Engine.Config).TeaserLink(), $Select(tProfile = "demo": "https://www.youtube.com/watch?v=Ejkxns9Mv6c", 1: ""), "the " _ tProfile _ " profile stores " _ $Select(tProfile = "demo": "the teaser link", 1: "no teaser link"))
            Do $$$AssertEquals(##class(OcuRush.Engine.Config).SeatActionIdle() _ "|" _ ##class(OcuRush.Engine.Config).SeatNotice() _ "|" _ ##class(OcuRush.Engine.Config).LogKeptDays() _ "|" _ ##class(OcuRush.Engine.Config).PublicCallCap(), "300|60|3|1000", "the " _ tProfile _ " profile stores the new limits")
        }
    } Catch ex {
        Set tFault = ex.DisplayString()
    }
    Do ##class(OcuRush.Install.Installer).StepConfig(tRoot, tInstalled)
    Do $$$AssertEquals(tFault, "", "the test ran to its end")
}

/// The journal step sets the instance's <b>DaysBeforePurge</b> to <method>OcuRush.Engine.Config.DemoJournalDays</method> (1) for the <b>demo</b> profile and changes nothing for <b>local</b>
/// and <b>test</b>, which keep the value the instance had. The instance's own value is put back after the test.
Method TestTheJournalSettingIsTheDemosAndNoOthers()
{
    Set tNs = $NAMESPACE
    New $NAMESPACE
    Set $NAMESPACE = "%SYS"
    Do ##class(Config.Journal).Get(.tProps)
    Set tKept = tProps("DaysBeforePurge")
    Set $NAMESPACE = tNs
    Try {
        Do $$$AssertEquals(##class(OcuRush.Engine.Config).DemoJournalDays(), 1, "the demo keeps 1 day")
        Do ..SetDays(2)
        For tProfile = "local", "test" {
            Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).StepJournal("", tProfile), "the " _ tProfile _ " step runs")
            Do $$$AssertEquals(..Days(), 2, "the " _ tProfile _ " profile leaves the instance's value")
        }
        Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).StepJournal("", "demo"), "the demo step runs")
        Do $$$AssertEquals(..Days(), 1, "the demo profile sets 1 day")
        Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).StepJournal("", "demo"), "the demo step runs again")
        Do $$$AssertEquals(..Days(), 1, "and it stays 1")
        Do $$$AssertEquals($NAMESPACE, tNs, "the step leaves the namespace as it found it")
    } Catch ex {
        Do $$$AssertEquals(ex.DisplayString(), "", "the test ran to its end")
    }
    Do ..SetDays(tKept)
}

/// <b>Config.Journal</b>'s <b>DaysBeforePurge</b>, read in <b>%SYS</b>.
ClassMethod Days() As %Integer
{
    Set tNs = $NAMESPACE
    New $NAMESPACE
    Set $NAMESPACE = "%SYS"
    Do ##class(Config.Journal).Get(.tProps)
    Set $NAMESPACE = tNs
    Return tProps("DaysBeforePurge")
}

/// Sets <b>Config.Journal</b>'s <b>DaysBeforePurge</b> to <var>days</var>, in <b>%SYS</b>.
ClassMethod SetDays(days As %Integer)
{
    Set tNs = $NAMESPACE
    New $NAMESPACE
    Set $NAMESPACE = "%SYS"
    Do ##class(Config.Journal).Get(.tProps)
    Set tProps("DaysBeforePurge") = days
    Do ##class(Config.Journal).Modify(.tProps)
    Set $NAMESPACE = tNs
}

/// The last step records the start of the production as the start the duty has finished for (<b>^OcuRush.Start("done")</b>), prints a <b>Start:</b> line and no password, and for an image
/// it also seals the service user; here it runs without the image flag, so the credential is still there. The record the instance held is put back after the test.
Method TestTheLastStepRecordsTheStartAsDone()
{
    Set tHad = $Data(^OcuRush.Start("done")), tKept = $Get(^OcuRush.Start("done"))
    Kill ^OcuRush.Start("done")
    Set tStart = ##class(OcuRush.Product.Production).ProductionStartedAt()
    Do $$$AssertTrue(tStart '= "", "the production runs and has a start")
    Set tSC = ##class(OcuRush.Install.Installer).StepStart("", "local")
    Do $$$AssertStatusOK(tSC, "the step runs")
    Do $$$AssertEquals($Get(^OcuRush.Start("done")), tStart, "it records the start now")
    Do $$$AssertEquals(##class(OcuRush.Engine.Restart).Due(), 0, "so the duty is not due")
    Do $$$AssertEquals(##class(OcuRush.Engine.Restart).Ready(), 1, "and the server is ready")
    Do $$$AssertTrue(##class(OcuRush.Product.ServiceUser).ServiceUserState().credentialExists, "the credential is still there, as it is without the image flag")
    If tHad {
        Set ^OcuRush.Start("done") = tKept
    } Else {
        Kill ^OcuRush.Start("done")
    }
}

/// The last step seals the service user only for the Docker build (the image flag, <b>Run</b>'s fourth argument): with the flag the credential is gone and the user remains; the pair is put back after the test.
Method TestTheImageFlagSealsTheServiceUser()
{
    Set tHad = $Data(^OcuRush.Start("done")), tKept = $Get(^OcuRush.Start("done"))
    Set tSC = ##class(OcuRush.Install.Installer).StepStart("", "local", 1)
    Set tState = ##class(OcuRush.Product.ServiceUser).ServiceUserState()
    Do ##class(OcuRush.Product.ServiceUser).EnsureServiceUser()
    Set tBack = ##class(OcuRush.Product.ServiceUser).ServiceUserState()
    If tHad {
        Set ^OcuRush.Start("done") = tKept
    } Else {
        Kill ^OcuRush.Start("done")
    }
    Do $$$AssertStatusOK(tSC, "the step runs with the image flag")
    Do $$$AssertEquals(tState.exists _ "|" _ tState.credentialExists, "1|0", "the user remains and the credential is gone")
    Do $$$AssertEquals(tBack.exists _ "|" _ tBack.credentialExists, "1|1", "the pair is put back after the test")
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

/// Which season each install profile activates (Story 6.1, AC 5), read from <parameter>SEASONS</parameter> with no install: <b>local</b> and <b>demo</b> activate <b>rush-week</b>, and <b>test</b>
/// stays on <b>fixture-3day</b>, which every unit, contract and end-to-end test uses; and each of the two seasons has its folder with a season file under the installed content.
Method TestEachProfileActivatesItsSeason()
{
    Set tPairs = ##class(OcuRush.Install.Installer).#SEASONS
    Kill tSeason
    For i = 1:1:$Length(tPairs, ",") {
        Set tSeason($Piece($Piece(tPairs, ",", i), ":", 1)) = $Piece($Piece(tPairs, ",", i), ":", 2)
    }
    Do $$$AssertEquals($Get(tSeason("local")), "rush-week", "the local profile activates Rush Week")
    Do $$$AssertEquals($Get(tSeason("demo")), "rush-week", "the demo profile activates Rush Week")
    Do $$$AssertEquals($Get(tSeason("test")), "fixture-3day", "the test profile stays on the fixture")
    Set tName = ""
    For {
        Set tName = $Order(tSeason(tName), 1, tId)
        Quit:tName=""
        Do $$$AssertTrue(##class(%File).Exists(##class(OcuRush.Engine.Config).Root() _ "content/" _ tId _ "/" _ ##class(OcuRush.Content.Loader).#SEASONFILE), "the " _ tName _ " profile's season has its folder and season file")
    }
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

/// Starts a stub of the forecast service in the mode <var>stubMode</var> with the body text <var>text</var> (or the status <var>text</var> for <b>fail</b>) and returns
/// in <var>pointsUrl</var> its address for a point (the stub's base and <b>/points/</b>). Returns 1 when it is started.
Method StartPoints(stubMode As %String, text As %String, Output pointsUrl As %String) As %Boolean
{
    Set pointsUrl = ""
    Set tArg = $Select(stubMode = "fail": text, 1: ##class(OcuRush.Test.WeatherStub).Body(text))
    If '$$$AssertStatusOK(##class(OcuRush.Test.WeatherStub).Start(stubMode, tArg, .tUrl), "the stub is started") Return 0
    Set pointsUrl = $Piece(tUrl, "/forecast/hourly") _ "/points/"
    Return 1
}

/// Runs <method>OcuRush.Engine.Weather.Check</method> against a stub of the forecast service in the mode <var>mode</var> with the body text
/// <var>text</var> (or the status <var>text</var> for <b>fail</b>); the check's four answers come back in <var>answer</var> as <b>{mode, url, point, reason}</b>.
Method CheckAgainst(stubMode As %String, text As %String, Output answer As %DynamicObject)
{
    Set answer = ""
    If '..StartPoints(stubMode, text, .tPointsUrl) Return
    Do ##class(OcuRush.Engine.Weather).Check(.tMode, .tHourly, .tPoint, .tReason, tPointsUrl)
    Set answer = {"mode": (tMode), "url": (tHourly), "point": (tPoint), "reason": (tReason)}
}

/// AC 4: the check against a stub of the forecast service. An answer whose hourly address has the service's prefix and suffix is <b>live</b>, with the address and the
/// rounded point; a 404 is <b>recorded</b> with <b>http-404</b>; an address on another host, one that lacks the suffix and an answer with no address are <b>recorded</b> with
/// <b>bad-answer</b>. The <b>test</b> profile's step sets <b>recorded</b> with no address and no point and prints its line, whatever the settings were, and sends no request:
/// a stub it is handed as the forecast service's address for a point is not asked. The other lines are the ruled ones. The settings are put back after the test.
Method TestTheWeatherCheckSetsTheMode()
{
    Do ..KeepWeather()
    Set tService = "https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly"
    Set tWhere = "the forecast service did not resolve the warehouse at 40.2641,-76.7954: "
    Do ..CheckAgainst("points", {"properties": {"forecastHourly": (tService)}}.%ToJSON(), .tLive)
    If $IsObject(tLive) Do $$$AssertEquals(tLive.mode _ "|" _ tLive.url _ "|" _ tLive.point _ "|" _ tLive.reason, "live|" _ tService _ "|40.2641,-76.7954|", "an address with the service's prefix and suffix is live, with the rounded point")
    Set tSeen = ##class(OcuRush.Test.WeatherStub).Seen()
    Do $$$AssertEquals(tSeen.path _ "|" _ tSeen.userAgent _ "|" _ tSeen.accept, "/points/40.2641,-76.7954|OcuRush|application/geo+json", "the check asks for the rounded point, as OcuRush, for geo+json")
    Do ..CheckAgainst("fail", 404, .tFail)
    If $IsObject(tFail) Do $$$AssertEquals(tFail.mode _ "|" _ tFail.url _ "|" _ tFail.point _ "|" _ tFail.reason, "recorded|||" _ tWhere _ "http-404", "a 404 is recorded, with the code")
    Do ..CheckAgainst("points", {"properties": {"forecastHourly": "https://example.org/gridpoints/CTP/109,38/forecast/hourly"}}.%ToJSON(), .tOther)
    If $IsObject(tOther) Do $$$AssertEquals(tOther.mode _ "|" _ tOther.reason, "recorded|" _ tWhere _ "bad-answer", "an address on another host is a bad answer")
    Do ..CheckAgainst("points", {"properties": {"forecastHourly": "https://api.weather.gov/gridpoints/CTP/109,38/forecast"}}.%ToJSON(), .tNoSuffix)
    If $IsObject(tNoSuffix) Do $$$AssertEquals(tNoSuffix.mode _ "|" _ tNoSuffix.reason, "recorded|" _ tWhere _ "bad-answer", "an address without the suffix is a bad answer")
    Do ..CheckAgainst("points", "{}", .tNone)
    If $IsObject(tNone) Do $$$AssertEquals(tNone.mode _ "|" _ tNone.reason, "recorded|" _ tWhere _ "bad-answer", "an answer with no address is a bad answer")
    Do ##class(OcuRush.Engine.Config).SetWeather("live", "http://127.0.0.1:1/forecast/hourly", "40.2641,-76.7954")
    If ..StartPoints("points", {"properties": {"forecastHourly": (tService)}}.%ToJSON(), .tPointsUrl) {
        Set tSC = ..CallText("OcuRush.Install.Installer", "StepWeather", .tText, ##class(OcuRush.Engine.Config).Root(), "test", tPointsUrl)
        Do $$$AssertStatusOK(tSC, "the test profile's step returns OK")
        Do $$$AssertEquals($Translate(tText, $Char(13, 10)), "Weather: recorded (profile test, no forecast request)", "it prints its line")
        Do $$$AssertEquals(##class(OcuRush.Engine.Config).WeatherMode() _ "|" _ ##class(OcuRush.Engine.Config).WeatherUrl() _ "|" _ ##class(OcuRush.Engine.Config).WeatherPoint(), "recorded||", "and sets recorded, with no address and no point")
        Do $$$AssertEquals(##class(OcuRush.Test.WeatherStub).Seen().path, "", "and sends no request: the stub it was handed for a point was not asked")
    }
    Do $$$AssertEquals(##class(OcuRush.Install.Installer).WeatherLine("live", "40.2641,-76.7954", ""), "Weather: live (the forecast service resolves the warehouse at 40.2641,-76.7954)", "the live line")
    Do $$$AssertEquals(##class(OcuRush.Install.Installer).WeatherLine("recorded", "", "the product holds 2 warehouses, not one"), "Weather: recorded (the product holds 2 warehouses, not one)", "a recorded line names its reason")
}

/// AC 4: the <b>local</b> and <b>demo</b> steps run the check against a stub of the forecast service and store what it found. An answer with the service's hourly address
/// stores <b>live</b>, the address and the rounded point, and the step prints the live line; a 404 stores <b>recorded</b> with no address and no point, over the settings
/// the first step left, and prints the line with its reason. Each step returns OK. The settings are put back after the test.
Method TestTheLocalAndDemoStepsStoreWhatTheCheckFound()
{
    Do ..KeepWeather()
    Set tService = "https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly"
    Set tRoot = ##class(OcuRush.Engine.Config).Root()
    Do ##class(OcuRush.Engine.Config).SetWeather("recorded", "", "")
    If '..StartPoints("points", {"properties": {"forecastHourly": (tService)}}.%ToJSON(), .tLiveUrl) Return
    Set tSC = ..CallText("OcuRush.Install.Installer", "StepWeather", .tText, tRoot, "local", tLiveUrl)
    Do $$$AssertStatusOK(tSC, "the local profile's step returns OK")
    Do $$$AssertEquals($Translate(tText, $Char(13, 10)), "Weather: live (the forecast service resolves the warehouse at 40.2641,-76.7954)", "it prints the live line")
    Do $$$AssertEquals(##class(OcuRush.Engine.Config).WeatherMode() _ "|" _ ##class(OcuRush.Engine.Config).WeatherUrl() _ "|" _ ##class(OcuRush.Engine.Config).WeatherPoint(), "live|" _ tService _ "|40.2641,-76.7954", "and stores live, with the hourly address and the rounded point")
    If '..StartPoints("fail", 404, .tFailUrl) Return
    Set tSC = ..CallText("OcuRush.Install.Installer", "StepWeather", .tText, tRoot, "demo", tFailUrl)
    Do $$$AssertStatusOK(tSC, "the demo profile's step returns OK when the service does not answer")
    Do $$$AssertEquals($Translate(tText, $Char(13, 10)), "Weather: recorded (the forecast service did not resolve the warehouse at 40.2641,-76.7954: http-404)", "it prints the recorded line with its reason")
    Do $$$AssertEquals(##class(OcuRush.Engine.Config).WeatherMode() _ "|" _ ##class(OcuRush.Engine.Config).WeatherUrl() _ "|" _ ##class(OcuRush.Engine.Config).WeatherPoint(), "recorded||", "and stores recorded, with no address and no point")
}

/// AC 4: the warehouse's point is the kit's coordinates of <b>LOC-WARE-001</b> (<b>40.264070, -76.795410</b> at the pinned commit), rounded to 4 places, read through the
/// data API's locations with the type <b>Warehouse</b>.
Method TestTheWarehousePointIsTheKitsCoordinates()
{
    Set tFound = ##class(OcuRush.Engine.Weather).Warehouse(.tPoint, .tProblem)
    Do $$$AssertEquals(tFound _ "|" _ tPoint _ "|" _ tProblem, "1|40.2641,-76.7954|", "the warehouse's point is the kit's coordinates, rounded")
}

/// AC 8 (DW-132): the installer's <b>Weather:</b> line states only true reasons. When the product's warehouse list cannot be read (the read names a data API the product does not
/// have, through <class>OcuRush.Test.WeatherListDouble</class>), <b>Warehouse</b> and <b>Check</b> give "the product's warehouse list could not be read"; when the check stops with an
/// error after the list was read (<class>OcuRush.Test.WeatherThrowDouble</class>), <b>Check</b> gives "the forecast check stopped with an error". Both are <b>recorded</b> with no address and no point,
/// and the lines are the ruled ones, word for word. No request goes to the forecast service.
Method TestTheWeatherLineStatesOnlyTrueReasons()
{
    Set tFound = ##class(OcuRush.Test.WeatherListDouble).Warehouse(.tPoint, .tProblem)
    Do $$$AssertEquals(tFound _ "|" _ tPoint _ "|" _ tProblem, "0||the product's warehouse list could not be read", "a failed locations read is a warehouse list that could not be read")
    Do ##class(OcuRush.Test.WeatherListDouble).Check(.tMode, .tUrl, .tPoint, .tReason)
    Do $$$AssertEquals(tMode _ "|" _ tUrl _ "|" _ tPoint _ "|" _ tReason, "recorded|||the product's warehouse list could not be read", "the check is recorded, with no address and no point, and says the list could not be read")
    Do $$$AssertEquals(##class(OcuRush.Install.Installer).WeatherLine("recorded", "", tReason), "Weather: recorded (the product's warehouse list could not be read)", "the line is the ruled one")
    Do ##class(OcuRush.Test.WeatherThrowDouble).Check(.tMode, .tUrl, .tPoint, .tReason)
    Do $$$AssertEquals(tMode _ "|" _ tUrl _ "|" _ tPoint _ "|" _ tReason, "recorded|||the forecast check stopped with an error", "a check that throws is recorded, with no address and no point, and says it stopped")
    Do $$$AssertEquals(##class(OcuRush.Install.Installer).WeatherLine("recorded", "", tReason), "Weather: recorded (the forecast check stopped with an error)", "the line is the ruled one")
}

/// <method>OcuRush.Install.Installer.PreflightWords</method> refuses each wrong state in plain words and passes a good one: the namespace is not SC, a transaction is open, UnknownUser holds <b>%All</b>
/// (alone or among other roles), the web server is off, and the web server has no port. The namespace is decided first, then the transaction. A call made before the system's settings are read
/// (both empty) skips the last two clauses. <method>Preflight</method> passes in this session, and inside a transaction it refuses, and <method>Run</method> then stops before its first step, naming the
/// transaction. That <method>Run</method> is given a scratch root whose one class file cannot load, so a <method>Run</method> that did not check first would stop at its class load and change nothing.
Method TestPreflightRefusesEachCase()
{
    Set tClass = "OcuRush.Install.Installer"
    Do $$$AssertEquals($ClassMethod(tClass, "PreflightWords", "SC", 0, "", 1, 52773), "", "a good set passes")
    Do $$$AssertEquals($ClassMethod(tClass, "PreflightWords", "SC", 0, "%Operator,%Manager", 1, 52773), "", "UnknownUser's other roles pass")
    Set tWords = $ClassMethod(tClass, "PreflightWords", "USER", 0, "", 1, 52773)
    Do $$$AssertTrue((tWords [ "run it in the namespace SC") && (tWords [ "USER"), "another namespace is refused, by name: " _ tWords)
    Set tWords = $ClassMethod(tClass, "PreflightWords", "SC", 2, "", 1, 52773)
    Do $$$AssertTrue((tWords [ "transaction") && (tWords [ "level 2"), "a transaction is refused, by its level: " _ tWords)
    Set tWords = $ClassMethod(tClass, "PreflightWords", "SC", 0, "%All", 1, 52773)
    Do $$$AssertTrue(tWords [ "UnknownUser holds %All", "%All on UnknownUser is refused: " _ tWords)
    Set tWords = $ClassMethod(tClass, "PreflightWords", "SC", 0, "%Operator,%All", 1, 52773)
    Do $$$AssertTrue(tWords [ "UnknownUser holds %All", "%All among other roles is refused: " _ tWords)
    Set tWords = $ClassMethod(tClass, "PreflightWords", "SC", 0, "", 0, 52773)
    Do $$$AssertTrue(tWords [ "web server is off or has no port", "a web server that is off is refused: " _ tWords)
    Set tWords = $ClassMethod(tClass, "PreflightWords", "SC", 0, "", 1, 0)
    Do $$$AssertTrue(tWords [ "web server is off or has no port", "a web server with no port is refused: " _ tWords)
    Do $$$AssertTrue($ClassMethod(tClass, "PreflightWords", "USER", 1, "%All", 0, 0) [ "namespace SC", "the namespace is decided first")
    Do $$$AssertTrue($ClassMethod(tClass, "PreflightWords", "SC", 1, "%All", 0, 0) [ "transaction", "then the transaction")
    Do $$$AssertEquals($ClassMethod(tClass, "PreflightWords", "SC", 0, "%All", "", ""), "", "settings not read yet skip the last two clauses")
    Do $$$AssertStatusOK($ClassMethod(tClass, "Preflight"), "this session, in SC outside a transaction, passes the preflight")
    Set tFault = "", tText = "", tSC2 = $$$OK, tScratch = ..NewDir()
    Do ..Touch(tScratch, "Engine/Y.cls")
    TStart
    Try {
        Set tSC = $ClassMethod(tClass, "Preflight")
        If $$$ISERR(tSC) Set tSC2 = ..CallText(tClass, "Run", .tText, tScratch, "test")
    } Catch ex {
        Set tFault = ex.DisplayString()
    }
    While $TLevel > 0 {
        TRollback
    }
    If '$$$AssertEquals(tFault, "", "the calls inside the transaction ran to their end") Return
    Do $$$AssertStatusNotOK(tSC, "inside a transaction the preflight refuses")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "transaction", "and names it")
    Do $$$AssertStatusNotOK(tSC2, "inside a transaction Run refuses (it is called only when the preflight refused, so a missing refusal never runs a real install here)")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC2) [ "transaction", "and names the transaction: " _ $System.Status.GetOneStatusText(tSC2))
    Do $$$AssertEquals($ZStrip(tText, "<>W"), "", "and writes no step line")
}

/// The <b>Classes:</b> line (<method>OcuRush.Install.Installer.ClassesLine</method>) says every class has its file when none lacks one, and otherwise gives the count and at most ten names, then how many more.
/// A class definition of the package <b>OcuRush</b> that was written by hand and has no file under the installed source is named by
/// <method>OcuRush.Install.Installer.OrphanClasses</method>, and is not once it is deleted; the installer's own class, which has a file, is never named. Nothing is deleted by the report.
Method TestClassesWithNoFileAreReported()
{
    Set tClass = "OcuRush.Install.Installer", tProbe = "OcuRush.Test.OrphanProbe"
    Do $$$AssertEquals($ClassMethod(tClass, "ClassesLine", 0, ""), "Classes: every OcuRush class has its file", "none without a file")
    Do $$$AssertEquals($ClassMethod(tClass, "ClassesLine", 2, $ListBuild("OcuRush.A", "OcuRush.B")), "Classes: 2 without a file under src/OcuRush/: OcuRush.A, OcuRush.B", "two are named")
    Set tMany = ""
    For i = 1:1:12 {
        Set tMany = tMany _ $ListBuild("C" _ i)
    }
    Do $$$AssertEquals($ClassMethod(tClass, "ClassesLine", 12, tMany), "Classes: 12 without a file under src/OcuRush/: C1, C2, C3, C4, C5, C6, C7, C8, C9, C10 and 2 more", "ten are named, then the rest are counted")
    Set tRoot = ##class(OcuRush.Engine.Config).Root()
    Do ##class(%Dictionary.ClassDefinition).%DeleteId(tProbe)
    Set tBefore = $ClassMethod(tClass, "OrphanClasses", tRoot, .tBeforeNames)
    Do $$$AssertEquals($ListFind(tBeforeNames, tProbe), 0, "the probe class is not named before it exists")
    Do $$$AssertEquals($ListFind(tBeforeNames, tClass), 0, "the installer's own class is never named")
    Set tDef = ##class(%Dictionary.ClassDefinition).%New(tProbe)
    Set tDef.Super = "%RegisteredObject"
    Do $$$AssertStatusOK(tDef.%Save(), "the class is defined, with no file")
    Set tDef = ""
    Set tAfter = $ClassMethod(tClass, "OrphanClasses", tRoot, .tAfterNames)
    Set tLine = $ClassMethod(tClass, "ClassesLine", tAfter, tAfterNames)
    Do ##class(%Dictionary.ClassDefinition).%DeleteId(tProbe)
    Do $$$AssertTrue($ListFind(tAfterNames, tProbe) > 0, "the probe class is named")
    Do $$$AssertEquals(tAfter, tBefore + 1, "and it is the one more")
    Do $$$AssertTrue(tLine [ tProbe, "the line names it: " _ tLine)
    Do $$$AssertEquals($ClassMethod(tClass, "OrphanClasses", tRoot, .tGone), tBefore, "it is not named once it is deleted")
}

/// The configuration step stores the instance's web port (read from the instance's own setting, not the one already stored) and the package flag, and the step called with no flag stores 0:
/// a stored port that is not the instance's is replaced, <method>OcuRush.Engine.Config.WebPort</method> and <method>OcuRush.Engine.Config.Package</method> read them back. On an instance whose web server is on
/// another port than the image's (<class>OcuRush.Test.InstallerFactsDouble</class>) the step stores that port. The instance's own settings are put back after the test.
Method TestThePackageFlagAndWebPortAreStored()
{
    Set tRoot = ##class(OcuRush.Engine.Config).Root(), tProfile = ##class(OcuRush.Engine.Config).Profile()
    Set tPort = ##class(OcuRush.Engine.Config).WebPort(), tPackage = ##class(OcuRush.Engine.Config).Package(), tFault = ""
    Try {
        Do ##class(OcuRush.Engine.Config).Put("webPort", 1)
        Do $$$AssertEquals(##class(OcuRush.Engine.Config).WebPort(), 1, "the stored port is read back")
        Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).StepConfig(tRoot, tProfile, 1), "the configuration step with the package flag succeeds")
        Do $$$AssertEquals(##class(OcuRush.Engine.Config).Package(), 1, "the package flag is stored")
        Do $$$AssertEquals(##class(OcuRush.Engine.Config).WebPort(), tPort, "the web port is the instance's own, in place of the one stored before")
        Do $$$AssertStatusOK(##class(OcuRush.Test.InstallerFactsDouble).StepConfig(tRoot, tProfile, 1), "the step on an instance whose web server is on another port succeeds")
        Do $$$AssertEquals(##class(OcuRush.Engine.Config).WebPort(), ##class(OcuRush.Test.InstallerFactsDouble).#WEBPORT, "it stores that port, not a fixed one")
        Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).StepConfig(tRoot, tProfile), "the step with no flag succeeds")
        Do $$$AssertEquals(##class(OcuRush.Engine.Config).Package(), 0, "the flag is 0 without it")
    } Catch ex {
        Set tFault = ex.DisplayString()
    }
    Do ##class(OcuRush.Engine.Config).StoreInstance(tPort, tPackage)
    Do $$$AssertEquals(tFault, "", "the test ran to its end")
}

}
