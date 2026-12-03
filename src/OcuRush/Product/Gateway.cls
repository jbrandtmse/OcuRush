/// The one place OcuRush calls the product (AD-1). Every method that reaches into the
/// product in-process names its exception letter in its doc comment. Nothing here writes
/// to the current device: whatever the product prints is captured into a temporary file
/// and discarded.
Class OcuRush.Product.Gateway Extends %RegisteredObject
{

/// The product's data loader.
Parameter LOADER = "SC.Core.Util.DataLoader";

/// The product's cube rebuild task.
Parameter CUBETASK = "SC.Core.Tasks.BuildCubes";

/// The product's error number for a cube lock that is held by another process.
Parameter LOCKERROR = 20005;

/// The product's production, the one OcuRush's items are added to.
Parameter PRODUCTION = "SC.Core.BP.SCDefaultProduction";

/// The namespace of the product and of OcuRush's web applications.
Parameter APPNAMESPACE = "SC";

/// The product's web application whose IRIS BI flag the install turns on.
Parameter BIAPP = "/csp/sc";

/// The application role of OcuRush's web applications.
Parameter PLAYERROLE = "OcuRushPlayer";

/// The resources of <parameter>PLAYERROLE</parameter>, as IRIS spells them: the one place the list is
/// kept. Later stories extend it when the engine needs more (for example the SC database for writing).
Parameter PLAYERRESOURCES = "%DB_SC:R";

/// Exception (c), the dataset load: calls the <parameter>LOADER</parameter> method named by each
/// entry of <var>loaders</var> (a dynamic array of method names, for example "LoadLocation"),
/// in order, on the folder <var>dir</var>, and stops at the first error status. Each loader
/// reads its fixed file name from <var>dir</var> and reports success even when the file is
/// missing or rows are rejected, so the caller checks row counts with <method>KitTableCounts</method>.
/// Only Load* names other than LoadData are accepted.
ClassMethod LoadKit(dir As %String, loaders As %DynamicArray) As %Status
{
    Set tSC = $$$OK
    Set tDir = ##class(%File).NormalizeDirectory(dir)
    Set tCapture = ..CaptureStart()
    Try {
        Set tIter = loaders.%GetIterator()
        While tIter.%GetNext(, .tName) {
            If (tName = "LoadData") || (tName '? 1"Load".A) {
                Set tSC = $$$ERROR($$$GeneralError, "The kit loader '" _ tName _ "' is not a loader the installer may call.")
                Quit
            }
            Set tSC = $ClassMethod(..#LOADER, tName, tDir)
            If $$$ISERR(tSC) {
                Set tSC = $$$ERROR($$$GeneralError, "The product's loader " _ tName _ " failed on the folder " _ tDir _ ": " _ $System.Status.GetOneStatusText(tSC))
                Quit
            }
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (c), the dataset load's check: counts the rows of each table named in
/// <var>tables</var> (a dynamic array of names such as "SC_Data.Location") and returns them
/// in <var>counts</var>, subscripted by table name.
ClassMethod KitTableCounts(tables As %DynamicArray, Output counts) As %Status
{
    Kill counts
    Set tIter = tables.%GetIterator()
    While tIter.%GetNext(, .tTable) {
        If tTable '? 1"SC_Data."1A.AN {
            Return $$$ERROR($$$GeneralError, "The table name '" _ tTable _ "' is not a table in SC_Data.")
        }
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM " _ tTable)
        If tRS.%SQLCODE < 0 {
            Return $$$ERROR($$$GeneralError, "Counting the rows of " _ tTable _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
        }
        Do tRS.%Next()
        Set counts(tTable) = tRS.%GetData(1)
    }
    Return $$$OK
}

/// Exception (c), the dataset load's cube rebuild: runs the product's own rebuild of every
/// product cube (see <method>RebuildAllCubes</method>), retrying when another process holds a cube
/// lock (see <method>RetryOnLock</method>): up to <var>maxAttempts</var> attempts, <var>pauseSeconds</var>
/// apart. <var>attempts</var> returns how many were made. The defaults are what the installer uses.
/// Nothing is written to the current device.
ClassMethod BuildProductCubes(maxAttempts As %Integer = 5, pauseSeconds As %Integer = 2, Output attempts As %Integer) As %Status
{
    Set tCapture = ..CaptureStart()
    Set tSC = ..RetryOnLock($CLASSNAME(), "RebuildAllCubes", maxAttempts, pauseSeconds, .attempts)
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (c), the dataset load's cube rebuild: runs the product's cube task
/// (<parameter>CUBETASK</parameter>, its OnTask method) once and then reads the cube event log. The task
/// reports success when one cube's build lost its lock to another process, so every <b>build</b> row
/// it wrote is checked. Returns the task's own error if it has one; an error saying the task built no
/// cube when it wrote no build row; the failures of any build row whose error is not the lock error
/// <parameter>LOCKERROR</parameter>, at once; otherwise the lock failures combined, so that
/// <method>RetryOnLock</method> retries; otherwise OK. What the task prints is captured and discarded.
Method RebuildAllCubes() As %Status
{
    Set tLast = ..LastCubeEventId()
    Set tCapture = ..CaptureStart()
    Try {
        Set tSC = $Method($ClassMethod(..#CUBETASK, "%New"), "OnTask")
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ..CaptureStop(tCapture)
    If $$$ISERR(tSC) Return tSC
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID FROM %DeepSee_CubeManager.CubeEvent WHERE ID > ? AND CubeEvent = 'build' ORDER BY ID", tLast)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "Reading the cube event log failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    Set tRows = 0, tLocked = $$$OK, tOther = $$$OK
    While tRS.%Next() {
        Set tRows = tRows + 1
        Set tEvent = ##class(%DeepSee.CubeManager.CubeEvent).%OpenId(tRS.%GetData(1))
        If '$IsObject(tEvent) Continue
        Set tStatus = tEvent.EventStatus
        If $$$ISOK(tStatus) Continue
        If ("," _ $System.Status.GetErrorCodes(tStatus) _ ",") [ ("," _ ..#LOCKERROR _ ",") {
            Set tLocked = $$$ADDSC(tLocked, tStatus)
        } Else {
            Set tOther = $$$ADDSC(tOther, tStatus)
        }
    }
    If tRows = 0 Return $$$ERROR($$$GeneralError, "The product's cube task built no cube: it wrote no build row to the cube event log.")
    If $$$ISERR(tOther) Return tOther
    Return tLocked
}

/// Exception (c), a read of the cube event log: the highest event ID, 0 when the log is empty.
ClassMethod LastCubeEventId() As %Integer [ Private ]
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT MAX(ID) FROM %DeepSee_CubeManager.CubeEvent")
    If (tRS.%SQLCODE < 0) || 'tRS.%Next() Return 0
    Return +tRS.%GetData(1)
}

/// Exception (c), a read of the cube event log: the latest <b>build</b> row of the cube <var>cube</var>
/// (the name in any case) as a dynamic object with <b>found</b> (false when there is none, and then
/// nothing else), <b>id</b>, <b>size</b> (the cube's fact count, "" when the build did not finish),
/// <b>ok</b> (true when the row's status is OK), <b>codes</b> (the row's error numbers, comma
/// separated, "" when OK) and <b>message</b> (the row's status text without the error prefix, "" when OK).
/// A build that is under way reads as not OK.
ClassMethod LatestCubeBuild(cube As %String) As %DynamicObject
{
    Set tResult = {"found": false}
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT TOP 1 ID FROM %DeepSee_CubeManager.CubeEvent WHERE CubeKey = ? AND CubeEvent = 'build' ORDER BY ID DESC", $ZConvert(cube, "U"))
    If (tRS.%SQLCODE < 0) || 'tRS.%Next() Return tResult
    Set tEvent = ##class(%DeepSee.CubeManager.CubeEvent).%OpenId(tRS.%GetData(1))
    If '$IsObject(tEvent) Return tResult
    Set tStatus = tEvent.EventStatus
    Set tOK = $$$ISOK(tStatus)
    Set tResult = {"found": true, "id": (+tEvent.%Id()), "size": (tEvent.CubeSize), "ok": (tOK), "codes": ($Select(tOK: "", 1: $System.Status.GetErrorCodes(tStatus))), "message": ($Select(tOK: "", 1: $System.Status.GetOneStatusText(tStatus)))}
    Return tResult
}

/// Creates an instance of <var>class</var> and calls its <var>method</var> (no arguments, returning
/// a status), up to <var>maxAttempts</var> times. A status whose error numbers include the lock
/// error 20005 is retried after <var>pauseSeconds</var>; any other status or error is returned at
/// once. <var>attempts</var> returns how many calls were made. When every attempt hit the lock the
/// status says so in plain words and ends with the last attempt's own text, closed with a period so
/// that a caller can add a sentence. The product call this makes falls under its caller's exception:
/// (c) when <method>BuildProductCubes</method> calls it.
ClassMethod RetryOnLock(class As %String, method As %String, maxAttempts As %Integer, pauseSeconds As %Integer, Output attempts As %Integer) As %Status
{
    Set attempts = 0
    Set tSC = $$$OK
    While attempts < maxAttempts {
        Set attempts = attempts + 1
        Try {
            Set tObj = $ClassMethod(class, "%New")
            Set tSC = $Method(tObj, method)
        } Catch ex {
            Set tSC = ex.AsStatus()
        }
        If $$$ISOK(tSC) Return tSC
        If ("," _ $System.Status.GetErrorCodes(tSC) _ ",") '[ ("," _ ..#LOCKERROR _ ",") Return tSC
        If attempts < maxAttempts Hang pauseSeconds
    }
    Set tText = $System.Status.GetOneStatusText(tSC)
    Return $$$ERROR($$$GeneralError, "The cube build " _ class _ ":" _ method _ " was locked on all " _ maxAttempts _ " attempts, " _ pauseSeconds _ " seconds apart; the last attempt said: " _ tText _ $Select($Extract(tText, *) = ".": "", 1: "."))
}

/// Exception (h), production configuration: makes the production hold what <var>list</var> says
/// (the dynamic object <method>OcuRush.Install.ProductionItems.List</method> returns). Adds each
/// item of <b>items</b> that is missing, with its pool size and settings, and sets each of its
/// settings on an item that is there; sets each <b>shipped</b> setting on the product's item of
/// that name (a status naming the item when it is not there). The change goes through
/// <class>Ens.Config.Production</class> and <class>Ens.Config.Item</class> only; the production class
/// is not edited. <var>changes</var> returns a dynamic array of plain-words entries, one per item
/// added ("added OcuRush Workflow") or setting changed ("Queue Issue Analysis Adapter CallInterval
/// 30 -> 1"), empty when nothing changed. Saves, and updates the production when it is running,
/// only when something changed. Output of the product's calls is captured and discarded. A compile of
/// the production class reloads its configuration from the class and drops these changes; calling
/// this again puts them back.
ClassMethod EnsureProductionItems(list As %DynamicObject, Output changes As %DynamicArray) As %Status
{
    Set changes = []
    Set tSC = $$$OK
    Set tCapture = ..CaptureStart()
    Try {
        Set tProd = ##class(Ens.Config.Production).%OpenId(..#PRODUCTION, , .tSC)
        $$$ThrowOnError(tSC)
        If '$IsObject(tProd) $$$ThrowStatus($$$ERROR($$$GeneralError, "The production " _ ..#PRODUCTION _ " was not found."))
        Set tIter = list.items.%GetIterator()
        While tIter.%GetNext(, .tSpec) {
            Set tItem = ..FindItem(tProd, tSpec.name)
            Set tNew = '$IsObject(tItem)
            If tNew {
                Set tItem = ##class(Ens.Config.Item).%New()
                Set tItem.Production = tProd
                Set tItem.Name = tSpec.name
                Set tItem.ClassName = tSpec.className
                Set tItem.PoolSize = tSpec.%Get("poolSize", 1)
                Set tItem.Enabled = 1
                $$$ThrowOnError(tProd.Items.Insert(tItem))
                Do changes.%Push("added " _ tSpec.name)
            }
            Set tSettingList = $Select(tSpec.%IsDefined("settings"): tSpec.settings, 1: [])
            Set tSettings = tSettingList.%GetIterator()
            While tSettings.%GetNext(, .tSetting) {
                If ..SetItemSetting(tItem, tSetting.target, tSetting.name, tSetting.value, .tOld), 'tNew {
                    Do changes.%Push(tSpec.name _ " " _ tSetting.target _ " " _ tSetting.name _ " " _ tOld _ " -> " _ tSetting.value)
                }
            }
        }
        Set tIter = list.shipped.%GetIterator()
        While tIter.%GetNext(, .tSpec) {
            Set tItem = ..FindItem(tProd, tSpec.item)
            If '$IsObject(tItem) {
                $$$ThrowStatus($$$ERROR($$$GeneralError, "The production " _ ..#PRODUCTION _ " has no item named '" _ tSpec.item _ "', so its setting " _ tSpec.name _ " cannot be set."))
            }
            If ..SetItemSetting(tItem, tSpec.target, tSpec.name, tSpec.value, .tOld) {
                Do changes.%Push(tSpec.item _ " " _ tSpec.target _ " " _ tSpec.name _ " " _ tOld _ " -> " _ tSpec.value)
            }
        }
        If changes.%Size() {
            $$$ThrowOnError(tProd.%Save())
            If ##class(Ens.Director).IsProductionRunning() {
                $$$ThrowOnError(##class(Ens.Director).UpdateProduction(30))
            }
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (h), a read of the production configuration: the items of the production as a dynamic
/// array of objects with <b>name</b>, <b>className</b>, <b>poolSize</b>, <b>enabled</b> and
/// <b>settings</b> (an array of objects with <b>target</b>, <b>name</b> and <b>value</b>), as saved
/// in the configuration tables. Empty when the production is not found.
ClassMethod ProductionItems() As %DynamicArray
{
    Set tResult = []
    Set tProd = ##class(Ens.Config.Production).%OpenId(..#PRODUCTION)
    If '$IsObject(tProd) Return tResult
    For i = 1:1:tProd.Items.Count() {
        Set tItem = tProd.Items.GetAt(i)
        Set tSettings = []
        For j = 1:1:tItem.Settings.Count() {
            Set tSetting = tItem.Settings.GetAt(j)
            Do tSettings.%Push({"target": (tSetting.Target), "name": (tSetting.Name), "value": (tSetting.Value)})
        }
        Set tEntry = {"name": (tItem.Name), "className": (tItem.ClassName), "poolSize": (+tItem.PoolSize), "settings": (tSettings)}
        Do tEntry.%Set("enabled", tItem.Enabled, "boolean")
        Do tResult.%Push(tEntry)
    }
    Return tResult
}

/// Exception (h), production configuration: stops the production (up to 60 seconds, then forced),
/// starts it again and waits up to 60 seconds until it is running. Output of the product's calls
/// is captured and discarded.
ClassMethod RestartProduction() As %Status
{
    Set tSC = $$$OK
    Set tCapture = ..CaptureStart()
    Try {
        $$$ThrowOnError(##class(Ens.Director).StopProduction(60, 1))
        $$$ThrowOnError(##class(Ens.Director).StartProduction(..#PRODUCTION))
        Set tEnd = $ZHorolog + 60
        While '##class(Ens.Director).IsProductionRunning() {
            If $ZHorolog > tEnd {
                $$$ThrowStatus($$$ERROR($$$GeneralError, "The production " _ ..#PRODUCTION _ " was not running 60 seconds after it was started."))
            }
            Hang 1
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (h), a read of the production configuration: the time the production was last started
/// (UTC text), or "" when it never was. It changes with every start.
ClassMethod ProductionStartedAt() As %String
{
    Return $Get(^Ens.Configuration("csp", "Activity", ..#PRODUCTION, "started"))
}

/// Exception (h), a read of the production configuration: 1 when the workflow role
/// <var>name</var> exists. The workflow operation creates its role when it starts.
ClassMethod WorkflowRoleExists(name As %String) As %Boolean
{
    Return ''##class(EnsLib.Workflow.RoleDefinition).%ExistsId(name)
}

/// Exception (h), production configuration: the item named <var>name</var> of <var>prod</var>
/// (an <class>Ens.Config.Production</class>), or "" when it has none.
ClassMethod FindItem(prod As Ens.Config.Production, name As %String) As Ens.Config.Item [ Private ]
{
    For i = 1:1:prod.Items.Count() {
        Set tItem = prod.Items.GetAt(i)
        If tItem.Name = name Return tItem
    }
    Return ""
}

/// Exception (h), production configuration: sets the setting <var>name</var> of <var>target</var>
/// on <var>item</var> (an <class>Ens.Config.Item</class>) to <var>value</var>, adding it when the item has
/// none. Returns 1 when that changed anything; <var>old</var> returns the earlier value, or "unset".
ClassMethod SetItemSetting(item As Ens.Config.Item, target As %String, name As %String, value As %String, Output old As %String) As %Boolean [ Private ]
{
    Set tSetting = item.FindSettingByName(name, target)
    If $IsObject(tSetting) {
        Set old = tSetting.Value
        If old = value Return 0
        Set tSetting.Value = value
        Return 1
    }
    Set old = "unset"
    Set tSetting = ##class(Ens.Config.Setting).%New()
    Set tSetting.Target = target
    Set tSetting.Name = name
    Set tSetting.Value = value
    $$$ThrowOnError(item.Settings.Insert(tSetting))
    Return 1
}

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
    Return (resources '= ..#PLAYERRESOURCES) || (grantedRoles '= "")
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
        If '##class(Security.Roles).Exists(..#PLAYERROLE) {
            Set tSC = ##class(Security.Roles).Create(..#PLAYERROLE, "The role of OcuRush's web applications", ..#PLAYERRESOURCES)
            If $$$ISOK(tSC) Set changed = 1
        } Else {
            Set tSC = ##class(Security.Roles).Get(..#PLAYERROLE, .tProps)
            If $$$ISOK(tSC), ..PlayerRoleDiffers($Get(tProps("Resources")), $Get(tProps("GrantedRoles"))) {
                Set tNewProps("Resources") = ..#PLAYERRESOURCES
                Set tNewProps("GrantedRoles") = ""
                Set tSC = ##class(Security.Roles).Modify(..#PLAYERROLE, .tNewProps)
                If $$$ISOK(tSC) Set changed = 1
            }
        }
    } Catch ex {
        Set $NAMESPACE = tNs
        Set tSC = ex.AsStatus()
    }
    Set $NAMESPACE = tNs
    Return tSC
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
        Set $NAMESPACE = "%SYS"
        If '##class(Security.Applications).Exists(name) {
            Set tCreate = ""
            Merge tCreate = tWant
            Set tCreate("Description") = "OcuRush"
            Set tSC = ##class(Security.Applications).Create(name, .tCreate)
            If $$$ISOK(tSC) Set changed = 1
        } Else {
            Set tSC = ##class(Security.Applications).Get(name, .tProps)
            If $$$ISOK(tSC) {
                Set tKey = "", tDiffers = 0
                For {
                    Set tKey = $Order(tWant(tKey))
                    Quit:tKey=""
                    If $Get(tProps(tKey)) '= tWant(tKey) Set tDiffers = 1
                }
                If $Get(tProps("Resource")) '= "" Set tDiffers = 1, tWant("Resource") = ""
                If tDiffers {
                    Set tSC = ##class(Security.Applications).Modify(name, .tWant)
                    If $$$ISOK(tSC) Set changed = 1
                }
            }
        }
    } Catch ex {
        Set $NAMESPACE = tNs
        Set tSC = ex.AsStatus()
    }
    Set $NAMESPACE = tNs
    Return tSC
}

/// Exception (i), a read of the security setup: the web application <var>name</var> as a dynamic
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

/// Exception (i), a read of the security setup: the resources of the role <var>name</var> as the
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

/// Exception (h), production configuration, <b>test support</b>: sets the shipped value 30 on the
/// <b>CallInterval</b> setting of the Adapter of the item <b>Queue Issue Analysis</b> in the saved
/// configuration and saves it, without updating the production, so a running host keeps its job and a
/// test can show <method>EnsureProductionItems</method> repairs the drift. Never part of an install.
ClassMethod DriftQueueAnalysisInterval() As %Status
{
    Set tSC = $$$OK
    Set tCapture = ..CaptureStart()
    Try {
        Set tProd = ##class(Ens.Config.Production).%OpenId(..#PRODUCTION, , .tSC)
        $$$ThrowOnError(tSC)
        If '$IsObject(tProd) $$$ThrowStatus($$$ERROR($$$GeneralError, "The production " _ ..#PRODUCTION _ " was not found."))
        Set tItem = ..FindItem(tProd, "Queue Issue Analysis")
        If '$IsObject(tItem) $$$ThrowStatus($$$ERROR($$$GeneralError, "The production " _ ..#PRODUCTION _ " has no item named 'Queue Issue Analysis'."))
        Do ..SetItemSetting(tItem, "Adapter", "CallInterval", 30)
        $$$ThrowOnError(tProd.%Save())
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (h), a read of the running production: the job numbers that <b>Ens.Job:Enumerate</b>
/// lists for the item <var>name</var> and marks <b>Alive</b> (the query also lists dead jobs, with their
/// old numbers, and jobs still starting, which have none), sorted as numbers and joined with commas; ""
/// when it lists none.
ClassMethod HostJobs(name As %String) As %String
{
    Set tRS = ##class(%ResultSet).%New("Ens.Job:Enumerate")
    Do tRS.Execute()
    While tRS.Next() {
        If (tRS.Get("ConfigName") = name) && (tRS.Get("State") = "Alive") && (tRS.Get("Job") '= "") Set tJobs(+tRS.Get("Job")) = ""
    }
    Set tText = "", tJob = ""
    For {
        Set tJob = $Order(tJobs(tJob))
        Quit:tJob=""
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tJob
    }
    Return tText
}

/// Exception (i), security setup: applies the properties <var>props</var> to the web application
/// (<var>kind</var> "application") or the role (<var>kind</var> "role") <var>name</var> with
/// <class>Security.Applications</class> or <class>Security.Roles</class> <b>Modify</b> in %SYS, and
/// returns to the caller's namespace on every path.
ClassMethod ModifyInSys(kind As %String, name As %String, ByRef props) As %Status [ Private ]
{
    Set tNs = $NAMESPACE, tSC = $$$OK
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        If kind = "role" {
            Set tSC = ##class(Security.Roles).Modify(name, .props)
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

/// Sends the current device's output to a temporary file; returns what
/// <method>CaptureStop</method> needs to undo it.
ClassMethod CaptureStart() As %List [ Private ]
{
    Set tFile = ##class(%File).TempFilename("txt")
    Set tIO = $IO
    Open tFile:"WS":5
    If '$Test Return $ListBuild(tIO, "")
    Use tFile
    Return $ListBuild(tIO, tFile)
}

/// Restores the device saved by <method>CaptureStart</method> and discards the captured output.
ClassMethod CaptureStop(capture As %List) [ Private ]
{
    Set tIO = $ListGet(capture, 1), tFile = $ListGet(capture, 2)
    If tFile = "" Return
    Use tIO
    Close tFile
    Do ##class(%File).Delete(tFile)
}

}
