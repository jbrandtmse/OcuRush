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
/// applications, the season's activation right after the viewer, the warm-up game right after the activation, and the new game right after the warm-up, as the last step.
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
    Do $$$AssertEquals(tGame, $ListLength(tSteps), "the new game is the last step")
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

}
