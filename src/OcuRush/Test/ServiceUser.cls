/// Tests of the service user on an installed instance: <method>OcuRush.Install.Installer.StepServiceUser</method>
/// leaves <b>ocurushsvc</b> with the stated flags and exactly the three product API roles and the KPI listing role, and its credential
/// holding the user name, a second run rotates the password and still signs in, no shipped account changes,
/// the password appears nowhere (the step's output, the globals of OcuRush, the call log), and the credential
/// read works for an unauthenticated request set up like OcuRush's own without that request's roles changing.
/// The checks print only whether the password was found. The probe web application a test makes is deleted
/// after the test, and the call log rows a test made are removed after it.
Class OcuRush.Test.ServiceUser Extends OcuRush.Test.ScratchCase
{

/// The name of the probe web application the credential-read test makes.
Parameter PROBEAPP = "/ocurush-test-probe";

/// The accounts the product image ships; the step must not touch any of them.
Parameter SHIPPED = "Admin,CSPSystem,IAM,SuperUser,UnknownUser,_Ensemble,_PUBLIC,_SYSTEM,irisowner";

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

Method OnBeforeOneTest(testname As %String) As %Status
{
    Do ..MarkCallLog()
    Return $$$OK
}

/// Deletes the probe application; after a test that drifts the service user or its elevation role and
/// application, runs the install step so they are as the install leaves them whatever the test did; then
/// removes the call log rows and scratch folders.
Method OnAfterOneTest(testname As %String) As %Status
{
    Set tSC = ##class(OcuRush.Product.Security).DeleteTestApplication(..#PROBEAPP)
    If (testname [ "Repairs") || (testname [ "Seal") || (testname [ "FailedCredentialWrite") Set tSC = $$$ADDSC(tSC, ..RunStep(.tText))
    Return $$$ADDSC(tSC, ##super(testname))
}

/// Runs the install step once with the device on a file; <var>text</var> returns what it wrote.
Method RunStep(Output text As %String) As %Status
{
    Return ..CallText("OcuRush.Install.Installer", "StepServiceUser", .text, ##class(OcuRush.Engine.Config).Root(), ##class(OcuRush.Engine.Config).Profile())
}

/// Checks the service user and its credential against the stated state.
Method CheckServiceUser(state As %DynamicObject)
{
    Do $$$AssertTrue(state.exists, "the service user exists")
    Do $$$AssertTrue(state.enabled, "the service user is enabled")
    Do $$$AssertNotTrue(state.changePassword, "the service user is not forced to change its password")
    Do $$$AssertTrue(state.passwordNeverExpires, "its password never expires")
    Do $$$AssertTrue(state.accountNeverExpires, "its account never expires")
    Do $$$AssertEquals(state.roles, "OcuRushKpiRead,SC_SC_API_Analytics,SC_SC_API_CRUD,SC_SC_API_Datamodel_Admin", "it holds exactly the three product API roles and the KPI listing role")
    Do $$$AssertEquals(##class(OcuRush.Product.ServiceUser).#SERVICEROLES, "SC_SC_API_Analytics,SC_SC_API_CRUD,SC_SC_API_Datamodel_Admin,OcuRushKpiRead", "the role list is the gateway's one parameter")
    Do $$$AssertTrue(state.credentialExists, "the credential exists")
    Do $$$AssertEquals(state.credentialUser, "ocurushsvc", "the credential holds the user name")
}

Method TestInstallLeftTheServiceUser()
{
    Do ..CheckServiceUser(##class(OcuRush.Product.ServiceUser).ServiceUserState())
}

Method TestStepRunsTwiceAndTheUserStillSignsIn()
{
    Set tDigest = ##class(OcuRush.Product.ServiceUser).ServiceUserState().passwordDigest
    For tRun = 1, 2 {
        Set tSC = ..RunStep(.tText)
        Do $$$AssertStatusOK(tSC, "run " _ tRun _ " succeeds")
        Do $$$AssertTrue(tText [ "Service user: ocurushsvc ready (roles SC_SC_API_Analytics,SC_SC_API_CRUD,SC_SC_API_Datamodel_Admin,OcuRushKpiRead)", "run " _ tRun _ " says the user is ready: " _ tText)
        Do ..CheckServiceUser(##class(OcuRush.Product.ServiceUser).ServiceUserState())
        Set tSC = ##class(OcuRush.Product.Gateway).Rest("GET", "/api/SC/scmodel/v1/objects", , .tReply)
        Do $$$AssertStatusOK(tSC, "after run " _ tRun _ " the gateway signs in")
        Set tNext = ##class(OcuRush.Product.ServiceUser).ServiceUserState().passwordDigest
        Do $$$AssertTrue((tNext '= "") && (tNext '= tDigest), "run " _ tRun _ " gave the credential a new password")
        Set tDigest = tNext
    }
}

/// When the write of the credential fails, <b>EnsureServiceUser</b> returns that error and the user and the credential still hold the same working password: the credential's
/// digest is what it was and the old password still signs in (the control is a run that works: it gives a new digest, and that password signs in).
Method TestAFailedCredentialWriteKeepsThePairOnItsOldWorkingPassword()
{
    Set tBefore = ##class(OcuRush.Product.ServiceUser).ServiceUserState().passwordDigest
    Do $$$AssertEquals(##class(OcuRush.Product.ServiceUser).SignIn(##class(OcuRush.Product.ServiceUser).StoredPassword()), 200, "before: the stored password signs in")
    Set tSC = ##class(OcuRush.Test.ServiceUserFailDouble).EnsureServiceUser()
    Do $$$AssertStatusNotOK(tSC, "the run returns the error")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ ##class(OcuRush.Test.ServiceUserFailDouble).#FAILURE, "and it is the credential write's own")
    Do $$$AssertEquals(##class(OcuRush.Product.ServiceUser).ServiceUserState().passwordDigest, tBefore, "the credential still holds the old password")
    Do $$$AssertEquals(##class(OcuRush.Product.ServiceUser).SignIn(##class(OcuRush.Product.ServiceUser).StoredPassword()), 200, "and the user still signs in with it")
    Do $$$AssertStatusOK(##class(OcuRush.Product.ServiceUser).EnsureServiceUser(), "control: a run whose writes work")
    Set tAfter = ##class(OcuRush.Product.ServiceUser).ServiceUserState().passwordDigest
    Do $$$AssertTrue((tAfter '= "") && (tAfter '= tBefore), "gives the pair a new password")
    Do $$$AssertEquals(##class(OcuRush.Product.ServiceUser).SignIn(##class(OcuRush.Product.ServiceUser).StoredPassword()), 200, "which signs in")
}

/// <b>Seal</b> leaves the user and no credential: the credential is gone, the gateway cannot read one, the user still exists with its roles, and the password the pair held before does not
/// sign in. A run of the step puts the pair back after the test.
Method TestSealLeavesNoPasswordThatSignsIn()
{
    Set tOld = ##class(OcuRush.Product.ServiceUser).StoredPassword()
    Do $$$AssertEquals(##class(OcuRush.Product.ServiceUser).SignIn(tOld), 200, "before: the stored password signs in")
    Do $$$AssertStatusOK(##class(OcuRush.Product.ServiceUser).Seal(), "the seal runs")
    Set tState = ##class(OcuRush.Product.ServiceUser).ServiceUserState()
    Do $$$AssertNotTrue(tState.credentialExists, "the credential is gone")
    Do $$$AssertTrue(tState.exists && tState.enabled, "the user still exists and is enabled")
    Do $$$AssertEquals(tState.roles, "OcuRushKpiRead,SC_SC_API_Analytics,SC_SC_API_CRUD,SC_SC_API_Datamodel_Admin", "with its roles")
    Do $$$AssertEquals(##class(OcuRush.Product.ServiceUser).SignIn(tOld), 401, "the password it held does not sign in")
    Do $$$AssertStatusNotOK(##class(OcuRush.Product.Gateway).Rest("GET", "/api/SC/scmodel/v1/objects", , .tReply), "and the gateway has no credential to sign in with")
}

/// After the listing access is granted for the event cube and the humidity cube, the KPI listing role holds no resource and no granted role, and exactly two SQL
/// privileges in the product's namespace: <b>SELECT</b> on the listing table of each of the two cubes, as a sorted list. It holds no write on either
/// table and no <b>SELECT</b> on a product table.
Method TestTheKpiRoleHoldsOnlyTheListingRead()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureKpiListingAccess("OcuRushEventCube"), "the event cube's listing access is granted")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureKpiListingAccess("OcuRushHumidityCube"), "the humidity cube's listing access is granted")
    Set tState = ##class(OcuRush.Product.Security).KpiRoleState()
    Set tHumidity = ##class(OcuRush.Product.Security).KpiRoleState("OcuRushHumidityCube")
    Do $$$AssertTrue(tState.exists, "the role exists")
    Do $$$AssertEquals(tState.resources, "", "it holds no resource")
    Do $$$AssertEquals(tState.grantedRoles, "", "it holds no granted role")
    Do $$$AssertEquals(tState.listingSelect, 1, "it can SELECT from the event cube's listing table")
    Do $$$AssertEquals(tState.listingWrite, 0, "it cannot INSERT into it")
    Do $$$AssertEquals(tHumidity.listingSelect, 1, "it can SELECT from the humidity cube's listing table")
    Do $$$AssertEquals(tHumidity.listingWrite, 0, "it cannot INSERT into it")
    Do $$$AssertEquals(tState.productSelect, 0, "it cannot read SC_Data.ProductInventory by SQL")
    Set tSorted = "", tList = $ListFromString(tState.privileges, ",")
    For i = 1:1:$ListLength(tList) {
        Set tSort($List(tList, i)) = ""
    }
    Set tKey = ""
    For {
        Set tKey = $Order(tSort(tKey))
        Quit:tKey=""
        Set tSorted = tSorted _ $Select(tSorted = "": "", 1: ",") _ tKey
    }
    Do $$$AssertEquals(tSorted, "TABLE OcuRush_BI_Late_EventCube.Listing SELECT,TABLE OcuRush_BI_Late_HumidityCube.Listing SELECT", "its two SQL privileges are SELECT on the event and the humidity listing tables: " _ tSorted)
}

Method TestStepRepairsADriftedServiceUser()
{
    Do $$$AssertStatusOK(..RunStep(.tText), "the user is in its stated state first")
    Do $$$AssertStatusOK(##class(OcuRush.Product.ServiceUser).DriftServiceUser(), "the user is drifted")
    Set tState = ##class(OcuRush.Product.ServiceUser).ServiceUserState()
    Do $$$AssertNotTrue(tState.enabled, "drift: the user is off")
    Do $$$AssertTrue(tState.changePassword, "drift: a password change is forced")
    Do $$$AssertNotTrue(tState.passwordNeverExpires, "drift: the password can expire")
    Do $$$AssertTrue(tState.roles [ "SC_SC_Developer", "drift: the user holds a role it must not hold: " _ tState.roles)
    Do $$$AssertStatusOK(..RunStep(.tText), "the step repairs it")
    Do ..CheckServiceUser(##class(OcuRush.Product.ServiceUser).ServiceUserState())
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("GET", "/api/SC/scmodel/v1/objects", , .tReply), "the gateway signs in after the repair")
}

Method TestStepRepairsDriftedCredentialAccess()
{
    Set tWant = ##class(OcuRush.Product.ServiceUser).CredentialAccessState()
    Do ..CheckCredentialAccess(tWant)
    Do $$$AssertStatusOK(##class(OcuRush.Product.ServiceUser).DriftCredentialAccess(), "the elevation role and application are drifted")
    Set tState = ##class(OcuRush.Product.ServiceUser).CredentialAccessState()
    Do $$$AssertTrue(tState.resources '= tWant.resources, "drift: the role holds more resources: " _ tState.resources)
    Do $$$AssertTrue(tState.grantedRoles '= "", "drift: the role holds a granted role: " _ tState.grantedRoles)
    Do $$$AssertNotTrue(tState.appEnabled, "drift: the application is off")
    Do $$$AssertEquals(tState.appRoutines, "", "drift: the application lists no routine")
    Do $$$AssertStatusOK(..RunStep(.tText), "the step repairs them")
    Do ..CheckCredentialAccess(##class(OcuRush.Product.ServiceUser).CredentialAccessState())
}

/// The elevation role holds exactly the credential database read and no granted role; its application is a
/// privileged routine application that lists only the gateway's class and gives only that role.
Method CheckCredentialAccess(state As %DynamicObject)
{
    Do $$$AssertTrue(state.roleExists, "the elevation role exists")
    Do $$$AssertEquals(state.resources, "%DB_SCSECONDARY:R", "it holds exactly the read on the credential database")
    Do $$$AssertEquals(state.grantedRoles, "", "it holds no granted role")
    Do $$$AssertTrue(state.appExists, "the privileged routine application exists")
    Do $$$AssertEquals(state.appType, 4, "it is a privileged routine application")
    Do $$$AssertTrue(state.appEnabled, "it is enabled")
    Do $$$AssertEquals(state.appResource, "", "it needs no resource to use")
    Do $$$AssertEquals(state.appMatchRoles, ":" _ ##class(OcuRush.Product.Gateway).#CREDENTIALROLE, "it gives that role and no other")
    Do $$$AssertTrue($Piece(state.appRoutines, ":", 1) = "OcuRush.Product.Gateway", "it lists the gateway: " _ state.appRoutines)
    Do $$$AssertEquals($Length(state.appRoutines, ","), 1, "and only the gateway: " _ state.appRoutines)
}

Method TestNoShippedAccountChanges()
{
    Set tNames = $ListFromString(..#SHIPPED, ",")
    For i = 1:1:$ListLength(tNames) {
        Set tName = $List(tNames, i)
        Set tBefore(tName) = ##class(OcuRush.Product.Security).AccountFingerprint(tName)
        Do $$$AssertNotEquals(tBefore(tName), "unreadable", tName _ " could be read before")
        Do $$$AssertNotEquals(tBefore(tName), "absent", tName _ " is an account the image ships")
    }
    Do $$$AssertStatusOK(..RunStep(.tText), "the step succeeds")
    For i = 1:1:$ListLength(tNames) {
        Set tName = $List(tNames, i)
        Set tAfter = ##class(OcuRush.Product.Security).AccountFingerprint(tName)
        Do $$$AssertNotEquals(tAfter, "unreadable", tName _ " could be read after")
        Set tChanged = ""
        For j = 1:1:$Length(tAfter, ";") {
            If $Piece(tAfter, ";", j) '= $Piece(tBefore(tName), ";", j) Set tChanged = tChanged _ $Piece($Piece(tAfter, ";", j), "=", 1) _ " "
        }
        Do $$$AssertEquals($Length(tAfter, ";") = $Length(tBefore(tName), ";"), 1, tName _ " keeps the same properties")
        Do $$$AssertEquals(tChanged, "", tName _ " changed in: " _ tChanged)
    }
    Do $$$AssertTrue($Length(tBefore("_SYSTEM"), ";") > 10, "the fingerprint of a shipped account holds its properties")
}

/// The text of every node of every global whose name starts with <var>prefix</var> (<b>^OcuRush.</b> by default, the engine log's globals
/// among them; <b>^ERRORS</b> is the system's error log; the global whose name is <var>prefix</var> itself is one of them), name, subscripts
/// and value, checked in blocks by the <b>SecretIn</b> of
/// <var>searcher</var> (the gateway; tests pass a double): 1, 0 or -1 as it answers.
ClassMethod GlobalsHoldPassword(searcher As %String = "OcuRush.Product.Gateway", prefix As %String = "^OcuRush.") As %Integer
{
    Set tFound = 0, tBuffer = ""
    Set tName = $Extract(prefix, 1, *-1)
    For {
        Set tName = $Order(^$GLOBAL(tName))
        If tName = "" Quit
        If $Extract(tName, 1, $Length(prefix)) '= prefix {
            If tName ]] prefix Quit
            Continue
        }
        Set tRef = tName
        If $Data(@tRef) # 2 {
            Set tValue = @tRef
            Set tBuffer = tBuffer _ tRef _ "=" _ tValue _ $Char(10)
        }
        For {
            Set tRef = $Query(@tRef)
            Quit:tRef=""
            Set tValue = @tRef
            Set tBuffer = tBuffer _ tRef _ "=" _ tValue _ $Char(10)
            If $Length(tBuffer) > 500000 {
                Set tFound = ..Worst(tFound, $ClassMethod(searcher, "SecretIn", tBuffer))
                Set tBuffer = ""
            }
        }
    }
    Return ..Worst(tFound, $ClassMethod(searcher, "SecretIn", tBuffer))
}

/// The text of every call log row, checked in blocks by the <b>SecretIn</b> of <var>searcher</var> (the gateway;
/// tests pass a double): 1, 0 or -1 as it answers.
Method CallLogHoldsPassword(searcher As %String = "OcuRush.Product.Gateway") As %Integer
{
    Set tFound = 0, tBuffer = ""
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID FROM OcuRush_Store.CallLog")
    While tRS.%Next() {
        Set tRow = ##class(OcuRush.Store.CallLog).%OpenId(tRS.%GetData(1))
        Set tBuffer = tBuffer _ tRow.Method _ "|" _ tRow.Path _ "|" _ tRow.Status _ "|" _ tRow.EventUid _ "|" _ tRow.At _ $Char(10)
        If $Length(tBuffer) > 500000 {
            Set tFound = ..Worst(tFound, $ClassMethod(searcher, "SecretIn", tBuffer))
            Set tBuffer = ""
        }
    }
    Return ..Worst(tFound, $ClassMethod(searcher, "SecretIn", tBuffer))
}

/// The combined result of two <method>OcuRush.Product.Gateway.SecretIn</method> answers: 1 when either found the
/// password, else -1 when either could not search, else 0.
ClassMethod Worst(a As %Integer, b As %Integer) As %Integer
{
    If (a = 1) || (b = 1) Return 1
    If (a = -1) || (b = -1) Return -1
    Return 0
}

/// The words for a <method>OcuRush.Product.Gateway.SecretIn</method> answer: found, not found or not checked.
ClassMethod Verdict(answer As %Integer) As %String
{
    Return $Select(answer = 1: "found", answer = 0: "not found", 1: "not checked")
}

/// Reads the file <var>path</var> in blocks of <var>blockSize</var> characters and returns 1 when the service
/// credential's password occurs in it, 0 when not, and -1 when nothing could be searched (no such file, an
/// empty file or an unreadable credential). Each block starts with the last 40 characters of the block before
/// it, so a password that straddles a block boundary is found. <var>searcher</var> names the class whose
/// <b>SecretIn</b> does the search (the gateway); tests pass a double. The install test calls it on the Docker
/// build log with the first argument only. Prints nothing.
ClassMethod LogHoldsPassword(path As %String, blockSize As %Integer = 500000, searcher As %String = "OcuRush.Product.Gateway") As %Integer
{
    Set tStream = ##class(%Stream.FileCharacter).%New()
    Set tSC = tStream.LinkToFile(path)
    If $$$ISERR(tSC) || (tStream.Size = 0) Return -1
    Set tFound = 0, tCarry = ""
    While 'tStream.AtEnd {
        Set tBlock = tCarry _ tStream.Read(blockSize)
        Set tFound = ..Worst(tFound, $ClassMethod(searcher, "SecretIn", tBlock))
        Set tCarry = $Extract(tBlock, *-39, *)
    }
    Return tFound
}

Method TestThePasswordIsNeverShown()
{
    Set tSC = ..RunStep(.tText)
    Do $$$AssertStatusOK(tSC, "the step succeeds")
    Set tSC = ##class(OcuRush.Product.Gateway).Rest("GET", "/api/SC/scmodel/v1/objects", , .tReply, {"eventUid": "OCRTEST-secret"})
    Do $$$AssertStatusOK(tSC, "the credential can be read and used, so a search for its password means something")
    Set tFound = ##class(OcuRush.Product.Gateway).SecretIn(tText)
    Do $$$AssertEquals(tFound, 0, "the password is not in the step's output: " _ ..Verdict(tFound))
    Set tFound = ..GlobalsHoldPassword()
    Do $$$AssertEquals(tFound, 0, "the password is not in a global of OcuRush: " _ ..Verdict(tFound))
    Set tFound = ..CallLogHoldsPassword()
    Do $$$AssertEquals(tFound, 0, "the password is not in a call log row: " _ ..Verdict(tFound))
    Set tSC = ##class(OcuRush.Product.Gateway).Rest("GET", "/api/SC/scdata/v1/issues/OCRTEST-NOSUCH")
    Do $$$AssertStatusNotOK(tSC, "a product error is returned")
    Set tFound = ##class(OcuRush.Product.Gateway).SecretIn($System.Status.GetErrorText(tSC))
    Do $$$AssertEquals(tFound, 0, "the password is not in an error status: " _ ..Verdict(tFound))
    Do $$$AssertEquals(##class(OcuRush.Product.Gateway).SecretIn("a text that holds no password"), 0, "a search of a text without it says not found")
}

/// The search finds the password where it is and says it did not search when it cannot: the control that makes
/// a 0 from <method>LogHoldsPassword</method> mean something.
Method TestTheSearchCanFindAndCanRefuse()
{
    Do $$$AssertTrue(##class(OcuRush.Product.Gateway).SearchControl(), "the search finds the password in a text that holds it and not in one that holds part of it")
    Set tDir = ..NewDir()
    Set tFile = tDir _ "build.log"
    Set tStream = ##class(%Stream.FileCharacter).%New()
    Do tStream.LinkToFile(tFile)
    Do tStream.WriteLine("Install: done")
    Do $$$AssertStatusOK(tStream.%Save(), "the file is written")
    Kill tStream
    Do $$$AssertEquals(..LogHoldsPassword(tFile), 0, "a log without the password says 0")
    Set tStream = ##class(%Stream.FileCharacter).%New()
    Do tStream.LinkToFile(tDir _ "empty.log")
    Do $$$AssertStatusOK(tStream.%Save(), "an empty file is written")
    Kill tStream
    Do $$$AssertEquals(..LogHoldsPassword(tDir _ "empty.log"), -1, "an empty file is not checked")
    Do $$$AssertEquals(..LogHoldsPassword(tDir _ "missing.log"), -1, "a file that is not there is not checked")
}

Method TestTheCredentialRoleHoldsOnlyTheCredentialStoreRead()
{
    Do ..CheckCredentialAccess(##class(OcuRush.Product.ServiceUser).CredentialAccessState())
    Do $$$AssertEquals(##class(OcuRush.Product.Security).RoleResources(##class(OcuRush.Product.Security).#PLAYERROLE), ##class(OcuRush.Product.Security).#PLAYERRESOURCES, "the player role holds exactly its listed resources")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).#PLAYERRESOURCES, "%DB_SC:R", "and that list has no credential access")
}

/// AD-13: a request to a web application set up exactly like /ocurush/api reads the credential for that
/// read only: it holds the player role and not the elevation role before, its roles are the same after, and
/// it cannot read the credential database after.
Method TestUnauthenticatedRequestReadsTheCredentialForOneRead()
{
    Set tSC = ##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged)
    Do $$$AssertStatusOK(tSC, "the probe application is made like /ocurush/api")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).WebApplication(..#PROBEAPP).autheEnabled, 64, "it is unauthenticated")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).WebApplication(..#PROBEAPP).matchRoles, ":" _ ##class(OcuRush.Product.Security).#PLAYERROLE, "it matches exactly the player role")
    Set tAnswer = ..ProbeAnswer("/credential")
    Do $$$AssertTrue(tAnswer.read, "the credential was read: " _ tAnswer.status)
    Do $$$AssertTrue((","_tAnswer.rolesBefore_",") [ ",OcuRushPlayer,", "the request held the player role: " _ tAnswer.rolesBefore)
    Do $$$AssertNotTrue((","_tAnswer.rolesBefore_",") [ (","_##class(OcuRush.Product.Gateway).#CREDENTIALROLE_","), "and not the elevation role: " _ tAnswer.rolesBefore)
    Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "its roles after the read are the roles before")
    Do $$$AssertEquals(tAnswer.canReadAfter, 0, "it cannot read the credential database after the read")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).RoleResources(##class(OcuRush.Product.Security).#PLAYERROLE), ##class(OcuRush.Product.Security).#PLAYERRESOURCES, "the player role still holds exactly its listed resources")
}

/// AD-13 (U-9): a request to a web application set up exactly like /ocurush/api, which reaches the credential without the privileged
/// routine (<method>OcuRush.Product.Security.UnprivilegedCredentialRead</method>), reads no password, and its roles are the same after as before.
Method TestAPlayerRequestCannotReadTheCredentialWithoutThePrivilegedRoutine()
{
    Set tSC = ##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged)
    Do $$$AssertStatusOK(tSC, "the probe application is made like /ocurush/api")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).WebApplication(..#PROBEAPP).autheEnabled, 64, "it is unauthenticated")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).WebApplication(..#PROBEAPP).matchRoles, ":" _ ##class(OcuRush.Product.Security).#PLAYERROLE, "it matches exactly the player role")
    Set tControl = ##class(OcuRush.Product.Security).UnprivilegedCredentialRead()
    Do $$$AssertEquals(tControl.read, 1, "control: a process that may read the credential database reads the password this way, so a 0 below means something: " _ tControl.error)
    Set tAnswer = ..ProbeAnswer("/credential/unprivileged")
    Do $$$AssertEquals(tAnswer.read, 0, "the player request read no password: " _ tAnswer.error)
    Do $$$AssertTrue((","_tAnswer.rolesBefore_",") [ ",OcuRushPlayer,", "it held the player role: " _ tAnswer.rolesBefore)
    Do $$$AssertNotTrue((","_tAnswer.rolesBefore_",") [ (","_##class(OcuRush.Product.Gateway).#CREDENTIALROLE_","), "and not the elevation role: " _ tAnswer.rolesBefore)
    Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "its roles after the read are the roles before")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).RoleResources(##class(OcuRush.Product.Security).#PLAYERROLE), ##class(OcuRush.Product.Security).#PLAYERRESOURCES, "the player role still holds exactly its listed resources")
}

/// AD-13 through the concern classes: the credential read reached through <class>OcuRush.Product.DataModel</class>,
/// which inherits <method>OcuRush.Product.Gateway.ServiceCredential</method>, adds the elevation role for that read
/// only under the probe application, and so does a <b>Rest</b> call made through it. The request's role cannot write
/// the call log, so that call is answered either OK or with the one failure that says the product call worked and
/// only its call log row was not written.
Method TestRequestThroughAConcernClassReadsTheCredentialForOneRead()
{
    Set tSC = ##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged)
    Do $$$AssertStatusOK(tSC, "the probe application is made like /ocurush/api")
    Set tAnswer = ..ProbeAnswer("/credential/datamodel")
    Do $$$AssertTrue(tAnswer.read, "the credential was read through DataModel: " _ tAnswer.status)
    Do $$$AssertTrue((","_tAnswer.rolesBefore_",") [ ",OcuRushPlayer,", "the request held the player role: " _ tAnswer.rolesBefore)
    Do $$$AssertNotTrue((","_tAnswer.rolesBefore_",") [ (","_##class(OcuRush.Product.Gateway).#CREDENTIALROLE_","), "and not the elevation role: " _ tAnswer.rolesBefore)
    Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "its roles after the read are the roles before")
    Do $$$AssertEquals(tAnswer.canReadAfter, 0, "it cannot read the credential database after the read")
    Set tRest = ..ProbeAnswer("/rest/datamodel")
    Do $$$AssertTrue(tRest.ok || (tRest.status [ " worked but its call log row was not written: "), "a Rest call through DataModel reaches the product: " _ tRest.status)
    Do $$$AssertEquals(tRest.rolesAfter, tRest.rolesBefore, "its roles after the call are the roles before")
}

/// Sends the request <var>path</var> under the probe application with no credentials and returns the JSON answer.
Method ProbeAnswer(path As %String) As %DynamicObject
{
    Set tRequest = ##class(%Net.HttpRequest).%New()
    Set tRequest.Server = ##class(OcuRush.Product.Gateway).#HOST
    Set tRequest.Port = ##class(OcuRush.Engine.Config).WebPort()
    Set tRequest.Timeout = 30
    Set tSC = tRequest.Get(..#PROBEAPP _ path)
    Do $$$AssertStatusOK(tSC, "the request with no credentials is answered: " _ path)
    Do $$$AssertEquals(tRequest.HttpResponse.StatusCode, 200, "with HTTP 200")
    Return {}.%FromJSON(tRequest.HttpResponse.Data)
}

/// Writes <var>text</var> to a new file in a scratch folder and returns its path.
Method WriteLog(text As %String) As %String
{
    Set tFile = ..NewDir() _ "test.log"
    Set tStream = ##class(%Stream.FileCharacter).%New()
    Do tStream.LinkToFile(tFile)
    Do tStream.Write(text)
    Do $$$AssertStatusOK(tStream.%Save(), "the log file is written")
    Return tFile
}

/// When the credential cannot be read, <method>OcuRush.Product.Gateway.SecretIn</method> says -1 (not searched)
/// and never 0 (searched, not found), and <method>LogHoldsPassword</method> passes the -1 on for a file that
/// has text in it. The double names a credential that does not exist; the real credential is untouched.
Method TestAnUnreadableCredentialIsNotAnAnswerOfNotFound()
{
    Set tDouble = "OcuRush.Test.GatewayNoCredential"
    Do $$$AssertEquals($ClassMethod(tDouble, "SecretIn", "a text with any content"), -1, "a search with no credential to look for says -1")
    Do $$$AssertEquals(##class(OcuRush.Product.Gateway).SecretIn("a text with any content"), 0, "the same search with the real credential reads it and says 0")
    Set tFile = ..WriteLog("Install: done")
    Do $$$AssertEquals(..LogHoldsPassword(tFile, , tDouble), -1, "a log that cannot be searched is -1, not 0")
    Do $$$AssertEquals(..LogHoldsPassword(tFile), 0, "the same log searched with the real credential is 0")
}

/// A word that straddles the boundary between two blocks is found: the carry passes the end of one block into
/// the next. The search class is a double that looks for a fixed word, so no password is needed.
Method TestAWordAcrossABlockBoundaryIsFound()
{
    Set tNeedle = ##class(OcuRush.Test.NeedleSearch).#NEEDLE
    Set tPad = $Justify("", 98)
    Set tSplit = ..WriteLog(tPad _ tNeedle _ "bbbbbbbbbbbbbbbbbbbb")
    Do $$$AssertEquals(..LogHoldsPassword(tSplit, 100, "OcuRush.Test.NeedleSearch"), 1, "a word split by the boundary of a 100-character block is found")
    Set tWhole = ..WriteLog($Extract(tPad, 1, 10) _ tNeedle _ $Extract(tPad, 1, 88) _ "bbbbbbbbbbbbbbbbbbbb")
    Do $$$AssertEquals(..LogHoldsPassword(tWhole, 100, "OcuRush.Test.NeedleSearch"), 1, "a word inside one block is found")
    Set tNone = ..WriteLog(tPad _ $Extract(tNeedle, 1, 5) _ "bbbbbbbbbbbbbbbbbbbb")
    Do $$$AssertEquals(..LogHoldsPassword(tNone, 100, "OcuRush.Test.NeedleSearch"), 0, "a log with only part of the word is 0")
}

/// The scans of the globals of OcuRush and of the call log find a word that is there, so their 0 means
/// something: a call whose event uid is the double's word leaves it in a call log row, which both scans read.
/// The scan with another prefix (as for <b>^ERRORS</b>) finds the word in the global whose name is the prefix, also with a global
/// that sorts just before it. The row is removed after the test, and the two globals at once.
Method TestTheStorageScansFindAWordThatIsThere()
{
    Set tSearch = "OcuRush.Test.NeedleSearch"
    Do $$$AssertEquals(..GlobalsHoldPassword(tSearch), 0, "before the call no global of OcuRush holds the word")
    Do $$$AssertEquals(..CallLogHoldsPassword(tSearch), 0, "before the call no call log row holds the word")
    Set tSC = ##class(OcuRush.Product.Gateway).Rest("GET", "/api/SC/scmodel/v1/objects", , .tReply, {"eventUid": (##class(OcuRush.Test.NeedleSearch).#NEEDLE)})
    Do $$$AssertStatusOK(tSC, "a call carries the word as its event uid")
    Do $$$AssertEquals(..GlobalsHoldPassword(tSearch), 1, "the scan of the globals of OcuRush finds it")
    Do $$$AssertEquals(..CallLogHoldsPassword(tSearch), 1, "the scan of the call log finds it")
    Set ^OcuRushNeedlA = "a global that sorts just before the prefix", ^OcuRushNeedle(1) = ##class(OcuRush.Test.NeedleSearch).#NEEDLE
    Set tWithPrefix = ..GlobalsHoldPassword(tSearch, "^OcuRushNeedle")
    Kill ^OcuRushNeedlA, ^OcuRushNeedle
    Do $$$AssertEquals(tWithPrefix, 1, "the scan of the globals with another prefix finds it in the global whose name is that prefix, past a global that sorts just before it")
}

/// The helper that deletes the probe application refuses every other name, so a test cannot delete one of
/// OcuRush's own applications.
Method TestOnlyATestApplicationCanBeDeleted()
{
    Do $$$AssertStatusNotOK(##class(OcuRush.Product.Security).DeleteTestApplication("/ocurush/api"), "OcuRush's API application is refused")
    Do $$$AssertTrue(##class(OcuRush.Product.Security).WebApplication("/ocurush/api").exists, "and it still exists")
}

}
