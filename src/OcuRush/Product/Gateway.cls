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

/// The service user: the one account that signs in to the product's REST API (AD-13).
Parameter SERVICEUSER = "ocurushsvc";

/// The product roles of the service user, one per API the gateway calls: <b>scbi</b>, <b>scdata</b> and
/// <b>scmodel</b>. The user holds exactly these.
Parameter SERVICEROLES = "SC_SC_API_Analytics,SC_SC_API_CRUD,SC_SC_API_Datamodel_Admin";

/// The interoperability credential that holds the service user's name and password, and nothing else does.
Parameter CREDENTIAL = "OcuRushService";

/// The role that gives one credential read its access: exactly <parameter>CREDENTIALRESOURCES</parameter>
/// and no granted role. No user holds it; <method>ServiceCredential</method> adds it for one read.
Parameter CREDENTIALROLE = "OcuRushCredentialRead";

/// The resources of <parameter>CREDENTIALROLE</parameter>: read access to the database that holds the
/// stored credential passwords.
Parameter CREDENTIALRESOURCES = "%DB_SCSECONDARY:R";

/// The privileged routine application through which <method>ServiceCredential</method> adds
/// <parameter>CREDENTIALROLE</parameter>. It lists this class only.
Parameter CREDENTIALAPP = "OcuRushCredentialRead";

/// The host the product's REST API is called on: the instance itself.
Parameter HOST = "127.0.0.1";

/// The web server port of the instance, as the image fixes it inside the container.
Parameter PORT = 52773;

/// The seconds <method>Rest</method> waits for the product's answer.
Parameter TIMEOUT = 30;

/// The only path prefix <method>Rest</method> sends.
Parameter RESTPREFIX = "/api/SC/";

/// The path of the product's documented data model API, which <method>EnsureCustomObjects</method> calls.
Parameter MODELPATH = "/api/SC/scmodel/v1/";

/// The attributes the product adds to every custom object: <method>CustomObjectPlan</method> ignores them.
Parameter PRODUCTATTRIBUTES = "uid,recordCreatedTime,lastUpdatedTime";

/// The class whose <b>Record</b> writes the call log row of each request <method>Rest</method> sends. A test
/// double may name another.
Parameter CALLLOG = "OcuRush.Store.CallLog";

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

/// Creates an instance of <var>class</var> and calls its <var>method</var> (with <var>args</var>, returning
/// a status), up to <var>maxAttempts</var> times. A status whose error numbers include the lock
/// error 20005 is retried after <var>pauseSeconds</var>; any other status or error is returned at
/// once. <var>attempts</var> returns how many calls were made. When every attempt hit the lock the
/// status says so in plain words and ends with the last attempt's own text, closed with a period so
/// that a caller can add a sentence. The product call this makes falls under its caller's exception:
/// (c) when <method>BuildProductCubes</method> calls it, (d) when <method>BuildOwnCubes</method> does.
ClassMethod RetryOnLock(class As %String, method As %String, maxAttempts As %Integer, pauseSeconds As %Integer, Output attempts As %Integer, args...) As %Status
{
    Set attempts = 0
    Set tSC = $$$OK
    While attempts < maxAttempts {
        Set attempts = attempts + 1
        Try {
            Set tObj = $ClassMethod(class, "%New")
            Set tSC = $Method(tObj, method, args...)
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

/// Exception (d), building OcuRush's own cubes: builds each cube named in <var>cubes</var> (a dynamic
/// array of cube names, for example <b>OcuRushEventCube</b>) in order with <method>BuildOwnCube</method>,
/// retrying a build that loses its lock to another process (see <method>RetryOnLock</method>): up to
/// <var>maxAttempts</var> attempts per cube, <var>pauseSeconds</var> apart. <var>attempts</var> returns the most
/// attempts any one cube needed. <var>facts</var>, subscripted by cube name as listed, returns the fact count of
/// each cube's latest build. Stops at the first cube that fails; <var>failed</var> returns its name, "" when none
/// failed. Nothing is written to the current device.
ClassMethod BuildOwnCubes(cubes As %DynamicArray, maxAttempts As %Integer = 5, pauseSeconds As %Integer = 2, Output attempts As %Integer, Output facts, Output failed As %String) As %Status
{
    Kill facts
    Set attempts = 0, failed = ""
    Set tIter = cubes.%GetIterator()
    While tIter.%GetNext(, .tCube) {
        Set tSC = ..RetryOnLock($CLASSNAME(), "BuildOwnCube", maxAttempts, pauseSeconds, .tAttempts, tCube)
        If tAttempts > attempts Set attempts = tAttempts
        If $$$ISERR(tSC) {
            Set failed = tCube
            Return tSC
        }
        Set facts(tCube) = +..LatestCubeBuild(tCube).size
    }
    Return $$$OK
}

/// Exception (d), building OcuRush's own cubes: builds the cube <var>cube</var> once with
/// <b>%DeepSee.Utils.%BuildCube</b> (synchronously, no tracking output; what it prints is captured and
/// discarded) and reads the build row that build wrote (see <method>LatestCubeBuild</method>). Returns OK when
/// the build wrote a new row with an OK status. A row with an error status, a lost lock included, is
/// returned as that row's own status, so that <method>RetryOnLock</method> sees error 20005. A build that
/// wrote no new row is an error that says so, or the build's own error when it had one.
Method BuildOwnCube(cube As %String) As %Status
{
    Set tBefore = ..LatestCubeBuild(cube).%Get("id", 0)
    Set tCapture = ..CaptureStart()
    Try {
        Set tSC = ##class(%DeepSee.Utils).%BuildCube(cube, 0, 0)
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ..CaptureStop(tCapture)
    Set tRow = ..LatestCubeBuild(cube)
    If 'tRow.found || (tRow.id <= tBefore) {
        If $$$ISERR(tSC) Return tSC
        Return $$$ERROR($$$GeneralError, "The build of the cube " _ cube _ " wrote no build row to the cube event log.")
    }
    If tRow.ok Return tSC
    Set tEvent = ##class(%DeepSee.CubeManager.CubeEvent).%OpenId(tRow.id)
    If $IsObject(tEvent), $$$ISERR(tEvent.EventStatus) Return tEvent.EventStatus
    Return $$$ERROR($$$GeneralError, "The build of the cube " _ cube _ " did not finish: " _ tRow.message)
}

/// What <method>EnsureCustomObjects</method> has to do for the object <var>wanted</var> (an entry of
/// <method>OcuRush.Install.CustomObjects.List</method>) given <var>actual</var>: the answer of the product's
/// <b>GET objects/&lt;name&gt;</b>, or "" when the instance has no such object. Returns a dynamic object with
/// <b>action</b> (<b>create</b> when the object is absent, <b>mismatch</b> when it has a problem that a call cannot
/// fix, <b>add</b> when only listed attributes are missing, else <b>unchanged</b>), <b>add</b> (the listed
/// attributes the instance lacks, in list order; all of them for <b>create</b>) and <b>problems</b> (plain words,
/// one per listed attribute whose type, maximum length or required flag differs, and one per custom
/// attribute that the list does not have). The product's own attributes (<parameter>PRODUCTATTRIBUTES</parameter>
/// and any the product marks as not custom), the descriptions and the scale of a Numeric are not compared. The
/// required flag (true or false, or 1 or 0) and the maximum length (a number or a string) are normalized first.
/// Makes no product call.
ClassMethod CustomObjectPlan(wanted As %DynamicObject, actual) As %DynamicObject
{
    Set tPlan = {"action": "unchanged", "add": [], "problems": []}
    If '$IsObject(actual) {
        Set tPlan.action = "create"
        Set tIter = wanted.attributes.%GetIterator()
        While tIter.%GetNext(, .tAttr) {
            Do tPlan.add.%Push(tAttr)
        }
        Return tPlan
    }
    Set tIter = actual.attributes.%GetIterator()
    While tIter.%GetNext(, .tHave) {
        If '..ProductAttribute(tHave) Set tActual(tHave.name) = tHave
    }
    Set tIter = wanted.attributes.%GetIterator()
    While tIter.%GetNext(, .tAttr) {
        Set tName = tAttr.name
        Set tListed(tName) = ""
        If '$Data(tActual(tName)) {
            Do tPlan.add.%Push(tAttr)
            Continue
        }
        Set tHave = ..AttributeText(tActual(tName)), tWant = ..AttributeText(tAttr)
        If tHave '= tWant Do tPlan.problems.%Push("attribute " _ tName _ " is " _ tHave _ " on the instance but " _ tWant _ " in the list")
    }
    Set tName = ""
    For {
        Set tName = $Order(tActual(tName))
        Quit:tName=""
        If '$Data(tListed(tName)) Do tPlan.problems.%Push("attribute " _ tName _ " is " _ ..AttributeText(tActual(tName)) _ " on the instance but not in the list")
    }
    If tPlan.problems.%Size() {
        Set tPlan.action = "mismatch"
    } ElseIf tPlan.add.%Size() {
        Set tPlan.action = "add"
    }
    Return tPlan
}

/// 1 when <var>attr</var> (an attribute of the product's answer) is one the product adds itself.
/// Makes no product call.
ClassMethod ProductAttribute(attr As %DynamicObject) As %Boolean [ Private ]
{
    If ("," _ ..#PRODUCTATTRIBUTES _ ",") [ ("," _ attr.name _ ",") Return 1
    Return attr.%IsDefined("isCustom") && 'attr.isCustom
}

/// The type, the maximum length of a String and the required flag of <var>attr</var> in plain words, for
/// example <b>String(16), required</b>, after normalizing the forms the product and the list use. Makes no
/// product call.
ClassMethod AttributeText(attr As %DynamicObject) As %String [ Private ]
{
    Set tType = attr.dataType
    If tType = "String" Set tType = tType _ "(" _ +attr.maxLength _ ")"
    Set tRequired = attr.required
    Return tType _ ", " _ $Select((tRequired = 1) || ($ZConvert(tRequired, "L") = "true"): "required", 1: "optional")
}

/// Makes the product hold the custom objects <var>objects</var> (the <b>objects</b> of
/// <method>OcuRush.Install.CustomObjects.List</method>) through the documented data model API, with
/// <method>Rest</method> as the service user, and nothing else: no in-process product call. It reads the
/// object list and each listed object that exists, plans every object (<method>CustomObjectPlan</method>) and
/// sends nothing when any object has a problem a call cannot fix: the status then names every such object and
/// attribute, and <var>stoppedOn</var> returns the words that name the object, for the caller's message. Otherwise
/// it creates each absent object with its attributes (<b>POST objects</b>) and adds each missing attribute of an
/// existing object (<b>POST attributes/&lt;name&gt;</b>), and reads each changed object again; one that still
/// differs from the list is an error. It never changes or removes an attribute or an object. <var>changes</var>
/// returns a dynamic array of <b>created &lt;Object&gt;</b> and <b>added &lt;Object&gt;.&lt;attribute&gt;</b>
/// entries, empty when nothing changed. A call that fails stops the method with that call's own status, once.
ClassMethod EnsureCustomObjects(objects As %DynamicArray, Output changes As %DynamicArray, Output stoppedOn As %String) As %Status
{
    Set changes = [], stoppedOn = ""
    Set tSC = ..Rest("GET", ..#MODELPATH _ "objects", , .tList)
    If $$$ISERR(tSC) Return tSC
    If '$IsObject(tList) || 'tList.%IsA("%Library.DynamicArray") {
        Return $$$ERROR($$$GeneralError, "The product's list of objects is not a JSON array.")
    }
    Set tIter = tList.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tExists(tEntry.objectName) = ""
    }
    Set tCount = 0, tBad = 0
    Set tIter = objects.%GetIterator()
    While tIter.%GetNext(, .tWanted) {
        Set tName = tWanted.objectName, tActual = ""
        If $Data(tExists(tName)) {
            Set tSC = ..Rest("GET", ..#MODELPATH _ "objects/" _ tName, , .tActual)
            If $$$ISERR(tSC) Return tSC
        }
        Set tCount = tCount + 1
        Set tWantedList(tCount) = tWanted
        Set tPlan(tCount) = ..CustomObjectPlan(tWanted, tActual)
        If tPlan(tCount).action = "mismatch" Set tBad = tBad + 1
    }
    If tBad {
        Set tText = "", tNames = ""
        For i = 1:1:tCount {
            If tPlan(i).action '= "mismatch" Continue
            Set tName = tWantedList(i).objectName
            Set tNames = tNames _ $Select(tNames = "": "", 1: ", ") _ tName
            Set tProblems = "", tProblemIter = tPlan(i).problems.%GetIterator()
            While tProblemIter.%GetNext(, .tProblem) {
                Set tProblems = tProblems _ $Select(tProblems = "": "", 1: "; ") _ tProblem
            }
            Set tText = tText _ $Select(tText = "": "", 1: "; ") _ $Select(tBad > 1: tName _ ": ", 1: "") _ tProblems
        }
        Set stoppedOn = $Select(tBad = 1: "the custom object ", 1: "the custom objects ") _ tNames
        Return $$$ERROR($$$GeneralError, tText _ "; custom objects cannot be changed, so the install stops. Remove the instance and install again.")
    }
    For i = 1:1:tCount {
        Set tWanted = tWantedList(i), tName = tWanted.objectName, tAction = tPlan(i).action
        If tAction = "unchanged" Continue
        If tAction = "create" {
            Set tSC = ..Rest("POST", ..#MODELPATH _ "objects", tWanted)
            If $$$ISERR(tSC) {
                Set stoppedOn = "the custom object " _ tName
                Return tSC
            }
            Do changes.%Push("created " _ tName)
        } Else {
            Set tAddIter = tPlan(i).add.%GetIterator()
            While tAddIter.%GetNext(, .tAttr) {
                Set tSC = ..Rest("POST", ..#MODELPATH _ "attributes/" _ tName, tAttr)
                If $$$ISERR(tSC) {
                    Set stoppedOn = "the custom object " _ tName _ ", attribute " _ tAttr.name
                    Return tSC
                }
                Do changes.%Push("added " _ tName _ "." _ tAttr.name)
            }
        }
        Set tSC = ..Rest("GET", ..#MODELPATH _ "objects/" _ tName, , .tNow)
        If $$$ISERR(tSC) {
            Set stoppedOn = "the custom object " _ tName
            Return tSC
        }
        Set tAfter = ..CustomObjectPlan(tWanted, tNow)
        If tAfter.action '= "unchanged" {
            Set stoppedOn = "the custom object " _ tName
            Set tText = "", tProblemIter = tAfter.problems.%GetIterator()
            While tProblemIter.%GetNext(, .tProblem) {
                Set tText = tText _ $Select(tText = "": "", 1: "; ") _ tProblem
            }
            Set tAddIter = tAfter.add.%GetIterator()
            While tAddIter.%GetNext(, .tAttr) {
                Set tText = tText _ $Select(tText = "": "", 1: "; ") _ "attribute " _ tAttr.name _ " is missing"
            }
            Return $$$ERROR($$$GeneralError, "The product's answer for " _ tName _ " still differs from the list after the change: " _ tText _ ".")
        }
    }
    Return $$$OK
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

/// Exception (h), a read of the production configuration, <b>test support</b>: the items of the production as a dynamic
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

/// Exception (h), production configuration, <b>test support</b>: stops the production (up to 60 seconds, then forced),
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

/// Exception (h), a read of the production configuration, <b>test support</b>: the time the production was last started
/// (UTC text), or "" when it never was. It changes with every start.
ClassMethod ProductionStartedAt() As %String
{
    Return $Get(^Ens.Configuration("csp", "Activity", ..#PRODUCTION, "started"))
}

/// Exception (h), a read of the production configuration, <b>test support</b>: 1 when the workflow role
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

/// Exception (h), a read of the running production, <b>test support</b>: the job numbers that <b>Ens.Job:Enumerate</b>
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

/// Exception (i), security setup and the service user's credential: makes the service user
/// <parameter>SERVICEUSER</parameter> exist, enabled, with no forced password change, a password that
/// never expires, exactly the roles <parameter>SERVICEROLES</parameter> and a new random password of 32
/// letters and digits. Makes the role <parameter>CREDENTIALROLE</parameter> (exactly
/// <parameter>CREDENTIALRESOURCES</parameter>, no granted role) and the privileged routine application
/// <parameter>CREDENTIALAPP</parameter> that lists this class and gives that role. Stores the user name and the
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

/// The database resource the credential read needs: the resource of <parameter>CREDENTIALRESOURCES</parameter>,
/// without its permission. Makes no product call.
ClassMethod CredentialResource() As %String [ Private ]
{
    Return $Piece(..#CREDENTIALRESOURCES, ":", 1)
}

/// Exception (i), security setup: makes the service user as <method>EnsureServiceUser</method> describes
/// it, with the password <var>password</var>. Switches to %SYS and back.
ClassMethod EnsureUserInSys(password As %String) As %Status [ Private ]
{
    Set tNs = $NAMESPACE, tSC = $$$OK
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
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

/// Exception (i), the service user's credential: returns the user name in <var>user</var> and the password
/// in <var>password</var> of the credential <parameter>CREDENTIAL</parameter>. The only place the credential's
/// password is read, and the only method that adds a role. The password is stored in a database that the roles
/// of an unauthenticated web application do not read, so when the process cannot read it the method adds
/// <parameter>CREDENTIALROLE</parameter> through the privileged routine application <parameter>CREDENTIALAPP</parameter>.
/// The added role ends when this method returns, on every path: the caller's roles are the same before and after.
ClassMethod ServiceCredential(Output user As %String, Output password As %String) As %Status [ Private ]
{
    Set user = "", password = ""
    New $ROLES
    Try {
        If '$System.Security.Check(..CredentialResource(), "READ") {
            $$$ThrowOnError($System.Security.AddRoles(..#CREDENTIALAPP))
        }
        Set tCredential = ##class(Ens.Config.Credentials).%OpenId(..#CREDENTIAL)
        If '$IsObject(tCredential) {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "The credential " _ ..#CREDENTIAL _ " does not exist; the install makes it."))
        }
        Set user = tCredential.Username
        Set password = tCredential.Password
        If (user = "") || (password = "") {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "The credential " _ ..#CREDENTIAL _ " could not be read: its user name or password is empty."))
        }
    } Catch ex {
        Set user = "", password = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// Sends the request <var>method</var> <var>path</var> to the product's documented REST API on
/// <parameter>HOST</parameter>:<parameter>PORT</parameter>, signed in as <parameter>SERVICEUSER</parameter> from its
/// credential, and returns the parsed JSON answer in <var>reply</var> (<b>%DynamicAbstractObject</b>; "" when
/// the answer has no body). <var>path</var> must start with <parameter>RESTPREFIX</parameter>, else nothing is
/// sent and no row is written. <var>body</var> (a dynamic object or array) is sent as JSON when given.
/// <var>context</var> (a dynamic object) may hold <b>run</b>, <b>day</b> and <b>eventUid</b>, which go to
/// the call log unchanged. Refuses, before it sends anything and without a row, arguments <method>Refusal</method>
/// names. Writes one <class>OcuRush.Store.CallLog</class> row for every request it sends,
/// with HTTP status 0 when no answer came. A status other than 2xx, and a failure to reach the product, come
/// back as an error status in plain words that names the method and path, and holds the product's own
/// message once. Writes nothing to the current device.
ClassMethod Rest(method As %String, path As %String, body As %DynamicAbstractObject = "", Output reply, context As %DynamicObject = "") As %Status
{
    Set reply = ""
    Set tMethod = $ZConvert(method, "U")
    Set tRefusal = ..Refusal(tMethod, path, body, context)
    If tRefusal '= "" Return $$$ERROR($$$GeneralError, tRefusal _ " Nothing was sent.")
    Set tSC = ..ServiceCredential(.tUser, .tPassword)
    If $$$ISERR(tSC) Return tSC
    Set tRun = "", tDay = "", tUid = ""
    If context '= "" {
        Set tRun = context.%Get("run"), tDay = context.%Get("day"), tUid = context.%Get("eventUid")
    }
    Set tRequest = ##class(%Net.HttpRequest).%New()
    Set tRequest.Server = ..#HOST
    Set tRequest.Port = ..#PORT
    Set tRequest.Timeout = ..#TIMEOUT
    Set tRequest.Username = tUser
    Set tRequest.Password = tPassword
    Set tRequest.Https = 0
    Set tRequest.FollowRedirect = 0
    If body '= "" {
        Set tRequest.ContentType = "application/json"
        Set tRequest.ContentCharset = "UTF-8"
        Set tRequest.EntityBody = ##class(%Stream.TmpCharacter).%New()
        Do tRequest.EntityBody.Write(body.%ToJSON())
    }
    Set tStatus = 0, tReply = "", tMs = 0
    Set tCapture = ..CaptureStart()
    Set tStart = $ZHorolog
    Try {
        Set tSC = tRequest.Send(tMethod, path)
        Set tMs = $Number(($ZHorolog - tStart) * 1000, 1)
        If $$$ISOK(tSC) {
            Set tStatus = +tRequest.HttpResponse.StatusCode
            Set tSC = ..ReadReply(tRequest.HttpResponse.Data, .tReply)
            If ($$$ISERR(tSC)) && (tStatus >= 200) && (tStatus < 300) {
                Set tSC = $$$ERROR($$$GeneralError, "The product answered " _ tMethod _ " " _ path _ " with HTTP " _ tStatus _ " but its answer is not JSON: " _ ..ProductMessage($System.Status.GetOneStatusText(tSC)))
            } ElseIf (tStatus < 200) || (tStatus > 299) {
                Set tSC = $$$ERROR($$$GeneralError, ..ErrorText(tMethod, path, tStatus, tReply))
            }
        } Else {
            Set tStatus = 0
            Set tSC = $$$ERROR($$$GeneralError, "The product at " _ ..#HOST _ ":" _ ..#PORT _ " did not answer " _ tMethod _ " " _ path _ ": " _ ..ProductMessage($System.Status.GetOneStatusText(tSC)))
        }
    } Catch ex {
        Set tMs = $Number(($ZHorolog - tStart) * 1000, 1)
        Set tStatus = 0
        Set tSC = $$$ERROR($$$GeneralError, "The product at " _ ..#HOST _ ":" _ ..#PORT _ " did not answer " _ tMethod _ " " _ path _ ": " _ ..ProductMessage(ex.DisplayString()))
    }
    Do ..CaptureStop(tCapture)
    Set tLog = $ClassMethod(..#CALLLOG, "Record", tMethod, path, tStatus, tMs, tRun, tDay, tUid)
    If $$$ISOK(tSC) {
        If $$$ISERR(tLog) Return $$$ERROR($$$GeneralError, "The call " _ tMethod _ " " _ path _ " worked but its call log row was not written: " _ ..ProductMessage($System.Status.GetOneStatusText(tLog)))
        Set reply = tReply
    } ElseIf $$$ISERR(tLog) {
        Return $$$ERROR($$$GeneralError, ..ProductMessage($System.Status.GetOneStatusText(tSC)) _ " Its call log row was not written either: " _ ..ProductMessage($System.Status.GetOneStatusText(tLog)))
    }
    Return tSC
}

/// The reason <method>Rest</method> sends nothing for these arguments, or "" when it sends them: a method other
/// than GET, POST, PUT, PATCH or DELETE; a <var>path</var> that does not start with <parameter>RESTPREFIX</parameter>,
/// is longer than the call log keeps, or holds a space, a control character, a backslash, a <b>#</b> or two dots
/// in a row (<b>..</b>, also as <b>%2e</b>); a <var>body</var> that is neither "" nor a dynamic object or array; a
/// <var>context</var> that is neither "" nor a dynamic object, or whose <b>run</b> or <b>day</b> is not a whole
/// number or whose <b>eventUid</b> is longer than the call log keeps. Makes no product call.
ClassMethod Refusal(method As %String, path As %String, body, context) As %String [ Private ]
{
    If '$ListFind($ListBuild("GET", "POST", "PUT", "PATCH", "DELETE"), method) {
        Return "The method '" _ method _ "' is not one the gateway sends."
    }
    If ($Extract(path, 1, $Length(..#RESTPREFIX)) '= ..#RESTPREFIX) || ($Length(path) > 2000) || (path ? .E1C.E) || (path [ " ") || (path [ "\") || (path [ "#") || ($ZConvert(path, "L") [ "%2e") || (path [ "..") {
        Return "The gateway sends only paths that start " _ ..#RESTPREFIX _ ", are at most 2000 characters and hold no space, control character, backslash, # or two dots in a row, so '" _ $Extract(path, 1, 200) _ "' was refused."
    }
    If (body '= "") && ('$IsObject(body) || 'body.%IsA("%Library.DynamicAbstractObject")) {
        Return "The body must be a dynamic object or array."
    }
    If context '= "" {
        If '$IsObject(context) || 'context.%IsA("%Library.DynamicObject") Return "The context must be a dynamic object."
        For tKey = "run", "day" {
            Set tValue = context.%Get(tKey)
            If (tValue '= "") && (tValue '? 1.N) Return "The context's " _ tKey _ " must be a whole number."
        }
        If $Length(context.%Get("eventUid")) > 200 Return "The context's eventUid is longer than 200 characters."
    }
    Return ""
}

/// Reads the answer body <var>stream</var> into <var>reply</var>: the parsed JSON, or "" when the body is
/// empty. Returns an error status when the body is not JSON; <var>reply</var> is "" then.
ClassMethod ReadReply(stream As %Stream.Object, Output reply) As %Status [ Private ]
{
    Set reply = ""
    If '$IsObject(stream) || (stream.Size = 0) Return $$$OK
    Try {
        Do stream.Rewind()
        Set reply = {}.%FromJSON(stream)
    } Catch ex {
        Set reply = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The plain words for an answer with HTTP status <var>status</var> to <var>method</var> <var>path</var>:
/// they name all three and hold the product's <b>Message</b> (read from <var>reply</var>) once. Makes no
/// product call.
ClassMethod ErrorText(method As %String, path As %String, status As %Integer, reply) As %String
{
    Set tMessage = ""
    If $IsObject(reply), reply.%IsA("%Library.DynamicObject") {
        Set tMessage = reply.%Get("Message")
        If $IsObject(tMessage) Set tMessage = ""
    }
    Set tMessage = ..ProductMessage(tMessage)
    Set tText = "The product answered " _ method _ " " _ path _ " with HTTP " _ status
    Return tText _ $Select(tMessage = "": " and no message.", 1: ": " _ tMessage)
}

/// <var>text</var> without any leading <b>ERROR #n: </b> prefixes, so that wrapping a product message in
/// a new status does not show the prefix twice. Makes no product call.
ClassMethod ProductMessage(text As %String) As %String
{
    While text ? 1"ERROR #"1.N1": ".E {
        Set text = $Piece(text, ": ", 2, *)
    }
    Return text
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

/// Exception (i), <b>test support</b>: 1 when the service credential's current password occurs in
/// <var>text</var>, 0 when it does not, and -1 when the credential cannot be read, so nothing was searched.
/// Never returns or prints the password.
ClassMethod SecretIn(text As %String) As %Integer
{
    If $$$ISERR(..ServiceCredential(.tUser, .tPassword)) || (tPassword = "") Return -1
    Return ..Contains(text, tPassword)
}

/// 1 when <var>text</var> holds <var>password</var>, else 0. Makes no product call.
ClassMethod Contains(text As %String, password As %String) As %Boolean [ Private ]
{
    Return ''$Find(text, password)
}

/// Exception (i), <b>test support</b>: 1 when the search <method>SecretIn</method> makes finds the credential's
/// password in a text that holds it and does not find it in a text that holds only its first 31 characters; else 0. Never returns or
/// prints the password.
ClassMethod SearchControl() As %Boolean
{
    If $$$ISERR(..ServiceCredential(.tUser, .tPassword)) || (tPassword = "") Return 0
    Return ..Contains("log: " _ tPassword _ " end", tPassword) && '..Contains("log: " _ $Extract(tPassword, 1, 31) _ " end", tPassword)
}

/// Exception (i), <b>test support</b>: runs <method>ServiceCredential</method> in this process and returns a
/// dynamic object with <b>read</b> (a password came back), <b>rolesBefore</b>, <b>rolesAfter</b> (the
/// process's roles before the read and after it) and <b>canReadAfter</b> (1 when the process can read
/// <parameter>CREDENTIALRESOURCES</parameter>' database after the read). Never returns the password.
ClassMethod CredentialReadProbe() As %DynamicObject
{
    Set tBefore = $ROLES
    Set tSC = ..ServiceCredential(.tUser, .tPassword)
    Set tResult = {"read": (tPassword '= ""), "status": ($Select($$$ISOK(tSC): "", 1: $System.Status.GetOneStatusText(tSC))), "rolesBefore": (tBefore), "rolesAfter": ($ROLES), "canReadAfter": (''$System.Security.Check(..CredentialResource(), "READ"))}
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
