/// Tests of OcuRush's security setup on an installed instance: IRIS BI for /csp/sc, the role
/// OcuRushPlayer, the web applications /ocurush and /ocurush/api, the engine's role, privileged routine application and SQL
/// privileges (AD-13), the page path guard, and the
/// steps that make them reporting <b>unchanged</b> on a second run, and the repair of drift (a role
/// stripped of its resources, a changed application, IRIS BI turned off, the engine's access widened or switched off) by a second install. The drift
/// methods narrow the setup, except <method>OcuRush.Product.Security.DriftEngineAccess</method>, which also gives the engine's role one
/// more resource and a granted role; its test repairs them and <method>OnAfterOneTest</method> runs the install's step again. Every product call goes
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
/// every repair is tried, and the statuses are returned together. After a test whose name holds <b>Repairs</b> it runs the
/// installer's step again as well, so that the engine's access is as the install leaves it.
Method OnAfterOneTest(testname As %String) As %Status
{
    Set tSC = ##class(OcuRush.Product.Security).EnableProductBI()
    Set tSC = $$$ADDSC(tSC, ##class(OcuRush.Product.Security).EnsurePlayerRole())
    Set tSC = $$$ADDSC(tSC, ##class(OcuRush.Product.Security).EnsureWebApplication("/ocurush", "OcuRush.Api.Page"))
    Set tSC = $$$ADDSC(tSC, ##class(OcuRush.Product.Security).EnsureWebApplication("/ocurush/api", "OcuRush.Api.Game"))
    If testname [ "Repairs" {
        Set tSC = $$$ADDSC(tSC, ..CallText("OcuRush.Install.Installer", "StepWebApps", .tText, ##class(OcuRush.Engine.Config).Root(), ##class(OcuRush.Engine.Config).Profile()))
    }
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
    Do $$$AssertEquals(##class(OcuRush.Product.Security).RolePrivileges(##class(OcuRush.Product.Security).#PLAYERROLE).%ToJSON(), "[]", "the player role holds no SQL privilege")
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

/// The SQL privileges of the engine role that the tests expect, as <b>TYPE NAME PRIVILEGE</b> texts: <b>all</b>, sorted, and
/// <b>revoked</b>, the one that the drift removes. Kept as data so that these texts, which name tables, are not literals of a test method.
XData Privileges [ MimeType = application/json ]
{
    {
      "all": [
        "SCHEMA OCURUSH_STORE DELETE",
        "SCHEMA OCURUSH_STORE INSERT",
        "SCHEMA OCURUSH_STORE SELECT",
        "SCHEMA OCURUSH_STORE UPDATE",
        "TABLE %DeepSee_CubeManager.CubeEvent SELECT",
        "TABLE %Dictionary.CompiledClass SELECT",
        "TABLE Ens.BusinessProcess SELECT",
        "TABLE Ens.MessageHeader SELECT",
        "TABLE EnsLib_Workflow.TaskResponse SELECT",
        "TABLE EnsLib_Workflow.Worklist SELECT",
        "TABLE SC_Core_Data_Internal.IssueAnalysis SELECT",
        "TABLE SC_Data.Issue SELECT",
        "TABLE SC_Data.ProductInventory INSERT",
        "TABLE SC_Data.ProductInventory.quantity SELECT",
        "TABLE SC_Data.ProductInventory.quantity UPDATE",
        "TABLE SC_Data.ProductInventory.uid SELECT",
        "TABLE SC_Data.RushEvent INSERT",
        "TABLE SC_Data.RushLedger INSERT",
        "TABLE SC_Data.SupplyShipment.actualTimeOfArrival UPDATE",
        "TABLE SC_Data.SupplyShipment.status SELECT",
        "TABLE SC_Data.SupplyShipment.status UPDATE",
        "TABLE SC_Data.SupplyShipment.uid SELECT",
        "TABLE SC_Data.SupplyShipment.updatedEta SELECT",
        "TABLE SC_Data.SupplyShipment.updatedEta UPDATE"
      ],
      "revoked": "TABLE SC_Data.RushEvent INSERT"
    }
}

/// The XData block <b>Privileges</b> as a dynamic object.
ClassMethod Privileges() As %DynamicObject
{
    Set tXData = ##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||Privileges")
    Return {}.%FromJSON(tXData.Data)
}

/// AD-13: the engine's role holds exactly <b>%DB_SC:RW</b> and <b>%Ens_Queues:W</b> and no granted role, so no credential-store access; its application is
/// type 4, enabled, with no resource, matches only that role and lists only <b>OcuRush.Engine.Turn</b>; in the namespace SC the role holds
/// exactly the SQL privileges of the list and no others; the player role keeps exactly <b>%DB_SC:R</b>; and a second ensure changes nothing.
Method TestTheEngineRoleHoldsOnlyItsListedAccess()
{
    Set tState = ##class(OcuRush.Product.Security).EngineAccessState()
    Do $$$AssertEquals(tState.roleExists, 1, "the role exists")
    Do $$$AssertEquals(tState.resources, "%DB_SC:RW,%Ens_Queues:W", "it holds exactly %DB_SC:RW and %Ens_Queues:W")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).#ENGINERESOURCES, "%DB_SC:RW,%Ens_Queues:W", "and the list is the one parameter")
    Do $$$AssertEquals(tState.grantedRoles, "", "it holds no granted role")
    Do $$$AssertTrue((tState.resources '[ "SCSECONDARY") && (tState.resources '[ "Ens_Credentials"), "so it has no credential-store access")
    Do $$$AssertEquals(tState.appExists, 1, "the application exists")
    Do $$$AssertEquals(tState.appType, 4, "it is a privileged routine application")
    Do $$$AssertEquals(tState.appEnabled, 1, "it is enabled")
    Do $$$AssertEquals(tState.appResource, "", "it has no resource")
    Do $$$AssertEquals(tState.appMatchRoles, ":OcuRushEngine", "it matches exactly the engine role")
    Do $$$AssertEquals(tState.appRoutines, "OcuRush.Engine.Turn:SC:1", "it lists OcuRush.Engine.Turn only")
    Set tWanted = ..Privileges().all.%ToJSON()
    Do $$$AssertEquals(tState.privileges.%ToJSON(), tWanted, "it holds exactly the listed SQL privileges")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).RoleResources(##class(OcuRush.Product.Security).#PLAYERROLE), "%DB_SC:R", "the player role still holds exactly %DB_SC:R")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureEngineAccess(.tChanged), "ensuring the access again succeeds")
    Do $$$AssertEquals(tChanged, 0, "ensuring it again changes nothing")
}

/// A second install repairs the engine's access that was widened (a second resource, a granted role), switched off (the
/// application disabled, its routine list empty) and cut (a revoked SQL privilege), reports that it did, and then reports no change.
Method TestEnsureEngineAccessRepairsDrift()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).DriftEngineAccess(), "the engine's access was drifted")
    Set tState = ##class(OcuRush.Product.Security).EngineAccessState()
    Do $$$AssertNotTrue((tState.resources = "%DB_SC:RW,%Ens_Queues:W") && (tState.grantedRoles = "") && tState.appEnabled && (tState.appRoutines '= ""), "the drift is in place: " _ tState.%ToJSON())
    Do $$$AssertNotTrue(tState.privileges.%ToJSON() [ ..Privileges().revoked, "the INSERT on the event table is revoked")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureEngineAccess(.tChanged), "ensuring the access succeeds")
    Do $$$AssertEquals(tChanged, 1, "the repair is reported as a change")
    Set tState = ##class(OcuRush.Product.Security).EngineAccessState()
    Do $$$AssertEquals(tState.resources, "%DB_SC:RW,%Ens_Queues:W", "the role holds exactly %DB_SC:RW and %Ens_Queues:W again")
    Do $$$AssertEquals(tState.grantedRoles, "", "and no granted role")
    Do $$$AssertEquals(tState.appEnabled, 1, "the application is enabled again")
    Do $$$AssertEquals(tState.appRoutines, "OcuRush.Engine.Turn:SC:1", "and lists OcuRush.Engine.Turn again")
    Do $$$AssertTrue(tState.privileges.%ToJSON() [ ..Privileges().revoked, "and holds the INSERT on the event table again")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureEngineAccess(.tChanged), "ensuring the access again succeeds")
    Do $$$AssertEquals(tChanged, 0, "a second ensure changes nothing")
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

/// A .json file of web/ is answered as application/json in UTF-8 (a JSON module needs that type), with its text.
Method TestServeAnswersAJsonFileAsJson()
{
    New %response
    Set %response = ##class(%CSP.Response).%New()
    Set tSC = ..CallText("OcuRush.Api.Page", "Serve", .tText, "art/catalog.json")
    Do $$$AssertStatusOK(tSC, "Serve returns")
    Do $$$AssertEquals(+%response.Status, 200, "the catalog is answered")
    Do $$$AssertEquals(%response.ContentType, "application/json", "as application/json")
    Do $$$AssertEquals($ZConvert(%response.CharSet, "L"), "utf-8", "in UTF-8")
    Do $$$AssertEquals($Extract($ZStrip(tText, "<W"), 1), "[", "and sends the catalog's JSON text")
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
