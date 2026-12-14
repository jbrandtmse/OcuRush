/// The gateway's security setup (AD-1 exception (i)): the BI flag, the player role, OcuRush's web applications
/// and the in-%SYS helpers that <class>OcuRush.Product.ServiceUser</class> shares, with the test support that reads or
/// drifts them.
Class OcuRush.Product.Security Extends OcuRush.Product.Gateway
{

/// The namespace of the product and of OcuRush's web applications.
Parameter APPNAMESPACE = "SC";

/// The product's web application whose IRIS BI flag the install turns on.
Parameter BIAPP = "/csp/sc";

/// The application role of OcuRush's web applications.
Parameter PLAYERROLE = "OcuRushPlayer";

/// The resources of <parameter>PLAYERROLE</parameter>, as IRIS spells them: the one place the list is
/// kept. The role holds read access to the product's database and nothing else: it holds no write access and no
/// credential access (<parameter>ENGINEROLE</parameter> adds write access for one call).
Parameter PLAYERRESOURCES = "%DB_SC:R";

/// The role that <method>OcuRush.Engine.Turn.Serve</method> adds for the one call that starts a game or advances a day:
/// exactly <parameter>ENGINERESOURCES</parameter>, no granted role and no access to the credential store. No user holds it.
Parameter ENGINEROLE = "OcuRushEngine";

/// The privileged routine application through which <parameter>ENGINEROLE</parameter> is added. It lists the class
/// <parameter>ENGINECLASS</parameter> only.
Parameter ENGINEAPP = "OcuRushEngine";

/// The resources of <parameter>ENGINEROLE</parameter>: read and write access to the product's database, and write access to the
/// production's queues (reset's abort of a queue that holds a message).
Parameter ENGINERESOURCES = "%DB_SC:RW,%Ens_Queues:W";

/// The class that the application <parameter>ENGINEAPP</parameter> lists.
Parameter ENGINECLASS = "OcuRush.Engine.Turn";

/// The SQL privileges of <parameter>ENGINEROLE</parameter> in the namespace <parameter>APPNAMESPACE</parameter>, the only
/// place the list is kept: clauses separated by semicolons, each sent as <b>GRANT &lt;clause&gt; TO</b> the role. The engine reads the
/// event cube's rows, the class dictionary and the issues and analyses, writes its own store, inserts and updates the lots,
/// marks the trucks it lands delivered (reads the status of the shipment it writes and sets its status and arrival time), gives a
/// slipped truck its <b>updatedEta</b> (reads it and the status, then sets <b>updatedEta</b>),
/// inserts the day's event rows and the ledger lines of the later effects that phase 1 applies (Story 3.4, U-61), and reads the waiting processes, workflow tasks and worklist rows that reset clears and counts
/// and the message headers that the product's analysis-status task reads.
Parameter ENGINEGRANTS = "SELECT ON %DeepSee_CubeManager.CubeEvent;SELECT ON %Dictionary.CompiledClass;SELECT, INSERT, UPDATE, DELETE ON SCHEMA OcuRush_Store;SELECT ON SC_Core_Data_Internal.IssueAnalysis;SELECT ON SC_Data.Issue;INSERT ON SC_Data.ProductInventory;SELECT (uid, quantity) ON SC_Data.ProductInventory;UPDATE (quantity) ON SC_Data.ProductInventory;INSERT ON SC_Data.RushEvent;INSERT ON SC_Data.RushLedger;SELECT ON Ens.BusinessProcess;SELECT ON EnsLib_Workflow.TaskResponse;SELECT ON EnsLib_Workflow.Worklist;SELECT ON Ens.MessageHeader;SELECT (uid, status, updatedEta) ON SC_Data.SupplyShipment;UPDATE (status, actualTimeOfArrival, updatedEta) ON SC_Data.SupplyShipment";

/// The role of the service user that reads the listing tables of OcuRush's cubes: no resource and no granted role.
/// It holds SQL <b>SELECT</b> on those tables and nothing else (<method>EnsureKpiListingAccess</method>); the product
/// answers a KPI raise with HTTP 500 for a user who lacks it.
Parameter KPIROLE = "OcuRushKpiRead";

/// Exception (i), security setup: turns IRIS BI on for the web application <parameter>BIAPP</parameter>
/// (<b>DeepSeeEnabled</b> 1) and changes nothing else on it or on any other application.
/// <var>changed</var> is 1 when it was off. Switches to %SYS and back.
ClassMethod EnableProductBI(Output changed As %Boolean) As %Status
{
    Set changed = 0, tNs = $NAMESPACE, tSC = $$$OK
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        Set tSC = ##class(Security.Applications).Get(..#BIAPP, .tProps)
        If $$$ISOK(tSC), +$Get(tProps("DeepSeeEnabled")) '= 1 {
            Set tNewProps("DeepSeeEnabled") = 1
            Set tSC = ##class(Security.Applications).Modify(..#BIAPP, .tNewProps)
            If $$$ISOK(tSC) Set changed = 1
        }
    } Catch ex {
        Set $NAMESPACE = tNs
        Set tSC = ex.AsStatus()
    }
    Set $NAMESPACE = tNs
    Return tSC
}

/// 1 when a role with the resources <var>resources</var> and the granted roles <var>grantedRoles</var>
/// (as <class>Security.Roles</class> <b>Get</b> spells them) is not what <parameter>PLAYERROLE</parameter>
/// must be: exactly <parameter>PLAYERRESOURCES</parameter> and no granted role. Makes no product call.
ClassMethod PlayerRoleDiffers(resources As %String, grantedRoles As %String) As %Boolean
{
    Return ..RoleDiffers(resources, grantedRoles, ..#PLAYERRESOURCES)
}

/// 1 when a role with the resources <var>resources</var> and the granted roles <var>grantedRoles</var>
/// (as <class>Security.Roles</class> <b>Get</b> spells them) does not hold exactly <var>wanted</var> and no
/// granted role. Makes no product call.
ClassMethod RoleDiffers(resources As %String, grantedRoles As %String, wanted As %String) As %Boolean
{
    Return (resources '= wanted) || (grantedRoles '= "")
}

/// Exception (i), security setup, for a caller already in %SYS: makes the role <var>name</var> exist,
/// holding exactly the resources <var>resources</var> and no granted role, with the description
/// <var>description</var> when it is made. <var>changed</var> is 1 when it was created or corrected.
ClassMethod EnsureRoleInSys(name As %String, description As %String, resources As %String, Output changed As %Boolean) As %Status [ Private ]
{
    Set changed = 0
    If '##class(Security.Roles).Exists(name) {
        Set tSC = ##class(Security.Roles).Create(name, description, resources)
    } Else {
        Set tSC = ##class(Security.Roles).Get(name, .tProps)
        If $$$ISERR(tSC) || '..RoleDiffers($Get(tProps("Resources")), $Get(tProps("GrantedRoles")), resources) Return tSC
        Set tNewProps("Resources") = resources
        Set tNewProps("GrantedRoles") = ""
        Set tSC = ##class(Security.Roles).Modify(name, .tNewProps)
    }
    Set changed = ''$$$ISOK(tSC)
    Return tSC
}

/// 1 when the comma-separated role lists <var>a</var> and <var>b</var> do not name the same roles, whatever their order. Makes no product call.
ClassMethod RolesDiffer(a As %String, b As %String) As %Boolean
{
    Kill tA, tB
    For i = 1:1:$Length(a, ",") {
        If $Piece(a, ",", i) '= "" Set tA($Piece(a, ",", i)) = ""
    }
    For i = 1:1:$Length(b, ",") {
        If $Piece(b, ",", i) '= "" Set tB($Piece(b, ",", i)) = ""
    }
    Set tName = ""
    For {
        Set tName = $Order(tA(tName))
        Quit:tName=""
        If '$Data(tB(tName)) Return 1
    }
    Set tName = ""
    For {
        Set tName = $Order(tB(tName))
        Quit:tName=""
        If '$Data(tA(tName)) Return 1
    }
    Return 0
}

/// Exception (i), security setup, for a caller already in %SYS: makes the user <var>name</var> exist, enabled, with no forced password change,
/// a password and an account that never expire, exactly the roles <var>roles</var> (comma separated) and the password <var>password</var>, with the full name
/// <var>fullName</var> and the comment <var>comment</var> when it is made. An existing user is corrected and its password is set again. <var>changed</var> is 1 when the user was
/// created or any of its roles or flags was corrected; setting the password again does not count. The one create-or-correct that the service user and
/// the dashboard's viewer share.
ClassMethod EnsureAccountInSys(name As %String, roles As %String, password As %String, fullName As %String, comment As %String, Output changed As %Boolean) As %Status [ Private ]
{
    Set changed = 0
    If '##class(Security.Users).Exists(name) {
        Set tSC = ##class(Security.Users).Create(name, roles, password, fullName, , , , 0, 1, comment, , , , , 1, 1)
        Set changed = ''$$$ISOK(tSC)
        Return tSC
    }
    Set tSC = ##class(Security.Users).Get(name, .tOld)
    If $$$ISERR(tSC) Return tSC
    Set changed = ..RolesDiffer($Get(tOld("Roles")), roles) || (+$Get(tOld("Enabled")) '= 1) || (+$Get(tOld("ChangePassword")) '= 0) || (+$Get(tOld("PasswordNeverExpires")) '= 1) || (+$Get(tOld("AccountNeverExpires")) '= 1)
    Set tProps("Password") = password
    Set tProps("Roles") = roles
    Set tProps("Enabled") = 1
    Set tProps("ChangePassword") = 0
    Set tProps("PasswordNeverExpires") = 1
    Set tProps("AccountNeverExpires") = 1
    Return ..ModifyInSys("user", name, .tProps)
}

/// Exception (i), security setup, for a caller already in %SYS: makes the application <var>name</var> exist
/// with every property in <var>want</var>, and the description <var>description</var> when it is made; when
/// any of those properties differs, sets them all again. <var>changed</var> is 1 when it was created or
/// corrected.
ClassMethod EnsureApplicationInSys(name As %String, description As %String, ByRef want, Output changed As %Boolean) As %Status [ Private ]
{
    Set changed = 0
    If '##class(Security.Applications).Exists(name) {
        Merge tCreate = want
        Set tCreate("Description") = description
        Set tSC = ##class(Security.Applications).Create(name, .tCreate)
    } Else {
        Set tSC = ##class(Security.Applications).Get(name, .tProps)
        If $$$ISERR(tSC) Return tSC
        Set tKey = "", tDiffers = 0
        For {
            Set tKey = $Order(want(tKey))
            Quit:tKey=""
            If $Get(tProps(tKey)) '= want(tKey) Set tDiffers = 1
        }
        If 'tDiffers Return tSC
        Set tSC = ##class(Security.Applications).Modify(name, .want)
    }
    Set changed = ''$$$ISOK(tSC)
    Return tSC
}

/// Exception (i), security setup: makes the role <parameter>PLAYERROLE</parameter> exist, holding exactly
/// the resources <parameter>PLAYERRESOURCES</parameter> and no granted role. <var>changed</var> is 1 when it
/// was created or corrected. Switches to %SYS and back.
ClassMethod EnsurePlayerRole(Output changed As %Boolean) As %Status
{
    Set changed = 0, tNs = $NAMESPACE, tSC = $$$OK
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        Set tSC = ..EnsureRoleInSys(..#PLAYERROLE, "The role of OcuRush's web applications", ..#PLAYERRESOURCES, .changed)
    } Catch ex {
        Set $NAMESPACE = tNs
        Set tSC = ex.AsStatus()
    }
    Set $NAMESPACE = tNs
    Return tSC
}

/// Exception (i), security setup: makes the role <var>role</var> exist, holding exactly the
/// resources <var>resources</var> and no granted role, and the privileged routine application <var>app</var> (type 4,
/// enabled, no resource, <b>MatchRoles</b> exactly the role) that lists the class <var>className</var> and nothing else,
/// kept in the routine database of the namespace <parameter>APPNAMESPACE</parameter>, with flag 1. A role and an application
/// that are made get the descriptions <var>roleDescription</var> and <var>appDescription</var>. <var>changed</var> is 1 when
/// either was created or corrected. Switches to %SYS and back.
ClassMethod EnsureRoutineApplication(app As %String, appDescription As %String, role As %String, roleDescription As %String, resources As %String, className As %String, Output changed As %Boolean) As %Status [ Private ]
{
    Set changed = 0, tNs = $NAMESPACE, tSC = $$$OK
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        $$$ThrowOnError(##class(Config.Namespaces).Get(..#APPNAMESPACE, .tNsProps))
        $$$ThrowOnError(..EnsureRoleInSys(role, roleDescription, resources, .tRoleChanged))
        Set tWant("Type") = 4
        Set tWant("Enabled") = 1
        Set tWant("Resource") = ""
        Set tWant("MatchRoles") = ":" _ role
        Set tWant("Routines") = className _ ":" _ $Get(tNsProps("Routines")) _ ":1"
        $$$ThrowOnError(..EnsureApplicationInSys(app, appDescription, .tWant, .tAppChanged))
        Set changed = tRoleChanged || tAppChanged
    } Catch ex {
        Set $NAMESPACE = tNs
        Set tSC = ex.AsStatus()
    }
    Set $NAMESPACE = tNs
    Return tSC
}

/// Exception (i), security setup: makes the role <parameter>ENGINEROLE</parameter> (exactly <parameter>ENGINERESOURCES</parameter>,
/// no granted role) and the privileged routine application <parameter>ENGINEAPP</parameter> that lists
/// <parameter>ENGINECLASS</parameter> only, and grants the role each clause of <parameter>ENGINEGRANTS</parameter> in the
/// namespace <parameter>APPNAMESPACE</parameter>, checking the SQL status of each. A grant the role already holds is granted again
/// harmlessly; a privilege the role holds that is not on the list is not revoked. <var>changed</var> is 1 when the role or the
/// application was created or corrected, or the grants changed the role's privileges. Switches to %SYS and back.
ClassMethod EnsureEngineAccess(Output changed As %Boolean) As %Status
{
    Set changed = 0, tSC = $$$OK
    New $NAMESPACE
    Try {
        $$$ThrowOnError(..EnsureRoutineApplication(..#ENGINEAPP, "OcuRush: the engine writes the game for one request", ..#ENGINEROLE, "Writes the OcuRush game for one request", ..#ENGINERESOURCES, ..#ENGINECLASS, .changed))
        Set $NAMESPACE = ..#APPNAMESPACE
        Set tBefore = ..RolePrivileges(..#ENGINEROLE).%ToJSON()
        For i = 1:1:$Length(..#ENGINEGRANTS, ";") {
            Set tClause = $Piece(..#ENGINEGRANTS, ";", i)
            Set tResult = ##class(%SQL.Statement).%ExecDirect(, "GRANT " _ tClause _ " TO " _ ..#ENGINEROLE)
            If tResult.%SQLCODE < 0 {
                $$$ThrowStatus($$$ERROR($$$GeneralError, "Granting " _ tClause _ " to " _ ..#ENGINEROLE _ " failed: SQLCODE " _ tResult.%SQLCODE _ " " _ tResult.%Message))
            }
        }
        If ..RolePrivileges(..#ENGINEROLE).%ToJSON() '= tBefore Set changed = 1
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

/// The SQL privileges the role <var>role</var> holds in the caller's namespace, as a dynamic array of
/// <b>TYPE NAME PRIVILEGE</b> texts in sorted order (empty when it holds none); <var>status</var> is the error when the catalog query could not be run, OK otherwise. Makes no product call.
ClassMethod RolePrivileges(role As %String, Output status As %Status) As %DynamicArray
{
    Kill tRows
    Set status = $$$OK
    Set tRS = ##class(%ResultSet).%New("%SQL.Manager.CatalogPriv:RolePrivileges")
    Set tSC = tRS.Execute(role)
    If $$$ISOK(tSC) {
        While tRS.Next() {
            Set tRows(tRS.GetData(1) _ " " _ tRS.GetData(2) _ " " _ tRS.GetData(3)) = ""
        }
    } Else {
        Set status = tSC
    }
    Set tList = [], tRow = ""
    For {
        Set tRow = $Order(tRows(tRow))
        Quit:tRow=""
        Do tList.%Push(tRow)
    }
    Return tList
}

/// Exception (i), a read of the security setup, <b>test support</b>: the engine's role and its privileged routine application
/// as a dynamic object with <b>roleExists</b>, <b>resources</b>, <b>grantedRoles</b>, <b>appExists</b>, <b>appType</b>,
/// <b>appEnabled</b>, <b>appResource</b>, <b>appMatchRoles</b>, <b>appRoutines</b> and <b>privileges</b> (the role's SQL privileges
/// in the namespace <parameter>APPNAMESPACE</parameter> as a sorted array of <b>TYPE NAME PRIVILEGE</b> texts). Switches to %SYS and back.
ClassMethod EngineAccessState() As %DynamicObject
{
    Set tResult = {"roleExists": false, "resources": "", "grantedRoles": "", "appExists": false, "appType": "", "appEnabled": false, "appResource": "", "appMatchRoles": "", "appRoutines": "", "privileges": []}, tNs = $NAMESPACE
    New $NAMESPACE
    Try {
        Set $NAMESPACE = ..#APPNAMESPACE
        Set tResult.privileges = ..RolePrivileges(..#ENGINEROLE)
        Set $NAMESPACE = "%SYS"
        If ##class(Security.Roles).Exists(..#ENGINEROLE), $$$ISOK(##class(Security.Roles).Get(..#ENGINEROLE, .tRole)) {
            Do tResult.%Set("roleExists", 1, "boolean")
            Set tResult.resources = tRole("Resources"), tResult.grantedRoles = tRole("GrantedRoles")
        }
        If ##class(Security.Applications).Exists(..#ENGINEAPP), $$$ISOK(##class(Security.Applications).Get(..#ENGINEAPP, .tApp)) {
            Do tResult.%Set("appExists", 1, "boolean")
            Do tResult.%Set("appEnabled", +tApp("Enabled"), "boolean")
            Set tResult.appType = tApp("Type"), tResult.appResource = tApp("Resource"), tResult.appMatchRoles = tApp("MatchRoles"), tResult.appRoutines = tApp("Routines")
        }
    } Catch ex {
        Set $NAMESPACE = tNs
    }
    Set $NAMESPACE = tNs
    Return tResult
}

/// Exception (i), security setup, <b>test support</b>: gives the role <parameter>ENGINEROLE</parameter> a second resource and a
/// granted role, turns the application <parameter>ENGINEAPP</parameter> off with an empty routine list and revokes the role's
/// <b>INSERT</b> on <b>SC_Data.RushEvent</b>, so that a test can show <method>EnsureEngineAccess</method> repairs the drift. Never part
/// of an install. Switches to %SYS and back.
ClassMethod DriftEngineAccess() As %Status
{
    Set tNs = $NAMESPACE
    New $NAMESPACE
    Set $NAMESPACE = ..#APPNAMESPACE
    Set tResult = ##class(%SQL.Statement).%ExecDirect(, "REVOKE INSERT ON SC_Data.RushEvent FROM " _ ..#ENGINEROLE)
    Set $NAMESPACE = tNs
    If tResult.%SQLCODE < 0 Return $$$ERROR($$$GeneralError, "Revoking INSERT on SC_Data.RushEvent from " _ ..#ENGINEROLE _ " failed: SQLCODE " _ tResult.%SQLCODE _ " " _ tResult.%Message)
    Set tRole("Resources") = ..#ENGINERESOURCES _ ",%Development:U"
    Set tRole("GrantedRoles") = ..#PLAYERROLE
    Set tSC = ..ModifyInSys("role", ..#ENGINEROLE, .tRole)
    If $$$ISERR(tSC) Return tSC
    Set tApp("Enabled") = 0
    Set tApp("Routines") = ""
    Return ..ModifyInSys("application", ..#ENGINEAPP, .tApp)
}

/// Exception (i), security setup: gives the role <parameter>KPIROLE</parameter> SQL <b>SELECT</b> on the listing table of
/// the cube <var>cube</var> (for example <b>OcuRushEventCube</b>) and on nothing else, which the product's raise of an
/// issue-raising KPI over that cube needs from its user. The table is the SQL table of the cube class's
/// <b>Listing</b> class, read from the class dictionary. Grants again harmlessly when the role holds the privilege. The
/// SQL status is checked. Runs in the caller's namespace.
ClassMethod EnsureKpiListingAccess(cube As %String) As %Status
{
    Set tSC = $$$OK
    Try {
        Set tCubeClass = ##class(%DeepSee.Utils).%GetCubeClass(cube, .tSC)
        $$$ThrowOnError(tSC)
        If tCubeClass = "" $$$ThrowStatus($$$ERROR($$$GeneralError, "There is no cube " _ cube _ ", so its listing table cannot be granted."))
        Set tListing = ##class(%Dictionary.CompiledClass).%OpenId(tCubeClass _ ".Listing")
        If '$IsObject(tListing) $$$ThrowStatus($$$ERROR($$$GeneralError, "The cube " _ cube _ " has no listing class " _ tCubeClass _ ".Listing."))
        Set tResult = ##class(%SQL.Statement).%ExecDirect(, "GRANT SELECT ON " _ tListing.SqlQualifiedNameQ _ " TO " _ ..#KPIROLE)
        If tResult.%SQLCODE < 0 {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "Granting SELECT on the listing table of " _ cube _ " to " _ ..#KPIROLE _ " failed: SQLCODE " _ tResult.%SQLCODE _ " " _ tResult.%Message))
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

/// Exception (i), the service user's credential, <b>test support</b>: opens the credential <parameter>CREDENTIAL</parameter>
/// (<b>Ens.Config.Credentials</b>) and reads its password in this process with no role added, as a player request that does not use the
/// privileged routine does. Returns a dynamic object with <b>read</b> (1 when a non-empty password was read, else 0) and <b>error</b> (the
/// error text when the open or the read failed, else ""). Never returns the password.
ClassMethod UnprivilegedCredentialRead() As %DynamicObject
{
    Set tResult = {"read": 0, "error": ""}
    Try {
        Set tCredential = ##class(Ens.Config.Credentials).%OpenId(..#CREDENTIAL)
        If $IsObject(tCredential) && (tCredential.Password '= "") Set tResult.read = 1
    } Catch ex {
        Set tResult.error = $System.Status.GetOneStatusText(ex.AsStatus())
    }
    Return tResult
}

/// Exception (i), a read of the security setup, <b>test support</b>: the role <parameter>KPIROLE</parameter> as a dynamic
/// object with <b>exists</b>, <b>resources</b> and <b>grantedRoles</b> (as <class>Security.Roles</class> <b>Get</b> spells
/// them) and the SQL privileges it holds in the namespace <b>SC</b>: <b>listingSelect</b> (1 or 0, <b>SELECT</b> on the listing
/// table of <var>cube</var>), <b>listingWrite</b> (<b>INSERT</b> on it) and <b>productSelect</b> (<b>SELECT</b> on
/// <b>SC_Data.ProductInventory</b>), each the check's own answer (an error status when the check failed, never read as 0),
/// and <b>privileges</b>, every SQL privilege the role holds there as <b>TYPE NAME PRIVILEGE</b>, comma separated. Switches
/// to %SYS and back.
ClassMethod KpiRoleState(cube As %String = "OcuRushEventCube") As %DynamicObject
{
    Set tResult = {"exists": false, "resources": "", "grantedRoles": "", "listingSelect": 0, "listingWrite": 0, "productSelect": 0, "privileges": ""}, tNs = $NAMESPACE
    New $NAMESPACE
    Try {
        Set tListing = ##class(%Dictionary.CompiledClass).%OpenId(##class(%DeepSee.Utils).%GetCubeClass(cube) _ ".Listing")
        Set tTable = $Select($IsObject(tListing): tListing.SqlSchemaName _ "." _ tListing.SqlTableName, 1: "")
        Set tSelect = $SYSTEM.SQL.Security.CheckPrivilege(..#KPIROLE, 1, tTable, "s", ..#APPNAMESPACE)
        Set tWrite = $SYSTEM.SQL.Security.CheckPrivilege(..#KPIROLE, 1, tTable, "i", ..#APPNAMESPACE)
        Set tProduct = $SYSTEM.SQL.Security.CheckPrivilege(..#KPIROLE, 1, "SC_Data.ProductInventory", "s", ..#APPNAMESPACE)
        Set tPrivileges = "", tRS = ##class(%ResultSet).%New("%SQL.Manager.CatalogPriv:RolePrivileges")
        If $$$ISOK(tRS.Execute(..#KPIROLE)) {
            While tRS.Next() {
                Set tPrivileges = tPrivileges _ $Select(tPrivileges = "": "", 1: ",") _ tRS.GetData(1) _ " " _ tRS.GetData(2) _ " " _ tRS.GetData(3)
            }
        }
        Set $NAMESPACE = "%SYS"
        If ##class(Security.Roles).Exists(..#KPIROLE), $$$ISOK(##class(Security.Roles).Get(..#KPIROLE, .tProps)) {
            Set tResult = {"exists": true, "resources": (tProps("Resources")), "grantedRoles": (tProps("GrantedRoles")), "listingSelect": (tSelect), "listingWrite": (tWrite), "productSelect": (tProduct), "privileges": (tPrivileges)}
        }
    } Catch ex {
        Set $NAMESPACE = tNs
    }
    Set $NAMESPACE = tNs
    Return tResult
}

/// Exception (i), security setup: makes the web application <var>name</var> exist with the class
/// <var>dispatchClass</var> as its dispatch class, in the namespace <parameter>APPNAMESPACE</parameter>,
/// unauthenticated (<b>AutheEnabled</b> 64), with <b>MatchRoles</b> exactly the role
/// <parameter>PLAYERROLE</parameter>, no resource and IRIS BI off. <var>changed</var> is 1 when it was
/// created or corrected. Switches to %SYS and back.
ClassMethod EnsureWebApplication(name As %String, dispatchClass As %String, Output changed As %Boolean) As %Status
{
    Set changed = 0, tNs = $NAMESPACE, tSC = $$$OK
    New $NAMESPACE
    Try {
        Set tWant("NameSpace") = ..#APPNAMESPACE
        Set tWant("DispatchClass") = dispatchClass
        Set tWant("AutheEnabled") = 64
        Set tWant("MatchRoles") = ":" _ ..#PLAYERROLE
        Set tWant("DeepSeeEnabled") = 0
        Set tWant("Enabled") = 1
        Set tWant("Resource") = ""
        Set $NAMESPACE = "%SYS"
        Set tSC = ..EnsureApplicationInSys(name, "OcuRush", .tWant, .changed)
    } Catch ex {
        Set $NAMESPACE = tNs
        Set tSC = ex.AsStatus()
    }
    Set $NAMESPACE = tNs
    Return tSC
}

/// Exception (i), a read of the security setup, <b>test support</b>: the web application <var>name</var> as a dynamic
/// object with <b>exists</b> (false when there is no such application, and then nothing else) and
/// <b>namespace</b>, <b>dispatchClass</b>, <b>autheEnabled</b>, <b>matchRoles</b>, <b>resource</b>,
/// <b>deepSeeEnabled</b> and <b>enabled</b>. Switches to %SYS and back.
ClassMethod WebApplication(name As %String) As %DynamicObject
{
    Set tResult = {"exists": false}, tNs = $NAMESPACE
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        If ##class(Security.Applications).Exists(name), $$$ISOK(##class(Security.Applications).Get(name, .tProps)) {
            Set tResult = {"exists": true, "namespace": (tProps("NameSpace")), "dispatchClass": (tProps("DispatchClass")), "autheEnabled": (+tProps("AutheEnabled")), "matchRoles": (tProps("MatchRoles")), "resource": (tProps("Resource")), "deepSeeEnabled": (+tProps("DeepSeeEnabled")), "enabled": (+tProps("Enabled"))}
        }
    } Catch ex {
        Set $NAMESPACE = tNs
    }
    Set $NAMESPACE = tNs
    Return tResult
}

/// Exception (i), a read of the security setup, <b>test support</b>: the resources of the role <var>name</var> as the
/// text IRIS keeps, for example "%DB_SC:R"; "" when there is no such role. Switches to %SYS and back.
ClassMethod RoleResources(name As %String) As %String
{
    Set tResult = "", tNs = $NAMESPACE
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        If ##class(Security.Roles).Exists(name), $$$ISOK(##class(Security.Roles).Get(name, .tProps)) {
            Set tResult = tProps("Resources")
        }
    } Catch ex {
        Set $NAMESPACE = tNs
    }
    Set $NAMESPACE = tNs
    Return tResult
}

/// Exception (i), security setup, <b>test support</b>: puts one fixed wrong value on the OcuRush web
/// application <var>name</var> (<b>/ocurush</b> or <b>/ocurush/api</b>, nothing else), so that a test can show
/// <method>EnsureWebApplication</method> repairs the drift. <var>property</var> is one of AutheEnabled,
/// MatchRoles, Resource, Enabled and DispatchClass; the value is set here, never by the caller, and
/// grants no more than the install does: password sign-in only (32), no application role, the
/// resource %Development, the application turned off, or the other OcuRush dispatch class. Never part
/// of an install. Switches to %SYS and back.
ClassMethod DriftWebApplication(name As %String, property As %String) As %Status
{
    If '$ListFind($ListBuild("/ocurush", "/ocurush/api"), name) {
        Return $$$ERROR($$$GeneralError, "Only an OcuRush web application may be drifted, not " _ name _ ".")
    }
    Set tNarrow("AutheEnabled") = 32, tNarrow("MatchRoles") = "", tNarrow("Resource") = "%Development", tNarrow("Enabled") = 0
    Set tNarrow("DispatchClass") = $Select(name = "/ocurush": "OcuRush.Api.Game", 1: "OcuRush.Api.Page")
    If (property = "") || '$Data(tNarrow(property), tValue) {
        Return $$$ERROR($$$GeneralError, "The property " _ property _ " may not be drifted.")
    }
    Set tProps(property) = tValue
    Return ..ModifyInSys("application", name, .tProps)
}

/// Exception (i), security setup, <b>test support</b>: takes every resource from the role
/// <parameter>PLAYERROLE</parameter>, so that a test can show <method>EnsurePlayerRole</method> repairs
/// the drift; the drifted role grants less than the install's. Never part of an install. Switches to
/// %SYS and back.
ClassMethod DriftPlayerRole() As %Status
{
    Set tProps("Resources") = ""
    Return ..ModifyInSys("role", ..#PLAYERROLE, .tProps)
}

/// Exception (i), security setup, <b>test support</b>: turns IRIS BI off for
/// <parameter>BIAPP</parameter> (the value the product ships), so that a test can show
/// <method>EnableProductBI</method> turns it on again. Never part of an install. Switches to %SYS
/// and back.
ClassMethod DriftProductBI() As %Status
{
    Set tProps("DeepSeeEnabled") = 0
    Return ..ModifyInSys("application", ..#BIAPP, .tProps)
}

/// Exception (i), security setup: applies the properties <var>props</var> to the web application
/// (<var>kind</var> "application"), the role (<var>kind</var> "role") or the user (<var>kind</var> "user")
/// <var>name</var> with <class>Security.Applications</class>, <class>Security.Roles</class> or
/// <class>Security.Users</class> <b>Modify</b> in %SYS, and returns to the caller's namespace on every path.
ClassMethod ModifyInSys(kind As %String, name As %String, ByRef props) As %Status [ Private ]
{
    Set tNs = $NAMESPACE, tSC = $$$OK
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        If kind = "role" {
            Set tSC = ##class(Security.Roles).Modify(name, .props)
        } ElseIf kind = "user" {
            Set tSC = ##class(Security.Users).Modify(name, .props)
        } Else {
            Set tSC = ##class(Security.Applications).Modify(name, .props)
        }
    } Catch ex {
        Set $NAMESPACE = tNs
        Set tSC = ex.AsStatus()
    }
    Set $NAMESPACE = tNs
    Return tSC
}

/// Exception (i), <b>test support</b>: every property of the account <var>name</var> that
/// <class>Security.Users</class> <b>Get</b> returns, as one text of name=value pairs in name order, without
/// the password and secret fields (Password, PasswordHash, Salt, LegacyPassword, HOTPKey, TOTPLastValidPasswords)
/// and without the sign-in fields (Login..., InvalidLogin...). "absent" when there is no such account, and
/// "unreadable" when it exists but cannot be read. Switches to %SYS and back.
ClassMethod AccountFingerprint(name As %String) As %String
{
    Set tText = "absent", tNs = $NAMESPACE
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        If ##class(Security.Users).Exists(name) {
            Set tText = "unreadable"
            $$$ThrowOnError(##class(Security.Users).Get(name, .tProps))
            Set tText = "", tKey = ""
            For {
                Set tKey = $Order(tProps(tKey))
                Quit:tKey=""
                If (tKey = "Password") || (tKey = "PasswordHash") || (tKey = "Salt") || (tKey = "LegacyPassword") || (tKey = "TOTPLastValidPasswords") || ($Extract(tKey, 1, 7) = "HOTPKey") || ($Extract(tKey, 1, 5) = "Login") || ($Extract(tKey, 1, 12) = "InvalidLogin") Continue
                Set tText = tText _ tKey _ "=" _ $Get(tProps(tKey)) _ ";"
                Set tSub = ""
                For {
                    Set tSub = $Order(tProps(tKey, tSub))
                    Quit:tSub=""
                    Set tText = tText _ tKey _ "(" _ tSub _ ")=" _ $Get(tProps(tKey, tSub)) _ ";"
                }
            }
        }
    } Catch ex {
        Set $NAMESPACE = tNs
        Set tText = "unreadable"
    }
    Set $NAMESPACE = tNs
    Return tText
}

/// Exception (i), security setup, <b>test support</b>: deletes the web application <var>name</var>, which
/// must start <b>/ocurush-test-</b>; any other name is refused. Switches to %SYS and back.
ClassMethod DeleteTestApplication(name As %String) As %Status
{
    If $Extract(name, 1, 14) '= "/ocurush-test-" {
        Return $$$ERROR($$$GeneralError, "Only an application whose name starts /ocurush-test- may be deleted here, not " _ name _ ".")
    }
    Set tNs = $NAMESPACE, tSC = $$$OK
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        If ##class(Security.Applications).Exists(name) Set tSC = ##class(Security.Applications).Delete(name)
    } Catch ex {
        Set $NAMESPACE = tNs
        Set tSC = ex.AsStatus()
    }
    Set $NAMESPACE = tNs
    Return tSC
}

}
