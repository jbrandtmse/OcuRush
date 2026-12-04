/// The gateway's service user (AD-1 exception (i)): the account that signs in to the product's REST API, the
/// credential that stores its password and the privileged access that reads it, with the test support that reads
/// or drifts them.
Class OcuRush.Product.ServiceUser Extends OcuRush.Product.Security
{

/// The service user: the one account that signs in to the product's REST API (AD-13).
Parameter SERVICEUSER = "ocurushsvc";

/// The roles of the service user: one product role per API the gateway calls (<b>scbi</b>, <b>scdata</b> and
/// <b>scmodel</b>) and <parameter>KPIROLE</parameter>. The user holds exactly these.
Parameter SERVICEROLES = "SC_SC_API_Analytics,SC_SC_API_CRUD,SC_SC_API_Datamodel_Admin,OcuRushKpiRead";

/// Exception (i), security setup and the service user's credential: makes the service user
/// <parameter>SERVICEUSER</parameter> exist, enabled, with no forced password change, a password that
/// never expires, exactly the roles <parameter>SERVICEROLES</parameter> and a new random password of 32
/// letters and digits. Makes the role <parameter>KPIROLE</parameter> (no resource, no granted role) first; its SQL
/// privilege is granted when a season's KPI is made (<method>EnsureKpiListingAccess</method>). Makes the role <parameter>CREDENTIALROLE</parameter> (exactly
/// <parameter>CREDENTIALRESOURCES</parameter>, no granted role) and the privileged routine application
/// <parameter>CREDENTIALAPP</parameter> that lists <class>OcuRush.Product.Gateway</class>, the class that holds
/// <method>ServiceCredential</method>, and gives that role. Stores the user name and the
/// password as the credential <parameter>CREDENTIAL</parameter>, replacing an earlier one. The password goes
/// only to those two stores: it is never written to a device, a file, a global of OcuRush or a status. No
/// other account, role or application is touched. Each call rotates the password. Switches to %SYS and back.
ClassMethod EnsureServiceUser() As %Status
{
    Set tSC = $$$OK
    Try {
        Set tPassword = $Translate($System.Encryption.Base64Encode($System.Encryption.GenCryptRand(24)), "+/=", "xyz")
        $$$ThrowOnError(..EnsureCredentialAccess())
        $$$ThrowOnError(..EnsureUserInSys(tPassword))
        $$$ThrowOnError(##class(Ens.Config.Credentials).SetCredential(..#CREDENTIAL, ..#SERVICEUSER, tPassword, 1))
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

/// Exception (i), security setup: makes the role <parameter>CREDENTIALROLE</parameter> and the privileged
/// routine application <parameter>CREDENTIALAPP</parameter> as <method>EnsureServiceUser</method> describes
/// them. Switches to %SYS and back.
ClassMethod EnsureCredentialAccess() As %Status [ Private ]
{
    Set tNs = $NAMESPACE, tSC = $$$OK
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        $$$ThrowOnError(##class(Config.Namespaces).Get(..#APPNAMESPACE, .tNsProps))
        $$$ThrowOnError(..EnsureRoleInSys(..#CREDENTIALROLE, "Reads the OcuRush service credential for one call", ..#CREDENTIALRESOURCES))
        Set tWant("Type") = 4
        Set tWant("Enabled") = 1
        Set tWant("Resource") = ""
        Set tWant("MatchRoles") = ":" _ ..#CREDENTIALROLE
        Set tWant("Routines") = ..CredentialRoutine($Get(tNsProps("Routines")))
        Set tSC = ..EnsureApplicationInSys(..#CREDENTIALAPP, "OcuRush: the gateway reads its service credential", .tWant)
    } Catch ex {
        Set $NAMESPACE = tNs
        Set tSC = ex.AsStatus()
    }
    Set $NAMESPACE = tNs
    Return tSC
}

/// The entry of the privileged routine application's <b>Routines</b> list that names the class
/// <class>OcuRush.Product.Gateway</class>, which holds <method>ServiceCredential</method>, kept in the database
/// <var>database</var> (the default routine database of the application namespace). The same entry whatever
/// class the call came through. Makes no product call.
ClassMethod CredentialRoutine(database As %String) As %String [ Private ]
{
    Return "OcuRush.Product.Gateway:" _ database _ ":1"
}

/// Exception (i), security setup: makes the service user as <method>EnsureServiceUser</method> describes
/// it, with the password <var>password</var>. Switches to %SYS and back.
ClassMethod EnsureUserInSys(password As %String) As %Status [ Private ]
{
    Set tNs = $NAMESPACE, tSC = $$$OK
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        $$$ThrowOnError(..EnsureRoleInSys(..#KPIROLE, "Reads the listing tables of OcuRush's cubes for the KPI raise", ""))
        If '##class(Security.Users).Exists(..#SERVICEUSER) {
            Set tSC = ##class(Security.Users).Create(..#SERVICEUSER, ..#SERVICEROLES, password, "OcuRush service user", , , , 0, 1, "The OcuRush product gateway signs in as this user", , , , , 1, 1)
        } Else {
            Set tProps("Password") = password
            Set tProps("Roles") = ..#SERVICEROLES
            Set tProps("Enabled") = 1
            Set tProps("ChangePassword") = 0
            Set tProps("PasswordNeverExpires") = 1
            Set tProps("AccountNeverExpires") = 1
            Set tSC = ..ModifyInSys("user", ..#SERVICEUSER, .tProps)
        }
    } Catch ex {
        Set $NAMESPACE = tNs
        Set tSC = ex.AsStatus()
    }
    Set $NAMESPACE = tNs
    Return tSC
}

/// Exception (i), <b>test support</b>: the state of the service user and its credential as a dynamic object
/// with <b>exists</b>, <b>enabled</b>, <b>changePassword</b>, <b>passwordNeverExpires</b>,
/// <b>accountNeverExpires</b>, <b>roles</b> (sorted, comma separated), <b>credentialExists</b> and
/// <b>credentialUser</b> and <b>passwordDigest</b> (the SHA-256 hash of the credential's password, "" when it cannot
/// be read, so a test can see that two runs gave different passwords). Never returns the password. Switches to %SYS
/// and back.
ClassMethod ServiceUserState() As %DynamicObject
{
    Set tResult = {"exists": false, "enabled": false, "changePassword": false, "passwordNeverExpires": false, "accountNeverExpires": false, "roles": "", "credentialExists": false, "credentialUser": "", "passwordDigest": ""}, tNs = $NAMESPACE
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        If ##class(Security.Users).Exists(..#SERVICEUSER), $$$ISOK(##class(Security.Users).Get(..#SERVICEUSER, .tProps)) {
            For i = 1:1:$Length(tProps("Roles"), ",") {
                If $Piece(tProps("Roles"), ",", i) '= "" Set tRoles($Piece(tProps("Roles"), ",", i)) = ""
            }
            Set tText = "", tRole = ""
            For {
                Set tRole = $Order(tRoles(tRole))
                Quit:tRole=""
                Set tText = tText _ $Select(tText = "": "", 1: ",") _ tRole
            }
            Do tResult.%Set("exists", 1, "boolean")
            Do tResult.%Set("enabled", +tProps("Enabled"), "boolean")
            Do tResult.%Set("changePassword", +tProps("ChangePassword"), "boolean")
            Do tResult.%Set("passwordNeverExpires", +tProps("PasswordNeverExpires"), "boolean")
            Do tResult.%Set("accountNeverExpires", +tProps("AccountNeverExpires"), "boolean")
            Set tResult.roles = tText
        }
    } Catch ex {
        Set $NAMESPACE = tNs
    }
    Set $NAMESPACE = tNs
    Set tCredential = ##class(Ens.Config.Credentials).%OpenId(..#CREDENTIAL)
    If $IsObject(tCredential) {
        Do tResult.%Set("credentialExists", 1, "boolean")
        Set tResult.credentialUser = tCredential.Username
        If $$$ISOK(..ServiceCredential(.tUser, .tPassword)) {
            Set tResult.passwordDigest = $System.Encryption.Base64Encode($System.Encryption.SHAHash(256, tPassword))
        }
    }
    Return tResult
}

/// Exception (i), security setup, <b>test support</b>: gives the service user a role it must not hold, turns it
/// off, forces a password change and lets its password expire, so that a test can show
/// <method>EnsureServiceUser</method> repairs the drift. Never part of an install. Switches to %SYS and back.
ClassMethod DriftServiceUser() As %Status
{
    Set tProps("Roles") = ..#SERVICEROLES _ ",SC_SC_Developer"
    Set tProps("Enabled") = 0
    Set tProps("ChangePassword") = 1
    Set tProps("PasswordNeverExpires") = 0
    Return ..ModifyInSys("user", ..#SERVICEUSER, .tProps)
}

/// Exception (i), security setup, <b>test support</b>: widens the role <parameter>CREDENTIALROLE</parameter> (a
/// second resource and a granted role) and turns the application <parameter>CREDENTIALAPP</parameter> off with an
/// empty routine list, so that a test can show <method>EnsureServiceUser</method> repairs the drift. Never part of
/// an install. Switches to %SYS and back.
ClassMethod DriftCredentialAccess() As %Status
{
    Set tRole("Resources") = ..#CREDENTIALRESOURCES _ ",%DB_SC:R"
    Set tRole("GrantedRoles") = ..#PLAYERROLE
    Set tSC = ..ModifyInSys("role", ..#CREDENTIALROLE, .tRole)
    If $$$ISERR(tSC) Return tSC
    Set tApp("Enabled") = 0
    Set tApp("Routines") = ""
    Return ..ModifyInSys("application", ..#CREDENTIALAPP, .tApp)
}

/// Exception (i), a read of the security setup, <b>test support</b>: the elevation role and its privileged routine
/// application as a dynamic object with <b>roleExists</b>, <b>resources</b>, <b>grantedRoles</b>, <b>appExists</b>,
/// <b>appType</b>, <b>appEnabled</b>, <b>appResource</b>, <b>appMatchRoles</b> and <b>appRoutines</b>. Switches to
/// %SYS and back.
ClassMethod CredentialAccessState() As %DynamicObject
{
    Set tResult = {"roleExists": false, "resources": "", "grantedRoles": "", "appExists": false, "appType": "", "appEnabled": false, "appResource": "", "appMatchRoles": "", "appRoutines": ""}, tNs = $NAMESPACE
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        If ##class(Security.Roles).Exists(..#CREDENTIALROLE), $$$ISOK(##class(Security.Roles).Get(..#CREDENTIALROLE, .tRole)) {
            Do tResult.%Set("roleExists", 1, "boolean")
            Set tResult.resources = tRole("Resources"), tResult.grantedRoles = tRole("GrantedRoles")
        }
        If ##class(Security.Applications).Exists(..#CREDENTIALAPP), $$$ISOK(##class(Security.Applications).Get(..#CREDENTIALAPP, .tApp)) {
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

}
