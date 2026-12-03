/// Tests of OcuRush's security setup on an installed instance: IRIS BI for /csp/sc, the role
/// OcuRushPlayer, the web applications /ocurush and /ocurush/api, the page path guard, and the
/// steps that make them reporting <b>unchanged</b> on a second run, and the repair of drift (a role
/// stripped of its resources, a changed application, IRIS BI turned off) by a second install. The drift
/// methods only ever narrow the setup, never widen it. Every product call goes
/// through <class>OcuRush.Product.Security</class>. The drift tests change the setup on purpose and
/// <method>OnAfterOneTest</method> puts it back after every test, whatever the test did; the tests of
/// what the install made read <property>Installed</property>, taken before any test ran.
Class OcuRush.Test.WebApps Extends OcuRush.Test.ScratchCase
{

/// The security setup as the install left it, read before any test runs: <b>biApp</b>, <b>page</b> and
/// <b>api</b> (<method>OcuRush.Product.Security.WebApplication</method> of /csp/sc, /ocurush and
/// /ocurush/api) and <b>roleResources</b> (the player role's resources).
Property Installed As %DynamicObject;

/// The tests read the installed applications; a run on an instance without them stops here with a
/// message that names the missing application. Keeps the installed setup in <property>Installed</property>.
Method OnBeforeAllTests() As %Status
{
    For tName = "/ocurush", "/ocurush/api" {
        If '##class(OcuRush.Product.Security).WebApplication(tName).exists {
            Return $$$ERROR($$$GeneralError, "OcuRush.Test.WebApps needs an installed instance: the web application " _ tName _ " does not exist.")
        }
    }
    Set ..Installed = {"biApp": (##class(OcuRush.Product.Security).WebApplication("/csp/sc")), "page": (##class(OcuRush.Product.Security).WebApplication("/ocurush")), "api": (##class(OcuRush.Product.Security).WebApplication("/ocurush/api")), "roleResources": (##class(OcuRush.Product.Security).RoleResources(##class(OcuRush.Product.Security).#PLAYERROLE))}
    Return $$$OK
}

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// Puts the installed security setup back (BI flag, role, both applications), whatever the test did:
/// every repair is tried, and the statuses are returned together.
Method OnAfterOneTest(testname As %String) As %Status
{
    Set tSC = ##class(OcuRush.Product.Security).EnableProductBI()
    Set tSC = $$$ADDSC(tSC, ##class(OcuRush.Product.Security).EnsurePlayerRole())
    Set tSC = $$$ADDSC(tSC, ##class(OcuRush.Product.Security).EnsureWebApplication("/ocurush", "OcuRush.Api.Page"))
    Set tSC = $$$ADDSC(tSC, ##class(OcuRush.Product.Security).EnsureWebApplication("/ocurush/api", "OcuRush.Api.Game"))
    Return $$$ADDSC(tSC, ##super(testname))
}

/// Checks that the web application <var>name</var> is as the install makes it: <var>app</var> (a read of
/// <method>OcuRush.Product.Security.WebApplication</method>), or the application as it is now when
/// <var>app</var> is not given.
Method CheckApplication(name As %String, dispatchClass As %String, app As %DynamicObject = "")
{
    Set tApp = $Select($IsObject(app): app, 1: ##class(OcuRush.Product.Security).WebApplication(name))
    Do $$$AssertTrue(tApp.exists, name _ " exists")
    Do $$$AssertEquals(tApp.namespace, "SC", name _ " runs in SC")
    Do $$$AssertEquals(tApp.dispatchClass, dispatchClass, name _ " dispatches to " _ dispatchClass)
    Do $$$AssertEquals(tApp.autheEnabled, 64, name _ " is unauthenticated only")
    Do $$$AssertEquals(tApp.matchRoles, ":" _ ##class(OcuRush.Product.Security).#PLAYERROLE, name _ " matches exactly the player role")
    Do $$$AssertEquals(tApp.resource, "", name _ " has no resource")
    Do $$$AssertEquals(tApp.deepSeeEnabled, 0, name _ " has IRIS BI off")
    Do $$$AssertEquals(tApp.enabled, 1, name _ " is enabled")
}

Method TestProductBIIsOn()
{
    Set tApp = ..Installed.biApp
    Do $$$AssertEquals(tApp.deepSeeEnabled, 1, "the install turned IRIS BI on for /csp/sc")
    Do $$$AssertEquals(tApp.autheEnabled, 32, "/csp/sc keeps its authentication")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnableProductBI(.tChanged), "enabling it again succeeds")
    Do $$$AssertEquals(tChanged, 0, "enabling it again changes nothing")
}

Method TestPageApplication()
{
    Do ..CheckApplication("/ocurush", "OcuRush.Api.Page", ..Installed.page)
}

Method TestApiApplication()
{
    Do ..CheckApplication("/ocurush/api", "OcuRush.Api.Game", ..Installed.api)
}

Method TestPlayerRoleHoldsOnlyTheListedResources()
{
    Do $$$AssertEquals(..Installed.roleResources, "%DB_SC:R", "the install gave the player role exactly %DB_SC:R")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).#PLAYERRESOURCES, "%DB_SC:R", "the list is the one parameter")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsurePlayerRole(.tChanged), "ensuring it again succeeds")
    Do $$$AssertEquals(tChanged, 0, "ensuring it again changes nothing")
}

Method TestEnsureApplicationChangesNothingTwice()
{
    Set tSC = ##class(OcuRush.Product.Security).EnsureWebApplication("/ocurush", "OcuRush.Api.Page", .tChanged)
    Do $$$AssertStatusOK(tSC, "ensuring /ocurush again succeeds")
    Do $$$AssertEquals(tChanged, 0, "ensuring /ocurush again changes nothing")
}

Method TestStepsReportUnchanged()
{
    For tStep = "StepEnableBI", "StepWebApps" {
        Set tSC = ..CallText("OcuRush.Install.Installer", tStep, .tText, ##class(OcuRush.Engine.Config).Root(), ##class(OcuRush.Engine.Config).Profile())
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

/// DW-30: a second install repairs a player role that lost its resources, and reports that it did.
Method TestEnsurePlayerRoleRepairsDrift()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).DriftPlayerRole(), "the role lost its resources")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).RoleResources(##class(OcuRush.Product.Security).#PLAYERROLE), "", "the drift is in place")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsurePlayerRole(.tChanged), "ensuring the role succeeds")
    Do $$$AssertEquals(tChanged, 1, "the repair is reported as a change")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).RoleResources(##class(OcuRush.Product.Security).#PLAYERROLE), "%DB_SC:R", "the role holds exactly %DB_SC:R again")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsurePlayerRole(.tChanged), "ensuring the role again succeeds")
    Do $$$AssertEquals(tChanged, 0, "a second ensure changes nothing")
}

/// DW-30: the player role is wrong when it holds other resources or any granted role (a granted role
/// would widen the unauthenticated applications). Read on values, so no role is widened to test it.
Method TestPlayerRoleDiffersOnResourcesOrGrantedRoles()
{
    Set tWanted = ##class(OcuRush.Product.Security).#PLAYERRESOURCES
    Do $$$AssertNotTrue(##class(OcuRush.Product.Security).PlayerRoleDiffers(tWanted, ""), "the role as the install makes it is right")
    Do $$$AssertTrue(##class(OcuRush.Product.Security).PlayerRoleDiffers(tWanted, "%Developer"), "a granted role is drift")
    Do $$$AssertTrue(##class(OcuRush.Product.Security).PlayerRoleDiffers("", ""), "a role without resources is drift")
    Do $$$AssertTrue(##class(OcuRush.Product.Security).PlayerRoleDiffers(tWanted _ ",%Development:U", ""), "another resource is drift")
}

/// DW-30: a second install repairs each property of an application that it sets, one at a time. Each
/// drift only narrows the application (or swaps in the other OcuRush dispatch class).
Method TestEnsureWebApplicationRepairsEachDriftedProperty()
{
    Set tCases = $ListBuild($ListBuild("AutheEnabled", "autheEnabled", 32), $ListBuild("MatchRoles", "matchRoles", ""), $ListBuild("Resource", "resource", "%Development"), $ListBuild("Enabled", "enabled", 0), $ListBuild("DispatchClass", "dispatchClass", "OcuRush.Api.Page"))
    For i = 1:1:$ListLength(tCases) {
        Set tProp = $List($List(tCases, i), 1), tKey = $List($List(tCases, i), 2), tNarrowed = $List($List(tCases, i), 3)
        Do $$$AssertStatusOK(##class(OcuRush.Product.Security).DriftWebApplication("/ocurush/api", tProp), tProp _ " was drifted")
        Do $$$AssertEquals(##class(OcuRush.Product.Security).WebApplication("/ocurush/api").%Get(tKey), tNarrowed, tProp _ " was narrowed to '" _ tNarrowed _ "', never widened")
        Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication("/ocurush/api", "OcuRush.Api.Game", .tChanged), "ensuring /ocurush/api after drifting " _ tProp _ " succeeds")
        Do $$$AssertEquals(tChanged, 1, "the repair of " _ tProp _ " is reported as a change")
        Do ..CheckApplication("/ocurush/api", "OcuRush.Api.Game")
        Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication("/ocurush/api", "OcuRush.Api.Game", .tChanged), "ensuring /ocurush/api again succeeds")
        Do $$$AssertEquals(tChanged, 0, "a second ensure after " _ tProp _ " changes nothing")
    }
}

/// DW-30: a second install turns IRIS BI back on for /csp/sc, and reports that it did.
Method TestEnableProductBIRepairsDrift()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).DriftProductBI(), "IRIS BI was turned off")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).WebApplication("/csp/sc").deepSeeEnabled, 0, "the drift is in place")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnableProductBI(.tChanged), "enabling IRIS BI succeeds")
    Do $$$AssertEquals(tChanged, 1, "the repair is reported as a change")
    Set tApp = ##class(OcuRush.Product.Security).WebApplication("/csp/sc")
    Do $$$AssertEquals(tApp.deepSeeEnabled, 1, "IRIS BI is on for /csp/sc again")
    Do $$$AssertEquals(tApp.autheEnabled, 32, "/csp/sc keeps its authentication")
}

/// The drift methods are test support: they refuse a product application and an unlisted property.
Method TestDriftMethodsRefuseWhatIsNotOurs()
{
    Do $$$AssertStatusNotOK(##class(OcuRush.Product.Security).DriftWebApplication("/csp/sc", "Enabled"), "a product application is refused")
    Do $$$AssertStatusNotOK(##class(OcuRush.Product.Security).DriftWebApplication("/ocurush/api", "NameSpace"), "an unlisted property is refused")
    Do $$$AssertStatusNotOK(##class(OcuRush.Product.Security).DriftWebApplication("/ocurush/api", "DeepSeeEnabled"), "a property whose drift would not narrow the application is refused")
    Set tApp = ##class(OcuRush.Product.Security).WebApplication("/csp/sc")
    Do $$$AssertEquals(tApp.enabled, 1, "/csp/sc is untouched")
    Do $$$AssertEquals(tApp.deepSeeEnabled, 1, "/csp/sc keeps IRIS BI on")
    Do ..CheckApplication("/ocurush/api", "OcuRush.Api.Game")
}

}
