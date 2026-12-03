/// Tests of OcuRush's security setup on an installed instance: IRIS BI for /csp/sc, the role
/// OcuRushPlayer, the web applications /ocurush and /ocurush/api, the page path guard, and the
/// steps that make them reporting <b>unchanged</b> on a second run. Every product call goes through
/// <class>OcuRush.Product.Gateway</class>; the tests change nothing.
Class OcuRush.Test.WebApps Extends OcuRush.Test.ScratchCase
{

/// The tests read the installed applications; a run on an instance without them stops here with a
/// message that names the missing application.
Method OnBeforeAllTests() As %Status
{
    For tName = "/ocurush", "/ocurush/api" {
        If '##class(OcuRush.Product.Gateway).WebApplication(tName).exists {
            Return $$$ERROR($$$GeneralError, "OcuRush.Test.WebApps needs an installed instance: the web application " _ tName _ " does not exist.")
        }
    }
    Return $$$OK
}

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// Checks that the web application <var>name</var> is as the install makes it.
Method CheckApplication(name As %String, dispatchClass As %String)
{
    Set tApp = ##class(OcuRush.Product.Gateway).WebApplication(name)
    Do $$$AssertTrue(tApp.exists, name _ " exists")
    Do $$$AssertEquals(tApp.namespace, "SC", name _ " runs in SC")
    Do $$$AssertEquals(tApp.dispatchClass, dispatchClass, name _ " dispatches to " _ dispatchClass)
    Do $$$AssertEquals(tApp.autheEnabled, 64, name _ " is unauthenticated only")
    Do $$$AssertEquals(tApp.matchRoles, ":" _ ##class(OcuRush.Product.Gateway).#PLAYERROLE, name _ " matches exactly the player role")
    Do $$$AssertEquals(tApp.resource, "", name _ " has no resource")
    Do $$$AssertEquals(tApp.deepSeeEnabled, 0, name _ " has IRIS BI off")
}

Method TestProductBIIsOn()
{
    Set tApp = ##class(OcuRush.Product.Gateway).WebApplication("/csp/sc")
    Do $$$AssertEquals(tApp.deepSeeEnabled, 1, "IRIS BI is on for /csp/sc")
    Do $$$AssertEquals(tApp.autheEnabled, 32, "/csp/sc keeps its authentication")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).EnableProductBI(.tChanged), "enabling it again succeeds")
    Do $$$AssertEquals(tChanged, 0, "enabling it again changes nothing")
}

Method TestPageApplication()
{
    Do ..CheckApplication("/ocurush", "OcuRush.Api.Page")
}

Method TestApiApplication()
{
    Do ..CheckApplication("/ocurush/api", "OcuRush.Api.Game")
}

Method TestPlayerRoleHoldsOnlyTheListedResources()
{
    Do $$$AssertEquals(##class(OcuRush.Product.Gateway).RoleResources(##class(OcuRush.Product.Gateway).#PLAYERROLE), "%DB_SC:R", "the player role holds exactly %DB_SC:R")
    Do $$$AssertEquals(##class(OcuRush.Product.Gateway).#PLAYERRESOURCES, "%DB_SC:R", "the list is the one parameter")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).EnsurePlayerRole(.tChanged), "ensuring it again succeeds")
    Do $$$AssertEquals(tChanged, 0, "ensuring it again changes nothing")
}

Method TestEnsureApplicationChangesNothingTwice()
{
    Set tSC = ##class(OcuRush.Product.Gateway).EnsureWebApplication("/ocurush", "OcuRush.Api.Page", .tChanged)
    Do $$$AssertStatusOK(tSC, "ensuring /ocurush again succeeds")
    Do $$$AssertEquals(tChanged, 0, "ensuring /ocurush again changes nothing")
}

Method TestStepsReportUnchanged()
{
    For tStep = "StepEnableBI", "StepWebApps" {
        Set tSC = ..CallText("OcuRush.Install.Installer", tStep, .tText, "/opt/ocurush/", "test")
        Do $$$AssertStatusOK(tSC, tStep _ " succeeds")
        Do $$$AssertTrue(tText [ "unchanged", tStep _ " says unchanged: " _ tText)
    }
}

Method TestFilePathAcceptsOnlyPlainRelativePaths()
{
    Do $$$AssertEquals(##class(OcuRush.Api.Page).FilePath(""), "index.html", "an empty path means index.html")
    Do $$$AssertEquals(##class(OcuRush.Api.Page).FilePath("index.html"), "index.html", "index.html")
    Do $$$AssertEquals(##class(OcuRush.Api.Page).FilePath("js/app-1_a.min.js"), "js/app-1_a.min.js", "a nested file")
    For tPath = "../x", "a/../b", "/etc/passwd", "x%2e%2e", "a/./b", "a//b", "dir/", "a b", "a\b", "x?y", ".env", "js/.git/config", $Char(233) _ "x" {
        Do $$$AssertEquals(##class(OcuRush.Api.Page).FilePath(tPath), "", "refused: " _ tPath)
    }
}

Method TestServeAnswers404ForAFileOutsideWeb()
{
    Do $$$AssertTrue(##class(OcuRush.Engine.Config).Root() '= "", "the install root is set")
    Set tOutside = ##class(OcuRush.Engine.Config).Root() _ "src/OcuRush/Api/Page.cls"
    Do $$$AssertTrue(##class(%File).Exists(tOutside), "the file outside web/ exists: " _ tOutside)
    New %response
    Set %response = ##class(%CSP.Response).%New()
    Set tSC = ..CallText("OcuRush.Api.Page", "Serve", .tText, "../src/OcuRush/Api/Page.cls")
    Do $$$AssertStatusOK(tSC, "Serve returns")
    Do $$$AssertEquals(+%response.Status, 404, "a path out of web/ answers 404")
    Do $$$AssertEquals(tText, "", "and sends no file text")
}

}
