/// The dashboard's viewer (AD-1 exception (i), AD-13): the read-only account that signs in to the product's web application
/// <parameter>OcuRush.Product.Security.BIAPP</parameter> to open the warehouse dashboard on a <b>local</b> install, the role that account holds
/// and the SQL privileges of that role, with the test support that reads or drifts them. The install makes them in the <b>local</b>
/// profile only, and removes them in every other (<method>OcuRush.Install.Installer.StepViewer</method>).
Class OcuRush.Product.Viewer Extends OcuRush.Product.Security
{

/// The viewer: the one account that signs in to <parameter>OcuRush.Product.Security.BIAPP</parameter> to read the dashboard.
Parameter VIEWER = "ocurushviewer";

/// The role of <parameter>VIEWER</parameter>: its only role. IRIS gives a user and a role one name space whatever the case, so the role cannot be named
/// like the user.
Parameter VIEWERROLE = "OcuRushViewerRole";

/// The resources of <parameter>VIEWERROLE</parameter>, in the order IRIS keeps them: sign-in to the product's web application (<b>%Ens_Portal</b>,
/// the application's resource) and the IRIS BI user portal (<b>%DeepSee_Portal</b>), each at use level. The role holds no other resource: none of the
/// IRIS BI portal's edit, Analyzer, Architect or admin resources, and no <b>%All</b>.
Parameter VIEWERRESOURCES = "%DeepSee_Portal:U,%Ens_Portal:U";

/// The viewer's fixed password. It is no secret: the account only reads, and a local install is reachable on 127.0.0.1 alone. The README gives it, and
/// IRIS keeps only its hash.
Parameter VIEWERPASSWORD = "ocurush-dashboard";

/// The SQL privileges of <parameter>VIEWERROLE</parameter> in the namespace <parameter>OcuRush.Product.Security.APPNAMESPACE</parameter>, the only
/// place the list is kept: the clauses <b>grants</b>, each <b>SELECT ON &lt;schema&gt;.&lt;table&gt;</b>, sent as <b>GRANT &lt;clause&gt; TO</b> the role. They are the
/// reads that the dashboard's KPI classes (the classes under OcuRush.BI) make as the viewer, measured by running them as the viewer: the game row
/// that <method>OcuRush.Engine.Clock.Today</method> reads by SQL.
XData ViewerPrivileges [ MimeType = application/json ]
{
{
  "grants": ["SELECT ON OcuRush_Store.Game"]
}
}

/// The clauses of the XData block <b>ViewerPrivileges</b>, as a dynamic array of text. Throws a status when the block is missing.
ClassMethod Grants() As %DynamicArray [ Private ]
{
    Set tXData = ##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||ViewerPrivileges")
    If '$IsObject(tXData) $$$ThrowStatus($$$ERROR($$$GeneralError, "The viewer's privileges XData is missing from " _ $CLASSNAME() _ "."))
    Return {}.%FromJSON(tXData.Data).grants
}

/// Exception (i), security setup: makes the viewer exist as the install wants it, and returns <var>changed</var> 1 when anything was made or corrected.
/// The role <parameter>VIEWERROLE</parameter> holds exactly the resources <parameter>VIEWERRESOURCES</parameter>, no granted role and exactly the SQL
/// privileges of <method>Grants</method> (a privilege it holds that is not on the list is revoked). The user <parameter>VIEWER</parameter> is
/// enabled, has no forced password change, never expires, holds exactly the role <parameter>VIEWERROLE</parameter> and has the password
/// <parameter>VIEWERPASSWORD</parameter>, set again on each call. No other account, role or application is touched. Switches to %SYS and back.
ClassMethod EnsureViewer(Output changed As %Boolean) As %Status
{
    Set changed = 0, tNs = $NAMESPACE, tSC = $$$OK
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        $$$ThrowOnError(..EnsureRoleInSys(..#VIEWERROLE, "Reads the OcuRush dashboard on a local install", ..#VIEWERRESOURCES, .tRoleChanged))
        Set $NAMESPACE = ..#APPNAMESPACE
        Set tGrantsChanged = ..EnsureGrants()
        Set $NAMESPACE = "%SYS"
        $$$ThrowOnError(..EnsureAccountInSys(..#VIEWER, ..#VIEWERROLE, ..#VIEWERPASSWORD, "OcuRush dashboard viewer", "Reads the OcuRush warehouse dashboard on a local install", .tUserChanged))
        Set changed = tRoleChanged || tGrantsChanged || tUserChanged
    } Catch ex {
        Set $NAMESPACE = tNs
        Set tSC = ex.AsStatus()
    }
    Set $NAMESPACE = tNs
    Return tSC
}

/// Exception (i), security setup, for a caller already in the namespace <parameter>OcuRush.Product.Security.APPNAMESPACE</parameter>: gives the role
/// <parameter>VIEWERROLE</parameter> each clause of <method>Grants</method>, checking the SQL status of each, and revokes every privilege the role holds
/// that is not one of them, whoever granted it (<method>RevokeOthers</method>). Returns 1 when the role's privileges changed, else 0. Throws a status when a grant or a
/// revoke fails.
ClassMethod EnsureGrants() As %Boolean [ Private ]
{
    Set tBefore = ..RolePrivileges(..#VIEWERROLE).%ToJSON()
    Kill tWanted
    Set tIter = ..Grants().%GetIterator()
    While tIter.%GetNext(, .tClause) {
        Set tWanted($ZConvert($Piece(tClause, " ON ", 2) _ " " _ $Piece(tClause, " ON ", 1), "U")) = ""
    }
    Do ..RevokeOthers(.tWanted)
    Set tIter = ..Grants().%GetIterator()
    While tIter.%GetNext(, .tClause) {
        Set tResult = ##class(%SQL.Statement).%ExecDirect(, "GRANT " _ tClause _ " TO " _ ..#VIEWERROLE)
        If tResult.%SQLCODE < 0 {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "Granting " _ tClause _ " to " _ ..#VIEWERROLE _ " failed: SQLCODE " _ tResult.%SQLCODE _ " " _ tResult.%Message))
        }
    }
    Return ..RolePrivileges(..#VIEWERROLE).%ToJSON() '= tBefore
}

/// Exception (i), security setup, for a caller already in the namespace <parameter>OcuRush.Product.Security.APPNAMESPACE</parameter>: revokes
/// (<method>Revoke</method>) each SQL privilege of the role <parameter>VIEWERROLE</parameter> that is not in <var>wanted</var>, an array subscripted by
/// <b>&lt;SCHEMA.TABLE&gt; &lt;PRIVILEGE&gt;</b> in upper case. IRIS keeps a privilege once for each account that granted it, so each is revoked as its own grantor.
/// Throws a status when the privileges cannot be listed or a revoke fails.
ClassMethod RevokeOthers(ByRef wanted) [ Private ]
{
    Set tRS = ##class(%ResultSet).%New("%SQL.Manager.CatalogPriv:RolePrivileges")
    $$$ThrowOnError(tRS.Execute(..#VIEWERROLE))
    Set tHeld = 0
    While tRS.Next() {
        If '$Data(wanted($ZConvert(tRS.GetData(2) _ " " _ tRS.GetData(3), "U"))) Set tHeld($Increment(tHeld)) = $ListBuild(tRS.GetData(1), tRS.GetData(2), tRS.GetData(3), tRS.GetData(4))
    }
    For i = 1:1:tHeld {
        Do ..Revoke($List(tHeld(i), 1), $List(tHeld(i), 2), $List(tHeld(i), 3), $List(tHeld(i), 4))
    }
}

/// Exception (i), security setup, for a caller already in the namespace <parameter>OcuRush.Product.Security.APPNAMESPACE</parameter>: revokes from the role
/// <parameter>VIEWERROLE</parameter> the privilege <var>privilege</var> on <var>name</var> that the account <var>grantor</var> granted, as the IRIS catalog
/// lists it: <var>type</var> <b>TABLE</b> with a table (<b>schema.table</b>) or a column (<b>schema.table.column</b>), or <b>SCHEMA</b>. Throws a status when the
/// revoke fails or removes nothing, or the type is not one of those.
ClassMethod Revoke(type As %String, name As %String, privilege As %String, grantor As %String) [ Private ]
{
    If type = "SCHEMA" {
        Set tSQL = "REVOKE " _ privilege _ " ON SCHEMA " _ name _ " FROM " _ ..#VIEWERROLE
    } ElseIf (type = "TABLE") && ($Length(name, ".") = 2) {
        Set tSQL = "REVOKE " _ privilege _ " ON " _ name _ " FROM " _ ..#VIEWERROLE
    } ElseIf (type = "TABLE") && ($Length(name, ".") = 3) {
        Set tSQL = "REVOKE " _ privilege _ " (" _ $Piece(name, ".", 3) _ ") ON " _ $Piece(name, ".", 1, 2) _ " FROM " _ ..#VIEWERROLE
    } Else {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "The privilege " _ type _ " " _ name _ " " _ privilege _ " of " _ ..#VIEWERROLE _ " is of a kind that cannot be revoked here."))
    }
    Set tResult = ##class(%SQL.Statement).%ExecDirect(, tSQL _ " CASCADE AS """ _ grantor _ """")
    If tResult.%SQLCODE '= 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Revoking the privilege " _ privilege _ " on " _ name _ " from " _ ..#VIEWERROLE _ " failed: SQLCODE " _ tResult.%SQLCODE _ " " _ tResult.%Message))
    }
}

/// Exception (i), a read of the security setup, <b>test support</b>: the viewer's account and role as a dynamic object with <b>userExists</b>, <b>enabled</b>,
/// <b>changePassword</b>, <b>passwordNeverExpires</b>, <b>accountNeverExpires</b>, <b>roles</b> (sorted, comma separated), <b>roleExists</b>, <b>resources</b>,
/// <b>grantedRoles</b> and <b>privileges</b> (the role's SQL privileges in the namespace <parameter>OcuRush.Product.Security.APPNAMESPACE</parameter> as a sorted
/// array of <b>TYPE NAME PRIVILEGE</b> texts). Never returns the password or its hash. <var>status</var> is OK when every read worked, else the error of the first one that did not; the object then
/// holds the defaults (nothing exists) for what was not read, so a check that nothing exists asserts the status is OK too. Switches to %SYS and back.
ClassMethod ViewerState(Output status As %Status) As %DynamicObject
{
    Set tResult = {"userExists": false, "enabled": false, "changePassword": false, "passwordNeverExpires": false, "accountNeverExpires": false, "roles": "", "roleExists": false, "resources": "", "grantedRoles": "", "privileges": []}, tNs = $NAMESPACE
    Set status = $$$OK
    New $NAMESPACE
    Try {
        Set $NAMESPACE = ..#APPNAMESPACE
        Set tPrivileges = ..RolePrivileges(..#VIEWERROLE, .tReadSC)
        $$$ThrowOnError(tReadSC)
        Set tResult.privileges = tPrivileges
        Set $NAMESPACE = "%SYS"
        If ##class(Security.Users).Exists(..#VIEWER) {
            $$$ThrowOnError(##class(Security.Users).Get(..#VIEWER, .tProps))
            Kill tRoles
            For i = 1:1:$Length(tProps("Roles"), ",") {
                If $Piece(tProps("Roles"), ",", i) '= "" Set tRoles($Piece(tProps("Roles"), ",", i)) = ""
            }
            Set tText = "", tRole = ""
            For {
                Set tRole = $Order(tRoles(tRole))
                Quit:tRole=""
                Set tText = tText _ $Select(tText = "": "", 1: ",") _ tRole
            }
            Do tResult.%Set("userExists", 1, "boolean")
            Do tResult.%Set("enabled", +tProps("Enabled"), "boolean")
            Do tResult.%Set("changePassword", +tProps("ChangePassword"), "boolean")
            Do tResult.%Set("passwordNeverExpires", +tProps("PasswordNeverExpires"), "boolean")
            Do tResult.%Set("accountNeverExpires", +tProps("AccountNeverExpires"), "boolean")
            Set tResult.roles = tText
        }
        If ##class(Security.Roles).Exists(..#VIEWERROLE) {
            $$$ThrowOnError(##class(Security.Roles).Get(..#VIEWERROLE, .tRoleProps))
            Do tResult.%Set("roleExists", 1, "boolean")
            Set tResult.resources = tRoleProps("Resources"), tResult.grantedRoles = tRoleProps("GrantedRoles")
        }
    } Catch ex {
        Set $NAMESPACE = tNs
        Set status = ex.AsStatus()
    }
    Set $NAMESPACE = tNs
    Return tResult
}

/// Exception (i), security setup, <b>test support</b>: gives the viewer a second role (<parameter>OcuRush.Product.Security.PLAYERROLE</parameter>), turns it
/// off, forces a password change and lets its password and its account expire, gives the role <parameter>VIEWERROLE</parameter> a second resource
/// (<b>%DeepSee_Analyzer:U</b>) and three SQL privileges, one of each kind a role can hold: <b>INSERT</b> on the store's board table, <b>SELECT</b> on one column of its scene
/// table and <b>SELECT</b> on a schema, so that a test can show <method>EnsureViewer</method> repairs the drift. Never part of an install. Switches to %SYS and back.
ClassMethod DriftViewer() As %Status
{
    Set tNs = $NAMESPACE, tSC = $$$OK
    New $NAMESPACE
    Try {
        Set $NAMESPACE = ..#APPNAMESPACE
        For tClause = "INSERT ON OcuRush_Store.Board", "SELECT (Day) ON OcuRush_Store.Scene", "SELECT ON SCHEMA OcuRush_Store" {
            Set tResult = ##class(%SQL.Statement).%ExecDirect(, "GRANT " _ tClause _ " TO " _ ..#VIEWERROLE)
            If tResult.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Granting " _ tClause _ " to " _ ..#VIEWERROLE _ " failed: SQLCODE " _ tResult.%SQLCODE _ " " _ tResult.%Message))
        }
        Set $NAMESPACE = "%SYS"
        Set tRole("Resources") = ..#VIEWERRESOURCES _ ",%DeepSee_Analyzer:U"
        $$$ThrowOnError(..ModifyInSys("role", ..#VIEWERROLE, .tRole))
        Set tUser("Roles") = ..#VIEWERROLE _ "," _ ..#PLAYERROLE
        Set tUser("Enabled") = 0
        Set tUser("ChangePassword") = 1
        Set tUser("PasswordNeverExpires") = 0
        Set tUser("AccountNeverExpires") = 0
        $$$ThrowOnError(..ModifyInSys("user", ..#VIEWER, .tUser))
    } Catch ex {
        Set $NAMESPACE = tNs
        Set tSC = ex.AsStatus()
    }
    Set $NAMESPACE = tNs
    Return tSC
}

/// Exception (i), security setup: removes the viewer, its role and the role's SQL privileges. The install of a profile that has no viewer runs it
/// (<method>OcuRush.Install.Installer.StepViewer</method>), so that a viewer an earlier <b>local</b> install made does not stay, and a test runs it to leave the instance as
/// it found it. Succeeds when there is nothing to remove. Switches to %SYS and back.
ClassMethod DeleteViewer() As %Status
{
    Set tNs = $NAMESPACE, tSC = $$$OK
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        If ##class(Security.Users).Exists(..#VIEWER) $$$ThrowOnError(##class(Security.Users).Delete(..#VIEWER))
        If ##class(Security.Roles).Exists(..#VIEWERROLE) {
            Set $NAMESPACE = ..#APPNAMESPACE
            Do ..RevokeOthers()
            Set $NAMESPACE = "%SYS"
            $$$ThrowOnError(##class(Security.Roles).Delete(..#VIEWERROLE))
        }
    } Catch ex {
        Set $NAMESPACE = tNs
        Set tSC = ex.AsStatus()
    }
    Set $NAMESPACE = tNs
    Return tSC
}

}
