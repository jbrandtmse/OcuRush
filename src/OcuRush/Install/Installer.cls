/// The one install entry (AD-15): <method>Run</method> loads and compiles OcuRush's classes from
/// the installed source, then runs the install steps in order. Docker's build, the IPM
/// module and the test stacks call only this. Only this class has to be compiled before
/// <method>Run</method> is called; it refers to every other OcuRush class by name at run time.
Class OcuRush.Install.Installer Extends %RegisteredObject
{

/// The install profiles.
Parameter PROFILES = "local,demo,test";

/// The step methods, in the order they run (AD-15): the custom objects come after the kit load, the
/// cube classes over them after the objects, and the production after the cubes. Each is a class method
/// taking (root, profile) and returning a status. A story that adds a step inserts its name at AD-15's position.
Parameter STEPS = "StepConfig,StepServiceUser,StepEnableBI,StepFetchKit,StepLoadKit,StepCustomObjects,StepLateCubes,StepProduction,StepWebApps";

/// The source folder, under <b>root</b>/src/OcuRush/, that the package compile leaves out: the cube
/// classes over the custom objects, which compile only once the objects exist (<method>StepLateCubes</method>).
Parameter LATE = "BI/Late";

/// This class's own file, relative to <b>root</b>/src/OcuRush/; <method>Run</method> compiles it
/// before it starts, so the class load leaves it out.
Parameter SELF = "Install/Installer.cls";

/// Installs OcuRush under <var>root</var> (a folder holding src/, content/ and web/) with
/// <var>profile</var> (local, demo or test). Returns a status whose text is plain words;
/// writes progress lines to the current device. Running it again is safe.
ClassMethod Run(root As %String, profile As %String) As %Status
{
    Try {
        Set tSC = ..Check(.root, profile)
        If $$$ISERR(tSC) Return tSC
        Write "Install: profile ", profile, ", root ", root, !
        Set tSC = ..LoadClasses(root)
        If $$$ISERR(tSC) Return tSC
        For i = 1:1:$Length(..#STEPS, ",") {
            Set tStep = $Piece(..#STEPS, ",", i)
            Set tSC = $ClassMethod($CLASSNAME(), tStep, root, profile)
            If $$$ISERR(tSC) Return tSC
        }
        Write "Install: done", !
    } Catch ex {
        Return $$$ERROR($$$GeneralError, "The install stopped on a runtime error: " _ ex.DisplayString())
    }
    Return $$$OK
}

/// Checks the arguments and puts <var>root</var> in its normal form (a folder name with a
/// trailing separator).
ClassMethod Check(ByRef root As %String, profile As %String) As %Status
{
    If $ListFind($ListFromString(..#PROFILES), profile) = 0 {
        Return $$$ERROR($$$GeneralError, "The profile '" _ profile _ "' is not one of: " _ $Replace(..#PROFILES, ",", ", ") _ ".")
    }
    Set root = ##class(%File).NormalizeDirectory(root)
    Set tSource = ##class(%File).NormalizeDirectory("src/OcuRush", root)
    If '##class(%File).DirectoryExists(tSource) {
        Return $$$ERROR($$$GeneralError, "The install root " _ root _ " has no src/OcuRush folder; expected the folder " _ tSource _ ".")
    }
    Return $$$OK
}

/// Fills <var>list</var> with the class files to load: <var>list</var> is the count and
/// <var>list</var>(n) is the nth file name relative to <var>root</var>/src/OcuRush/, with / separators,
/// sorted. With <var>late</var> 0 the late-compile folder and this class's own file are left out; with
/// <var>late</var> 1 only the files under the late-compile folder are listed.
ClassMethod ClassFiles(root As %String, Output list, late As %Boolean = 0) As %Status
{
    Kill list
    Set list = 0
    Set tSource = ##class(%File).NormalizeDirectory("src/OcuRush", ##class(%File).NormalizeDirectory(root))
    Do ..Walk(tSource, "", .list, late)
    Return $$$OK
}

/// Adds the class files under <var>dir</var> (named <var>rel</var> relative to the source folder) to <var>list</var>,
/// as <method>ClassFiles</method> selects them for <var>late</var>.
ClassMethod Walk(dir As %String, rel As %String, ByRef list, late As %Boolean) [ Private ]
{
    Set tRS = ##class(%ResultSet).%New("%File:FileSet")
    Do tRS.Execute(dir, "*", "Name", 1)
    While tRS.Next() {
        Set tName = tRS.Get("ItemName")
        Set tRel = rel _ tName
        If tRS.Get("Type") = "D" {
            If late || (tRel '= ..#LATE) Do ..Walk(##class(%File).NormalizeDirectory(tRS.Get("Name")), tRel _ "/", .list, late)
            Continue
        }
        If late '= ($Extract(tRel, 1, $Length(..#LATE) + 1) = (..#LATE _ "/")) Continue
        If ($ZConvert($Piece(tName, ".", *), "L") = "cls") && (tRel '= ..#SELF) {
            Set list = list + 1
            Set list(list) = tRel
        }
    }
}

/// Loads and compiles every class under <var>root</var>/src/OcuRush/ that <method>ClassFiles</method> lists for
/// <var>late</var>; <var>count</var> returns how many that is.
ClassMethod LoadClasses(root As %String, late As %Boolean = 0, Output count As %Integer) As %Status
{
    Do ..ClassFiles(root, .tFiles, late)
    Set count = tFiles
    Set tSource = ##class(%File).NormalizeDirectory("src/OcuRush", root)
    If tFiles = 0 {
        Write "Install: no ", $Select(late: "late", 1: "further"), " classes to load", !
        Return $$$OK
    }
    For i = 1:1:tFiles {
        Set tFile = ##class(%File).NormalizeFilename(tFiles(i), tSource)
        Set tSC = $System.OBJ.Load(tFile, "k-d")
        If $$$ISERR(tSC) {
            Return $$$ERROR($$$GeneralError, "The class file " _ tFile _ " did not load: " _ $System.Status.GetOneStatusText(tSC))
        }
        Set tClasses("OcuRush." _ $Replace($Piece(tFiles(i), ".cls", 1), "/", ".") _ ".cls") = ""
    }
    Set tSC = $System.OBJ.CompileList(.tClasses, "ck-d")
    If $$$ISERR(tSC) {
        Return $$$ERROR($$$GeneralError, "OcuRush's classes under " _ tSource _ " did not compile: " _ $System.Status.GetOneStatusText(tSC))
    }
    Write "Install: loaded and compiled ", tFiles, $Select(late: " late", 1: ""), " classes", !
    Return $$$OK
}

/// Stores the root and the profile in the engine's config.
ClassMethod StepConfig(root As %String, profile As %String) As %Status
{
    Do ##class(OcuRush.Engine.Config).Store(root, profile)
    Return $$$OK
}

/// Makes the service user the gateway signs in as, with a new password stored only as its credential
/// (<method>OcuRush.Product.ServiceUser.EnsureServiceUser</method>); prints its name and roles, never the
/// password. Each run rotates the password.
ClassMethod StepServiceUser(root As %String, profile As %String) As %Status
{
    Set tUser = ##class(OcuRush.Product.ServiceUser).#SERVICEUSER
    Set tSC = ##class(OcuRush.Product.ServiceUser).EnsureServiceUser()
    If $$$ISERR(tSC) Return ..StepError("StepServiceUser", "the service user " _ tUser, tSC)
    Write "Service user: ", tUser, " ready (roles ", ##class(OcuRush.Product.ServiceUser).#SERVICEROLES, ")", !
    Return $$$OK
}

/// Turns on IRIS BI for the product's /csp/sc web application; prints <b>unchanged</b> when it was on.
ClassMethod StepEnableBI(root As %String, profile As %String) As %Status
{
    Set tSC = ##class(OcuRush.Product.Security).EnableProductBI(.tChanged)
    If $$$ISERR(tSC) Return ..StepError("StepEnableBI", "the web application /csp/sc", tSC)
    Write "BI: ", $Select(tChanged: "IRIS BI enabled for /csp/sc", 1: "unchanged (IRIS BI is on for /csp/sc)"), !
    Return $$$OK
}

/// Makes the product hold the custom objects of <class>OcuRush.Install.CustomObjects</class>
/// (<method>OcuRush.Product.DataModel.EnsureCustomObjects</method>) and prints what changed
/// (<method>ObjectsLine</method>). Stops, having sent nothing, when an object differs from the list in a way
/// no call can fix.
ClassMethod StepCustomObjects(root As %String, profile As %String) As %Status
{
    Set tObjects = ##class(OcuRush.Install.CustomObjects).List().objects
    Set tSC = ##class(OcuRush.Product.DataModel).EnsureCustomObjects(tObjects, .tChanges, .tStoppedOn)
    If $$$ISERR(tSC) Return ..StepError("StepCustomObjects", $Select(tStoppedOn '= "": tStoppedOn, 1: "the custom objects"), tSC)
    Write ..ObjectsLine(tObjects, tChanges), !
    Return $$$OK
}

/// The line <method>StepCustomObjects</method> prints for <var>changes</var> (the dynamic array of
/// <b>created &lt;Object&gt;</b> and <b>added &lt;Object&gt;.&lt;attribute&gt;</b> entries that
/// <method>OcuRush.Product.DataModel.EnsureCustomObjects</method> returns) and <var>objects</var> (the listed
/// objects): <b>Objects: created A, B</b>, <b>Objects: added A.x, A.y</b>, both joined by a semicolon, or
/// <b>Objects: unchanged (A, B)</b> when nothing changed.
ClassMethod ObjectsLine(objects As %DynamicArray, changes As %DynamicArray) As %String
{
    Set tCreated = "", tAdded = ""
    Set tIter = changes.%GetIterator()
    While tIter.%GetNext(, .tChange) {
        If $Piece(tChange, " ") = "created" {
            Set tCreated = tCreated _ $Select(tCreated = "": "", 1: ", ") _ $Piece(tChange, " ", 2)
        } Else {
            Set tAdded = tAdded _ $Select(tAdded = "": "", 1: ", ") _ $Piece(tChange, " ", 2)
        }
    }
    If (tCreated = "") && (tAdded = "") {
        Set tNames = "", tIter = objects.%GetIterator()
        While tIter.%GetNext(, .tObject) {
            Set tNames = tNames _ $Select(tNames = "": "", 1: ", ") _ tObject.objectName
        }
        Return "Objects: unchanged (" _ tNames _ ")"
    }
    Return "Objects: " _ $Select(tCreated '= "": "created " _ tCreated _ $Select(tAdded '= "": "; ", 1: ""), 1: "") _ $Select(tAdded '= "": "added " _ tAdded, 1: "")
}

/// Loads and compiles the cube classes under src/OcuRush/BI/Late/ (the cubes over the custom objects, which
/// compile only once the objects exist, so only after <method>StepCustomObjects</method>) and builds every cube
/// of <class>OcuRush.Install.CustomObjects</class> (<method>OcuRush.Product.Cubes.BuildOwnCubes</method>,
/// which retries a build that loses its lock); prints the class count and each cube's fact count. Stops at the
/// first cube that is not built, so the install never reports success over an unbuilt cube.
ClassMethod StepLateCubes(root As %String, profile As %String) As %Status
{
    Set tCubes = ##class(OcuRush.Install.CustomObjects).List().cubes
    Set tSC = ..LoadClasses(root, 1, .tCount)
    If $$$ISERR(tSC) Return ..StepError("StepLateCubes", "the cube classes", tSC)
    Set tSC = ##class(OcuRush.Product.Cubes).BuildOwnCubes(tCubes, 5, 2, .tAttempts, .tFacts, .tFailed)
    If $$$ISERR(tSC) Return ..StepError("StepLateCubes", $Select(tFailed '= "": "the cube " _ tFailed, 1: "the cubes"), tSC)
    Set tText = "", tIter = tCubes.%GetIterator()
    While tIter.%GetNext(, .tCube) {
        Set tText = tText _ $Select(tText = "": "", 1: ", ") _ tCube _ " " _ tFacts(tCube)
    }
    Write "Cubes: compiled ", tCount, " classes; built ", tText, " facts", !
    Return $$$OK
}

/// Puts the items of <class>OcuRush.Install.ProductionItems</class> and their settings into the
/// product's production; prints what changed, or <b>unchanged</b>.
ClassMethod StepProduction(root As %String, profile As %String) As %Status
{
    Set tSC = ##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).List(), .tChanges)
    If $$$ISERR(tSC) Return ..StepError("StepProduction", "the production", tSC)
    Set tText = ""
    Set tIter = tChanges.%GetIterator()
    While tIter.%GetNext(, .tChange) {
        Set tText = tText _ $Select(tText = "": "", 1: "; ") _ tChange
    }
    Write "Production: ", $Select(tText = "": "unchanged", 1: tText), !
    Return $$$OK
}

/// Makes the role OcuRushPlayer and the web applications /ocurush (the page server) and
/// /ocurush/api (the game's routes); prints <b>unchanged</b> when they were all as wanted.
ClassMethod StepWebApps(root As %String, profile As %String) As %Status
{
    Set tRole = ##class(OcuRush.Product.Security).#PLAYERROLE
    Set tSC = ##class(OcuRush.Product.Security).EnsurePlayerRole(.tRoleChanged)
    If $$$ISERR(tSC) Return ..StepError("StepWebApps", "the role " _ tRole, tSC)
    Set tSC = ##class(OcuRush.Product.Security).EnsureWebApplication("/ocurush", "OcuRush.Api.Page", .tPageChanged)
    If $$$ISERR(tSC) Return ..StepError("StepWebApps", "the web application /ocurush", tSC)
    Set tSC = ##class(OcuRush.Product.Security).EnsureWebApplication("/ocurush/api", "OcuRush.Api.Game", .tApiChanged)
    If $$$ISERR(tSC) Return ..StepError("StepWebApps", "the web application /ocurush/api", tSC)
    If tRoleChanged || tPageChanged || tApiChanged {
        Write "Web: /ocurush and /ocurush/api ready (role ", tRole, ")", !
    } Else {
        Write "Web: unchanged (/ocurush and /ocurush/api, role ", tRole, ")", !
    }
    Return $$$OK
}

/// The status that stops the install when <var>step</var> fails on <var>object</var>: plain words
/// naming both and holding the cause once.
ClassMethod StepError(step As %String, object As %String, cause As %Status) As %Status [ Private ]
{
    Return $$$ERROR($$$GeneralError, step _ " stopped on " _ object _ ": " _ $System.Status.GetOneStatusText(cause))
}

/// Fetches the kit and checks it against the manifest.
ClassMethod StepFetchKit(root As %String, profile As %String) As %Status
{
    Set tDir = ##class(OcuRush.Install.Kit).KitDir()
    Set tSC = ##class(OcuRush.Install.Kit).Fetch(tDir)
    If $$$ISERR(tSC) Return tSC
    Return ##class(OcuRush.Install.Kit).Verify(tDir)
}

/// Loads the kit with the product's loader when the kit tables are empty, checks the row
/// counts and rebuilds the product cubes; leaves loaded tables alone, and rebuilds the product
/// cubes when no earlier run finished them; stops when the tables are partly loaded.
ClassMethod StepLoadKit(root As %String, profile As %String) As %Status
{
    Set tState = ##class(OcuRush.Install.Kit).State(.tDetail)
    Return ..LoadKitFrom(tState, tDetail)
}

/// What <method>StepLoadKit</method> does for the kit state <var>state</var> (<b>loaded</b>,
/// <b>partial</b>, <b>empty</b> or anything else for an unreadable one) with <var>detail</var> as
/// <method>OcuRush.Install.Kit.State</method> returns it. The <b>partial</b> state loads and deletes nothing.
ClassMethod LoadKitFrom(state As %String, detail As %String) As %Status
{
    If state = "loaded" {
        If ##class(OcuRush.Engine.Config).ProductCubesBuilt() {
            Write "Kit: already loaded; nothing to do", !
            Return $$$OK
        }
        Write "Kit: already loaded; the product cubes are not built yet", !
        Return ..BuildProductCubes()
    }
    If state = "partial" {
        Return $$$ERROR($$$GeneralError, "The kit tables are partly loaded (" _ detail _ "); the installer deletes no product data, so it stops here. Remove the instance and install again.")
    }
    If state '= "empty" {
        Return $$$ERROR($$$GeneralError, "Cannot read the kit tables: " _ detail)
    }
    Do ##class(OcuRush.Engine.Config).SetProductCubesBuilt(0)
    Set tLoadDir = ##class(OcuRush.Install.Kit).LoadDir()
    Set tSC = ##class(OcuRush.Install.Kit).PrepareLoad(##class(OcuRush.Install.Kit).KitDir(), tLoadDir)
    If $$$ISERR(tSC) Return tSC
    Set tSC = ##class(OcuRush.Product.Dataset).LoadKit(tLoadDir, ##class(OcuRush.Install.Kit).Loaders())
    If $$$ISERR(tSC) Return tSC
    Set tSC = ##class(OcuRush.Install.Kit).CheckCounts()
    If $$$ISERR(tSC) Return tSC
    Write "Kit: loaded; all 17 tables match the manifest counts", !
    Return ..BuildProductCubes()
}

/// Rebuilds the product cubes over the loaded kit and records in the config that they are
/// built, so a later run that finds the kit loaded knows whether the cubes still need building.
ClassMethod BuildProductCubes() As %Status
{
    Set tSC = ##class(OcuRush.Product.Cubes).BuildProductCubes()
    If $$$ISERR(tSC) {
        Return $$$ERROR($$$GeneralError, $System.Status.GetOneStatusText(tSC) _ " The kit is loaded but the product cubes are not built; running the install again builds them.")
    }
    Do ##class(OcuRush.Engine.Config).SetProductCubesBuilt(1)
    Write "Kit: product cubes built", !
    Return $$$OK
}

}
