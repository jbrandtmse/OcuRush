/// Tests of the dashboard's viewer (<class>OcuRush.Product.Viewer</class>, <method>OcuRush.Install.Installer.StepViewer</method>; AD-13, owner conditions U-141 and U-142)
/// on an installed instance: only the <b>local</b> profile makes the user <b>ocurushviewer</b> and its role, the <b>demo</b> and <b>test</b> profiles make
/// neither, and the viewer holds exactly the access the install lists and nothing else: its one role, the role's two resources and its one SQL privilege,
/// and it is as the install leaves it after a run that repairs drift. The password is never in what the tests read back. Each test starts and ends with no
/// viewer, because the test profile's install makes none.
Class OcuRush.Test.Viewer Extends OcuRush.Test.ScratchCase
{

/// The name of the viewer's role: IRIS gives a user and a role one name space whatever the case, so the role is not named like the user.
Parameter ROLE = "OcuRushViewerRole";

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The viewer's user and role as the instance's own install left them, read before the first test removes anything: <b>userExists|roleExists</b>.
Property InstalledState As %String;

/// Reads what the instance's own install made, before any test removes it.
Method OnBeforeAllTests() As %Status
{
    Set tState = ##class(OcuRush.Product.Viewer).ViewerState(.tSC)
    If $$$ISERR(tSC) Return tSC
    Set ..InstalledState = tState.userExists _ "|" _ tState.roleExists
    Return $$$OK
}

Method OnBeforeOneTest(testname As %String) As %Status
{
    Return ##class(OcuRush.Product.Viewer).DeleteViewer()
}

/// Removes the viewer and its role again, so that the instance is as the profile's install left it.
Method OnAfterOneTest(testname As %String) As %Status
{
    Set tSC = ##class(OcuRush.Product.Viewer).DeleteViewer()
    Return $$$ADDSC(tSC, ##super(testname))
}

/// Only the <b>local</b> profile makes the viewer: <b>StepViewer</b> for <b>test</b> and for <b>demo</b> prints <b>Viewer: none (profile ...)</b>, succeeds, and leaves
/// neither the user nor the role (U-141), also where an earlier <b>local</b> install made them; for <b>local</b> it prints <b>ready</b> and then <b>unchanged</b>, names the user and
/// the role and never the password, and the two closing lines of a local install name the user and the README and never the password either.
Method TestOnlyTheLocalProfileMakesTheViewer()
{
    Do $$$AssertEquals(##class(OcuRush.Engine.Config).Profile() _ ": " _ ..InstalledState, "test: 0|0", "the instance's own install, of the test profile, made no user and no role")
    Set tRoot = ##class(OcuRush.Engine.Config).Root()
    For tProfile = "test", "demo" {
        Set tSC = ..CallText("OcuRush.Install.Installer", "StepViewer", .tText, tRoot, tProfile)
        Do $$$AssertStatusOK(tSC, "the " _ tProfile _ " profile's step succeeds")
        Do $$$AssertEquals($ZStrip(tText, "<>C"), "Viewer: none (profile " _ tProfile _ ")", "it says there is no viewer")
        Set tState = ##class(OcuRush.Product.Viewer).ViewerState(.tReadSC)
        Do $$$AssertStatusOK(tReadSC, "the read of the viewer's state worked, so the empty state is not a failed read")
        Do $$$AssertEquals(tState.userExists _ "|" _ tState.roleExists, "0|0", "and no user and no role exist after the " _ tProfile _ " profile's step")
    }
    Set tSC = ..CallText("OcuRush.Install.Installer", "StepViewer", .tText, tRoot, "local")
    Do $$$AssertStatusOK(tSC, "the local profile's step succeeds")
    Do $$$AssertEquals($ZStrip(tText, "<>C"), "Viewer: ocurushviewer ready (role " _ ..#ROLE _ ")", "it makes the viewer and names the user and the role")
    Do $$$AssertTrue(tText '[ ##class(OcuRush.Product.Viewer).#VIEWERPASSWORD, "and never prints the password")
    Set tSC = ..CallText("OcuRush.Install.Installer", "StepViewer", .tText, tRoot, "local")
    Do $$$AssertEquals($ZStrip(tText, "<>C"), "Viewer: unchanged (ocurushviewer, role " _ ..#ROLE _ ")", "a second run says unchanged")
    For tProfile = "demo", "test" {
        Do $$$AssertStatusOK(##class(OcuRush.Product.Viewer).EnsureViewer(), "the viewer of a local install is there")
        Do $$$AssertStatusOK(..CallText("OcuRush.Install.Installer", "StepViewer", .tText, tRoot, tProfile), "the " _ tProfile _ " profile's step over it succeeds")
        Set tState = ##class(OcuRush.Product.Viewer).ViewerState(.tReadSC)
        Do $$$AssertStatusOK(tReadSC, "the read of the viewer's state worked")
        Do $$$AssertEquals(tState.userExists _ "|" _ tState.roleExists _ "|" _ tState.privileges.%Size(), "0|0|0", "and leaves no user, no role and no privilege")
    }
    Set tSC = ..CallText("OcuRush.Install.Installer", "ClosingLines", .tText)
    Do $$$AssertTrue((tText [ "sign in as ocurushviewer.") && (tText [ "README.md") && (tText '[ ##class(OcuRush.Product.Viewer).#VIEWERPASSWORD), "the closing lines name the user and the README and not the password: " _ tText)
}

/// <b>EnsureViewer</b> leaves exactly this: the user enabled, with no forced password change, a password and an account that never expire and one role; the role holding exactly
/// <b>%DeepSee_Portal:U</b> and <b>%Ens_Portal:U</b>, no granted role (so no <b>%All</b>, no edit, Analyzer, Architect or admin resource) and exactly the one SQL privilege <b>SELECT</b>
/// on the game table (no write privilege and no table of the product); a second run changes nothing; a run after drift (a second role, a second resource, a table, a column
/// and a schema privilege, the user turned off and its account and password able to expire) puts all of it back and says it changed something; no shipped account changes; and the state read back holds no password.
Method TestTheViewerHoldsOnlyItsAccess()
{
    Set tNames = $ListFromString(##class(OcuRush.Test.ServiceUser).#SHIPPED, ",")
    For i = 1:1:$ListLength(tNames) {
        Set tBefore($List(tNames, i)) = ##class(OcuRush.Product.Security).AccountFingerprint($List(tNames, i))
    }
    Set tSC = ##class(OcuRush.Product.Viewer).EnsureViewer(.tChanged)
    Do $$$AssertStatusOK(tSC, "the viewer is made")
    Do $$$AssertEquals(tChanged, 1, "and the run says it made something")
    Set tWanted = "{""userExists"":true,""enabled"":true,""changePassword"":false,""passwordNeverExpires"":true,""accountNeverExpires"":true,""roles"":""" _ ..#ROLE _ """,""roleExists"":true,""resources"":""%DeepSee_Portal:U,%Ens_Portal:U"",""grantedRoles"":"""",""privileges"":[""TABLE OcuRush_Store.Game SELECT""]}"
    Do $$$AssertEquals(##class(OcuRush.Product.Viewer).ViewerState().%ToJSON(), tWanted, "the viewer holds exactly its one role, the role's two resources and its one privilege")
    Set tSC = ##class(OcuRush.Product.Viewer).EnsureViewer(.tChanged)
    Do $$$AssertStatusOK(tSC, "a second run succeeds")
    Do $$$AssertEquals(tChanged, 0, "and changes nothing")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Viewer).DriftViewer(), "the viewer is drifted")
    Set tDrifted = ##class(OcuRush.Product.Viewer).ViewerState()
    Do $$$AssertEquals(tDrifted.roles _ "|" _ tDrifted.enabled _ "|" _ tDrifted.accountNeverExpires _ "|" _ tDrifted.resources _ "|" _ tDrifted.privileges.%Size(), "OcuRushPlayer," _ ..#ROLE _ "|0|0|%DeepSee_Analyzer:U,%DeepSee_Portal:U,%Ens_Portal:U|4", "the drift gave it a second role, a second resource and three more privileges, let its account expire and turned it off")
    Set tSC = ##class(OcuRush.Product.Viewer).EnsureViewer(.tChanged)
    Do $$$AssertStatusOK(tSC, "the run after the drift succeeds")
    Do $$$AssertEquals(tChanged, 1, "and says it repaired something")
    Do $$$AssertEquals(##class(OcuRush.Product.Viewer).ViewerState().%ToJSON(), tWanted, "the viewer is exactly as wanted again")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).RoleResources(..#ROLE), "%DeepSee_Portal:U,%Ens_Portal:U", "the role's resources, read on their own, are the two")
    Do $$$AssertTrue(##class(OcuRush.Product.Viewer).ViewerState().%ToJSON() '[ ##class(OcuRush.Product.Viewer).#VIEWERPASSWORD, "the state read back holds no password")
    For i = 1:1:$ListLength(tNames) {
        Set tName = $List(tNames, i)
        Do $$$AssertEquals(##class(OcuRush.Product.Security).AccountFingerprint(tName), tBefore(tName), tName _ " is as it was: no shipped account changed")
    }
}

/// The viewer's password is in the class parameter and the README and in nothing the game keeps (U-141): after the viewer is made, what the game's state answers and every
/// global of OcuRush, the configuration, the engine log and the call log among them, hold no part of it
/// (<method>OcuRush.Test.ServiceUser.GlobalsHoldPassword</method>). The same scan finds the password in a global of OcuRush and in an engine log row that a test writes and removes.
Method TestThePasswordIsInNoStateConfigOrLogRow()
{
    Set tPassword = ##class(OcuRush.Product.Viewer).#VIEWERPASSWORD
    Do $$$AssertTrue($Length(tPassword) > 8, "the password is a real value, so that a scan for it can fail")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Viewer).EnsureViewer(), "the viewer is made")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Turn).State(.tReply), "the state is read")
    Do $$$AssertTrue($IsObject(tReply) && (tReply.%ToJSON() '= "") && (tReply.%ToJSON() '[ tPassword), "the state's answer holds no password")
    Set tSearch = "OcuRush.Test.ViewerSearch"
    Do $$$AssertEquals(##class(OcuRush.Test.ServiceUser).GlobalsHoldPassword(tSearch), 0, "no global of OcuRush holds it")
    Set ^OcuRush.Test.Viewer(1) = "a value with " _ tPassword _ " in it"
    Set tFound = ##class(OcuRush.Test.ServiceUser).GlobalsHoldPassword(tSearch)
    Kill ^OcuRush.Test.Viewer
    Do $$$AssertEquals(tFound, 1, "the same scan finds it in a global that holds it")
    Set tRow = ##class(OcuRush.Engine.Log).%New()
    Set tRow.Text = "a row with " _ tPassword _ " in it"
    Do $$$AssertStatusOK(tRow.%Save(), "an engine log row with it is written")
    Set tFound = ##class(OcuRush.Test.ServiceUser).GlobalsHoldPassword(tSearch)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).%DeleteId(tRow.%Id()), "and deleted")
    Do $$$AssertEquals(tFound, 1, "and the scan finds it in an engine log row")
}

/// A failed read is reported: <method>OcuRush.Product.Viewer.ViewerState</method> of <class>OcuRush.Test.ViewerReadDouble</class>, whose application namespace does not exist, returns the error in its
/// status, still returns the object with its defaults, and leaves the session in its own namespace; the class's own read is OK.
Method TestAFailedReadIsReported()
{
    Set tNamespace = $NAMESPACE
    Set tState = ##class(OcuRush.Test.ViewerReadDouble).ViewerState(.tSC)
    Do $$$AssertStatusNotOK(tSC, "a read in a namespace that does not exist fails")
    Do $$$AssertEquals(tState.userExists _ "|" _ tState.roleExists _ "|" _ tState.privileges.%Size(), "0|0|0", "and the object holds the defaults")
    Do $$$AssertEquals($NAMESPACE, tNamespace, "and the session is in its own namespace")
    Set tState = ##class(OcuRush.Product.Viewer).ViewerState(.tOK)
    Do $$$AssertStatusOK(tOK, "the viewer's own read worked")
}

/// A package install makes no viewer (DW-231): with the config's <b>package</b> flag on, <b>StepViewer</b> of the <b>local</b> profile prints <b>Viewer: none (package install; ...)</b>, removes a viewer an earlier
/// install made, and leaves neither user nor role, the read of the state being OK; the closing line of a package install is the one dashboard line that asks for an administrator account of the instance, names no
/// viewer and no password. The flag is put back after the test.
Method TestAPackageInstallMakesNoViewer()
{
    Set tRoot = ##class(OcuRush.Engine.Config).Root(), tPackage = ##class(OcuRush.Engine.Config).Package(), tFault = ""
    Try {
        Do $$$AssertStatusOK(##class(OcuRush.Product.Viewer).EnsureViewer(), "a viewer is there, as an earlier install of the instance would have left it")
        Do ##class(OcuRush.Engine.Config).StoreInstance(##class(OcuRush.Engine.Config).WebPort(), 1)
        Set tSC = ..CallText("OcuRush.Install.Installer", "StepViewer", .tText, tRoot, "local")
        Do $$$AssertStatusOK(tSC, "the local profile's step of a package install succeeds")
        Do $$$AssertEquals($ZStrip(tText, "<>C"), "Viewer: none (package install; sign in to the dashboard with an administrator account of the instance)", "it says there is no viewer")
        Set tState = ##class(OcuRush.Product.Viewer).ViewerState(.tReadSC)
        Do $$$AssertStatusOK(tReadSC, "the read of the viewer's state worked")
        Do $$$AssertEquals(tState.userExists _ "|" _ tState.roleExists _ "|" _ tState.privileges.%Size(), "0|0|0", "and the earlier viewer, its role and its privilege are gone")
        Set tSC = ..CallText("OcuRush.Install.Installer", "ClosingLines", .tText)
        Do $$$AssertStatusOK(tSC, "the closing lines are written")
        Do $$$AssertEquals($ZStrip(tText, "<>C"), "Dashboard: open " _ ##class(OcuRush.BI.Dashboard).#LINK _ " on this instance's web port and sign in with an administrator account of the instance.", "one dashboard line asks for an administrator account of the instance")
        Do $$$AssertTrue((tText '[ ##class(OcuRush.Product.Viewer).#VIEWER) && (tText '[ ##class(OcuRush.Product.Viewer).#VIEWERPASSWORD), "it names no viewer and no password")
    } Catch ex {
        Set tFault = ex.DisplayString()
    }
    Do ##class(OcuRush.Engine.Config).StoreInstance(##class(OcuRush.Engine.Config).WebPort(), tPackage)
    Do $$$AssertEquals(tFault, "", "the test ran to its end")
}

}
