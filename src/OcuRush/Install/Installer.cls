/// The one install entry (AD-15): <method>Run</method> loads and compiles OcuRush's classes from
/// the installed source, then runs the install steps in order. Docker's build, the IPM
/// module and the test stacks call only this. Only this class has to be compiled before
/// <method>Run</method> is called; it refers to every other OcuRush class by name at run time.
/// <p><method>ReloadSeason</method> is the one way to put an edited season into a running instance (AD-6): it holds the turn
/// (<method>OcuRush.Engine.Turn.Hold</method>) from the check of the seat to the end of the play-through, refuses while a player holds
/// the seat, and ends with a new game. <method>ReloadContent</method> is its content part, without the play-through.</p>
Class OcuRush.Install.Installer Extends %RegisteredObject
{

/// The install profiles.
Parameter PROFILES = "local,demo,test";

/// The step methods, in the order they run (AD-15): the custom objects come after the kit load, the
/// cube classes over them after the objects, the production after the cubes, the weather settings right after the production, the
/// dashboard and its viewer right after the web applications, and the season's activation right after the viewer, the warm-up game right after the activation, and the new game, AD-15's "reset to
/// day 0", right after the warm-up game (it is also the last step of <method>ReloadContent</method>, which runs it with the turn held), and the record of the production's start last (<method>StepStart</method>). Each is a class method
/// taking (root, profile) and returning a status. A story that adds a step inserts its name at AD-15's position.
Parameter STEPS = "StepConfig,StepServiceUser,StepJournal,StepEnableBI,StepFetchKit,StepLoadKit,StepCustomObjects,StepLateCubes,StepProduction,StepWeather,StepWebApps,StepDashboard,StepViewer,StepActivateSeason,StepWarm,StepNewGame,StepStart";

/// The season each install profile activates (AD-4), as <b>profile:season</b> pairs.
Parameter SEASONS = "local:rush-week,demo:rush-week,test:fixture-3day";

/// The source folder, under <b>root</b>/src/OcuRush/, that the package compile leaves out: the cube
/// classes over the custom objects, which compile only once the objects exist (<method>StepLateCubes</method>).
Parameter LATE = "BI/Late";

/// This class's own file, relative to <b>root</b>/src/OcuRush/; <method>Run</method> compiles it
/// before it starts, so the class load leaves it out.
Parameter SELF = "Install/Installer.cls";

/// The folder under <b>root</b>/src/OcuRush/ that holds the package <b>OcuRush.Test</b>: the test classes and the doubles. It is the one definition of what is test-only,
/// and the IPM module copies every source folder but this one. <method>Run</method> loads it when it is there, as the Docker and test installs need it.
Parameter TESTONLY = "Test";

/// Installs OcuRush under <var>root</var> (a folder holding src/, content/ and web/) with
/// <var>profile</var> (local, demo or test). <var>package</var> 1 is an install by the IPM package: it makes no viewer
/// and its closing line asks for an administrator account of the instance (<method>StepViewer</method>, <method>ClosingLines</method>). <var>image</var> 1 is the Docker build: its last step seals the
/// service user's password (<method>StepStart</method>). The start duty (<class>OcuRush.Engine.Restart</class>) never runs during an install: <method>Run</method> removes the record
/// of the last start the duty finished for when it begins, and its last step records the start now. Returns a status whose text is plain words;
/// writes progress lines to the current device. Running it again is safe. It stops before any step, changing nothing, when the arguments are wrong
/// (<method>Check</method>) or the instance is not ready for it (<method>Preflight</method>); it then loads the classes, prints which OcuRush classes have no file
/// (<method>ClassesLine</method>) and runs the steps.
ClassMethod Run(root As %String, profile As %String, package As %Boolean = 0, image As %Boolean = 0) As %Status
{
    Try {
        Set tSC = ..Check(.root, profile)
        If $$$ISERR(tSC) Return tSC
        Set tSC = ..Preflight()
        If $$$ISERR(tSC) Return tSC
        Kill ^OcuRush.Start("done")
        Write "Install: profile ", profile, ", root ", root, !
        Set tSC = ..LoadClasses(root)
        If $$$ISERR(tSC) Return tSC
        Set tOrphans = ..OrphanClasses(root, .tNames)
        Write ..ClassesLine(tOrphans, tNames), !
        For i = 1:1:$Length(..#STEPS, ",") {
            Set tStep = $Piece(..#STEPS, ",", i)
            If tStep = "StepConfig" {
                Set tSC = ..StepConfig(root, profile, package)
            } ElseIf tStep = "StepStart" {
                Set tSC = ..StepStart(root, profile, image)
            } Else {
                Set tSC = $ClassMethod($CLASSNAME(), tStep, root, profile)
            }
            If $$$ISERR(tSC) Return tSC
        }
        Write "Install: done", !
        If profile = "local" Do ..ClosingLines()
    } Catch ex {
        Return $$$ERROR($$$GeneralError, "The install stopped on a runtime error: " _ ex.DisplayString())
    }
    Return $$$OK
}

/// The lines a <b>local</b> install ends with, after <b>Install: done</b>. A Docker install prints two: where the dashboard is and who signs in to it, and where the viewer's password is; the password
/// is in the README, never here. A package install (<method>OcuRush.Engine.Config.Package</method>) makes no viewer and prints one: where the dashboard is and that the reader signs in with an administrator account of the instance.
ClassMethod ClosingLines() As %Status
{
    If ##class(OcuRush.Engine.Config).Package() {
        Write "Dashboard: open ", ##class(OcuRush.BI.Dashboard).#LINK, " on this instance's web port and sign in with an administrator account of the instance.", !
        Return $$$OK
    }
    Set tUser = ##class(OcuRush.Product.Viewer).#VIEWER
    Write "Dashboard: open ", ##class(OcuRush.BI.Dashboard).#LINK, " on this instance's web port and sign in as ", tUser, ".", !
    Write "Viewer: ", tUser, " is read-only; its password is in README.md, under ""The warehouse dashboard"".", !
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

/// Checks that the instance is ready for the install, before any step and before any OcuRush class is loaded, so it uses no other OcuRush class: the session's
/// namespace and transaction level, then, only when those are right, UnknownUser's roles and the web server's setting (<method>SystemFacts</method>). Returns an error
/// whose text is <method>PreflightWords</method>'s refusal, or OK. It changes nothing.
ClassMethod Preflight() As %Status
{
    Set tWords = ..PreflightWords($NAMESPACE, $TLevel, "", "", "")
    If tWords = "" {
        Set tSC = ..SystemFacts(.tRoles, .tServer, .tPort)
        If $$$ISERR(tSC) Return tSC
        Set tWords = ..PreflightWords($NAMESPACE, $TLevel, tRoles, tServer, tPort)
    }
    If tWords '= "" Return $$$ERROR($$$GeneralError, tWords)
    Return $$$OK
}

/// The refusal of an install in the namespace <var>namespace</var>, at the transaction level <var>tlevel</var>, on an instance where UnknownUser holds the
/// roles <var>unknownRoles</var> (comma separated), the web server is <var>webServer</var> (1 on, 0 off) and listens on <var>webPort</var>: plain words that
/// say what stopped the install and what to do, or "" when it may go on. The clauses are decided in this order: the namespace (<b>SC</b> only), the transaction
/// (none), the role <b>%All</b> of UnknownUser, and the web server (on, with a port). The last two are skipped when <var>webServer</var> and <var>webPort</var> are both "", the
/// values of a call made before the instance's settings are read. Pure.
ClassMethod PreflightWords(namespace As %String, tlevel As %Integer, unknownRoles As %String, webServer As %String, webPort As %String) As %String
{
    If namespace '= "SC" {
        Return "The install stopped before any step: it installs into the namespace SC and this session is in the namespace " _ namespace _ ", so run it in the namespace SC."
    }
    If tlevel > 0 {
        Return "The install stopped before any step: it is running inside a transaction (level " _ tlevel _ "), and the install must run outside one. Run it again outside a transaction."
    }
    If (webServer = "") && (webPort = "") Return ""
    If $ListFind($ListFromString(unknownRoles, ","), "%All") {
        Return "The install stopped before any step: UnknownUser holds %All, and the game's pages run with UnknownUser's rights without a sign-in. Take %All away from UnknownUser and run the install again."
    }
    If 'webServer || (+webPort < 1) {
        Return "The install stopped before any step: this instance's web server is off or has no port, and the game calls the product through it. Turn the web server on, give it a port and run the install again."
    }
    Return ""
}

/// Reads, in the namespace <b>%SYS</b> and back, the roles UnknownUser holds (<var>unknownRoles</var>, "" when the user does not exist) and the web server's setting
/// (<var>webServer</var> 1 or 0, <var>webPort</var> its port) from the instance's startup configuration. Only <method>Preflight</method> and <method>StepConfig</method>
/// call it. The session is back in its own namespace on every path.
ClassMethod SystemFacts(Output unknownRoles As %String, Output webServer As %Boolean, Output webPort As %Integer) As %Status [ Private ]
{
    Set unknownRoles = "", webServer = "", webPort = "", tNamespace = $NAMESPACE, tSC = $$$OK
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Roles FROM Security.Users WHERE Name = ?", "UnknownUser")
        If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        If tRS.%Next() {
            Set tRoles = tRS.%GetData(1)
            Set unknownRoles = $Select($ListValid(tRoles): $ListToString(tRoles, ","), 1: tRoles)
        }
        $$$ThrowOnError(##class(Config.Startup).Get(.tStartup))
        Set webServer = +$Get(tStartup("WebServer")), webPort = +$Get(tStartup("WebServerPort"))
    } Catch ex {
        Set $NAMESPACE = tNamespace
        Set tSC = $$$ERROR($$$GeneralError, "The install could not read UnknownUser's roles and the web server's setting: " _ $System.Status.GetOneStatusText(ex.AsStatus()))
    }
    Set $NAMESPACE = tNamespace
    Return tSC
}

/// The names of the classes in the package <b>OcuRush</b> of this namespace that were written by hand (not generated) and have no file under <var>root</var>/src/OcuRush/
/// (<method>ClassFiles</method>, normal and late), this class excepted, sorted, as a <b>$ListBuild</b> in <var>names</var>; returns how many. It reports only and deletes nothing.
ClassMethod OrphanClasses(root As %String, Output names As %List) As %Integer
{
    Set names = ""
    For tLate = 0, 1 {
        Do ..ClassFiles(root, .tFiles, tLate)
        For i = 1:1:tFiles {
            Set tKnown("OcuRush." _ $Replace($Piece(tFiles(i), ".cls", 1), "/", ".")) = ""
        }
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Name FROM %Dictionary.ClassDefinition WHERE Name %STARTSWITH ? AND (GeneratedBy IS NULL OR GeneratedBy = '') ORDER BY Name", "OcuRush.")
    While tRS.%Next() {
        Set tName = tRS.%GetData(1)
        If (tName = $CLASSNAME()) || $Data(tKnown(tName)) Continue
        Set names = names _ $ListBuild(tName)
    }
    Return $ListLength(names)
}

/// The <b>Classes:</b> line for <var>count</var> classes (<var>names</var>, as <method>OrphanClasses</method> returns them) that have no file: <b>Classes: every OcuRush class has its file</b>,
/// or <b>Classes: N without a file under src/OcuRush/: A, B</b> naming at most 10 and then <b>and M more</b>. Pure.
ClassMethod ClassesLine(count As %Integer, names As %List) As %String
{
    If count < 1 Return "Classes: every OcuRush class has its file"
    Set tText = ""
    For i = 1:1:$Select(count > 10: 10, 1: count) {
        Set tText = tText _ $Select(tText = "": "", 1: ", ") _ $List(names, i)
    }
    Return "Classes: " _ count _ " without a file under src/OcuRush/: " _ tText _ $Select(count > 10: " and " _ (count - 10) _ " more", 1: "")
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

/// Stores the root, the profile, the seat's limits, the idle rule's numbers, the log's kept days, the public call cap and the teaser link (<method>OcuRush.Engine.Config.StoreSeat</method>), the profile's dashboard link
/// (<method>OcuRush.Engine.Config.StoreDashboard</method>), the instance's web port (<b>webPort</b>, read by <method>SystemFacts</method>, which the game calls
/// the product on) and <var>package</var> (<b>package</b>: 1 for an install by the IPM package) in the engine's config.
ClassMethod StepConfig(root As %String, profile As %String, package As %Boolean = 0) As %Status
{
    Set tSC = ..SystemFacts(, , .tPort)
    If $$$ISERR(tSC) Return ..StepError("StepConfig", "the web server's port", tSC)
    Do ##class(OcuRush.Engine.Config).Store(root, profile)
    Do ##class(OcuRush.Engine.Config).StoreSeat(profile)
    Do ##class(OcuRush.Engine.Config).StoreDashboard(profile, ##class(OcuRush.BI.Dashboard).#LINK)
    Do ##class(OcuRush.Engine.Config).StoreInstance(tPort, package)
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

/// The <b>demo</b> profile's journal setting (AD-18): sets <b>DaysBeforePurge</b> of <b>Config.Journal</b> to <method>OcuRush.Engine.Config.DemoJournalDays</method> in <b>%SYS</b> and prints a
/// <b>Journal:</b> line. Every other profile changes nothing and keeps the instance's own value. Switches to %SYS and back.
ClassMethod StepJournal(root As %String, profile As %String) As %Status
{
    If profile '= "demo" Return $$$OK
    Set tDays = ##class(OcuRush.Engine.Config).DemoJournalDays()
    Set tNs = $NAMESPACE, tSC = $$$OK
    New $NAMESPACE
    Try {
        Set $NAMESPACE = "%SYS"
        $$$ThrowOnError(##class(Config.Journal).Get(.tProps))
        If +$Get(tProps("DaysBeforePurge")) '= tDays {
            Set tProps("DaysBeforePurge") = tDays
            $$$ThrowOnError(##class(Config.Journal).Modify(.tProps))
        }
    } Catch ex {
        Set $NAMESPACE = tNs
        Set tSC = ex.AsStatus()
    }
    Set $NAMESPACE = tNs
    If $$$ISERR(tSC) Return ..StepError("StepJournal", "the journal setting", tSC)
    Write "Journal: keeps ", tDays, " day", $Select(tDays = 1: "", 1: "s"), " (profile demo)", !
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
/// of <class>OcuRush.Install.CustomObjects</class> and the cube that only the dashboard reads (<method>OcuRush.Engine.Reset.DashboardCubes</method>), with
/// <method>OcuRush.Product.Cubes.BuildOwnCubes</method>, which retries a build that loses its lock; prints the class count and each cube's fact count. Stops at the
/// first cube that is not built, so the install never reports success over an unbuilt cube.
ClassMethod StepLateCubes(root As %String, profile As %String) As %Status
{
    Set tCubes = []
    For tList = ##class(OcuRush.Install.CustomObjects).List().cubes, ##class(OcuRush.Engine.Reset).DashboardCubes() {
        Set tCubeIter = tList.%GetIterator()
        While tCubeIter.%GetNext(, .tName) {
            Do tCubes.%Push(tName)
        }
    }
    Set tSC = ..LoadClasses(root, 1, .tCount)
    If $$$ISERR(tSC) Return ..StepError("StepLateCubes", "the cube classes", tSC)
    Set tSC = ##class(OcuRush.Product.Cubes).BuildOwnCubes(tCubes, , , .tAttempts, .tFacts, .tFailed)
    If $$$ISERR(tSC) Return ..StepError("StepLateCubes", $Select(tFailed '= "": "the cube " _ tFailed, 1: "the cubes"), tSC)
    Set tText = "", tIter = tCubes.%GetIterator()
    While tIter.%GetNext(, .tCube) {
        Set tText = tText _ $Select(tText = "": "", 1: ", ") _ tCube _ " " _ tFacts(tCube)
    }
    Write "Cubes: compiled ", tCount, " classes; built ", tText, " facts", !
    Return $$$OK
}

/// Puts the items of <class>OcuRush.Install.ProductionItems</class> and their settings into the
/// product's production, with the pool sizes of the active season (<method>OcuRush.Install.ProductionItems.ForActiveSeason</method>);
/// prints what changed, or <b>unchanged</b>.
ClassMethod StepProduction(root As %String, profile As %String) As %Status
{
    Set tSC = ##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), .tChanges)
    If $$$ISERR(tSC) Return ..StepError("StepProduction", "the production", tSC)
    Set tText = ""
    Set tIter = tChanges.%GetIterator()
    While tIter.%GetNext(, .tChange) {
        Set tText = tText _ $Select(tText = "": "", 1: "; ") _ tChange
    }
    Write "Production: ", $Select(tText = "": "unchanged", 1: tText), !
    Return $$$OK
}

/// Sets the weather mode (AD-14, AD-18) and prints its <b>Weather:</b> line. The <b>test</b> profile sets <b>recorded</b> and
/// makes no request. The <b>local</b> and <b>demo</b> profiles ask <method>OcuRush.Engine.Weather.Check</method> whether the forecast service
/// resolves the warehouse's coordinates (one request) and store <b>live</b> with the hourly-forecast address and the rounded point when it
/// does, <b>recorded</b> with the reason when it does not. <var>pointsUrl</var> is the forecast service's address for a point that the check
/// asks (<parameter>OcuRush.Engine.Weather.POINTSURL</parameter> when ""). It never stops the install: it always returns OK.
ClassMethod StepWeather(root As %String, profile As %String, pointsUrl As %String = "") As %Status
{
    If profile = "test" {
        Do ##class(OcuRush.Engine.Config).SetWeather("recorded")
        Write "Weather: recorded (profile test, no forecast request)", !
        Return $$$OK
    }
    Do ##class(OcuRush.Engine.Weather).Check(.tMode, .tUrl, .tPoint, .tReason, pointsUrl)
    Do ##class(OcuRush.Engine.Config).SetWeather(tMode, tUrl, tPoint)
    Write ..WeatherLine(tMode, tPoint, tReason), !
    Return $$$OK
}

/// The <b>Weather:</b> line of a check that found <var>mode</var> (<b>live</b> with the rounded point <var>point</var>, or <b>recorded</b> with the
/// reason <var>reason</var>). Pure.
ClassMethod WeatherLine(mode As %String, point As %String, reason As %String) As %String
{
    If mode = "live" Return "Weather: live (the forecast service resolves the warehouse at " _ point _ ")"
    Return "Weather: recorded (" _ reason _ ")"
}

/// Makes the role OcuRushPlayer and the web applications /ocurush (the page server) and
/// /ocurush/api (the game's routes), then the engine's access for one request (the role OcuRushEngine, its privileged
/// routine application and its SQL privileges, <method>OcuRush.Product.Security.EnsureEngineAccess</method>); prints
/// <b>unchanged</b> when they were all as wanted.
ClassMethod StepWebApps(root As %String, profile As %String) As %Status
{
    Set tRole = ##class(OcuRush.Product.Security).#PLAYERROLE
    Set tSC = ##class(OcuRush.Product.Security).EnsurePlayerRole(.tRoleChanged)
    If $$$ISERR(tSC) Return ..StepError("StepWebApps", "the role " _ tRole, tSC)
    Set tSC = ##class(OcuRush.Product.Security).EnsureWebApplication("/ocurush", "OcuRush.Api.Page", .tPageChanged)
    If $$$ISERR(tSC) Return ..StepError("StepWebApps", "the web application /ocurush", tSC)
    Set tSC = ##class(OcuRush.Product.Security).EnsureWebApplication("/ocurush/api", "OcuRush.Api.Game", .tApiChanged)
    If $$$ISERR(tSC) Return ..StepError("StepWebApps", "the web application /ocurush/api", tSC)
    Set tSC = ##class(OcuRush.Product.Security).EnsureEngineAccess(.tEngineChanged)
    If $$$ISERR(tSC) Return ..StepError("StepWebApps", "the engine's access", tSC)
    If tRoleChanged || tPageChanged || tApiChanged || tEngineChanged {
        Write "Web: /ocurush and /ocurush/api ready (role ", tRole, ")", !
    } Else {
        Write "Web: unchanged (/ocurush and /ocurush/api, role ", tRole, ")", !
    }
    Return $$$OK
}

/// Puts the warehouse dashboard into the IRIS BI library (<method>OcuRush.BI.Dashboard.Install</method>) in every profile and prints
/// <b>Dashboard: OcuRush/Warehouse.dashboard ready</b>, or <b>unchanged</b> when the library already held it as the class gives it.
ClassMethod StepDashboard(root As %String, profile As %String) As %Status
{
    Set tName = ##class(OcuRush.BI.Dashboard).#NAME
    Set tSC = ##class(OcuRush.BI.Dashboard).Install(.tChanged)
    If $$$ISERR(tSC) Return ..StepError("StepDashboard", "the dashboard " _ tName, tSC)
    Write "Dashboard: ", $Select(tChanged: tName _ " ready", 1: "unchanged (" _ tName _ ")"), !
    Return $$$OK
}

/// Makes the dashboard's read-only viewer (<method>OcuRush.Product.Viewer.EnsureViewer</method>) in the <b>local</b> profile of a Docker install only, and prints
/// <b>Viewer: ocurushviewer ready (role &lt;role&gt;)</b>, or <b>Viewer: unchanged (ocurushviewer, role &lt;role&gt;)</b> when it was as wanted. The <b>demo</b> and
/// <b>test</b> profiles make no viewer, remove the one an earlier <b>local</b> install of the same instance made (<method>OcuRush.Product.Viewer.DeleteViewer</method>) and print
/// <b>Viewer: none (profile &lt;profile&gt;)</b>. A package install (<method>OcuRush.Engine.Config.Package</method>), whatever its profile, does the same and prints
/// <b>Viewer: none (package install; sign in to the dashboard with an administrator account of the instance)</b>: its web port may face a network, so no account with a published password is made.
/// It prints the user's name and role, never the password.
ClassMethod StepViewer(root As %String, profile As %String) As %Status
{
    Set tUser = ##class(OcuRush.Product.Viewer).#VIEWER, tRole = ##class(OcuRush.Product.Viewer).#VIEWERROLE
    Set tPackage = ##class(OcuRush.Engine.Config).Package()
    If tPackage || (profile '= "local") {
        Set tSC = ##class(OcuRush.Product.Viewer).DeleteViewer()
        If $$$ISERR(tSC) Return ..StepError("StepViewer", "the viewer " _ tUser, tSC)
        If tPackage {
            Write "Viewer: none (package install; sign in to the dashboard with an administrator account of the instance)", !
        } Else {
            Write "Viewer: none (profile ", profile, ")", !
        }
        Return $$$OK
    }
    Set tSC = ##class(OcuRush.Product.Viewer).EnsureViewer(.tChanged)
    If $$$ISERR(tSC) Return ..StepError("StepViewer", "the viewer " _ tUser, tSC)
    Write "Viewer: ", $Select(tChanged: tUser _ " ready (role " _ tRole _ ")", 1: "unchanged (" _ tUser _ ", role " _ tRole _ ")"), !
    Return $$$OK
}

/// Makes the season of the profile (<parameter>SEASONS</parameter>) active
/// (<method>ActivateSeason</method>) from <b>root</b>/content/ and prints its <b>Season:</b> lines. It holds the turn
/// (<method>OcuRush.Engine.Turn.Hold</method>) for the whole activation, so that no player request runs between the reset to the old snapshot and
/// the new snapshot (AD-15); when the turn stays busy for its usual wait the step stops on the turn's busy words and changes nothing.
ClassMethod StepActivateSeason(root As %String, profile As %String) As %Status
{
    Set tSeason = ""
    For i = 1:1:$Length(..#SEASONS, ",") {
        Set tPair = $Piece(..#SEASONS, ",", i)
        If $Piece(tPair, ":", 1) = profile Set tSeason = $Piece(tPair, ":", 2)
    }
    If tSeason = "" {
        Return ..StepError("StepActivateSeason", "the profile " _ profile, $$$ERROR($$$GeneralError, "No season is named for this profile in " _ $CLASSNAME() _ ".SEASONS."))
    }
    Set tSC = ##class(OcuRush.Engine.Turn).Hold()
    If $$$ISERR(tSC) Return ..StepError("StepActivateSeason", "the season " _ tSeason, tSC)
    Set tSC = ..ActivateSeason(tSeason)
    Do ##class(OcuRush.Engine.Turn).Free()
    If $$$ISERR(tSC) Return ..StepError("StepActivateSeason", "the season " _ tSeason, tSC)
    Return $$$OK
}

/// Plays one warm-up game (AD-15), so that a fresh container's first game runs on SQL statements that are already compiled: in recorded weather
/// mode (this process only; the stored mode is the one <method>StepWeather</method> set) one game of the active season through
/// the class <var>playThrough</var>'s <b>Game</b> (<method>OcuRush.Engine.PlayThrough.Game</method>), then a new game through its <b>Reset</b>, which checks that
/// the fingerprint is the starting one and that no option is left. Nothing of the warm-up stays visible to the first player: the run number goes
/// back to what it was before the warm-up (<method>OcuRush.Engine.Reset.RestoreRun</method>), so the first game after the install is the first
/// run of the instance, and the call log and engine log rows written while the warm-up ran, every row whose id is above the mark the step took before
/// it began, are removed (<method>OcuRush.Store.CallLog.RemoveAfter</method>, <method>OcuRush.Engine.Log.RemoveAfter</method>); during an install the
/// warm-up is the only work that writes them. The rows are removed only when the warm-up passed. Prints <b>Warm: one game of
/// &lt;season&gt; played in &lt;s.s&gt; s (re-advances &lt;n&gt;); new game, run &lt;r&gt;, at the starting fingerprint</b>, where <b>r</b> is the run of the warm-up's last new game,
/// <b>n</b> is the number of times the game advanced a day again because a scene was still <b>raising</b> (the sum of its days' <b>probe.reraised</b>) and the seconds, a call timing (AD-19), are the game's.
/// A game whose fault is a scene that failed because the product did not raise it within the scene time (the fault holds ") failed: " and <parameter>OcuRush.Engine.Advance.NOISSUETEXT</parameter>'s words;
/// a fault that only quotes those words among the states of a day's scenes is another fault) is played once more, its new game making <b>r</b> one higher, and the line, for the game
/// that passed, ends with <b>; played again after: &lt;the first game's fault&gt;</b>; a second game that faults at all fails the step with both faults. Any other fault of the game, a
/// fault of the new game or of the clean-up stops the install; a fault of the game, when phase 2 of an
/// advance logged failures since the step began, ends with " Phase 2: " and <method>RaiseWords</method> of them. The play-through advances again while a scene is
/// still <b>raising</b>, so a failure of phase 2 that passes does not stop the install.
ClassMethod StepWarm(root As %String, profile As %String, playThrough As %String = "OcuRush.Engine.PlayThrough") As %Status
{
    Set tRunBefore = ##class(OcuRush.Engine.Reset).Run()
    Set tCallMark = ##class(OcuRush.Store.CallLog).LastId(), tLogMark = ##class(OcuRush.Engine.Log).LastId()
    Set tFault = "", tSeconds = "", tRun = "", tReraised = 0, tFirst = ""
    Do ##class(OcuRush.Engine.Weather).Recorded(1)
    Try {
        For tGame = 1:1:2 {
            Set tCoverage = {}
            Set tStart = $ZHorolog
            Set tSC = $ClassMethod(playThrough, "Game", .tCoverage, .tRecord)
            Set tSeconds = $FNumber($ZHorolog - tStart, "", 1)
            Set tFault = $Select($$$ISERR(tSC): $System.Status.GetOneStatusText(tSC), 1: "")
            If (tFault '= "") && (tGame = 1) && (tFault [ (") failed: " _ ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#NOISSUETEXT))) {
                Set tFirst = tFault
                Continue
            }
            Quit
        }
        If (tFirst '= "") && (tFault '= "") Set tFault = "The warm-up game faulted twice. The first game: " _ tFirst _ " The game played again after it: " _ tFault
        Set tReraised = ..Reraised($Get(tRecord))
        Set tFinal = {"run": "", "resetSeconds": "", "differences": ""}
        Set tNew = $ClassMethod(playThrough, "Reset", tFinal)
        If tFault = "" Set tFault = tNew
        Set tRun = tFinal.run
    } Catch ex {
        If tFault = "" Set tFault = "the warm-up stopped on a runtime error: " _ ex.DisplayString()
    }
    Do ##class(OcuRush.Engine.Weather).Recorded(0)
    If tFault '= "" {
        Set tWords = ..RaiseWords(tLogMark)
        If tWords '= "" Set tFault = tFault _ " Phase 2: " _ tWords
        Return ..StepError("StepWarm", "the warm-up game", $$$ERROR($$$GeneralError, tFault))
    }
    Set tSC = ##class(OcuRush.Engine.Reset).RestoreRun(tRunBefore)
    If $$$ISOK(tSC) Set tSC = ##class(OcuRush.Store.CallLog).RemoveAfter(tCallMark)
    If $$$ISOK(tSC) Set tSC = ##class(OcuRush.Engine.Log).RemoveAfter(tLogMark)
    If $$$ISERR(tSC) Return ..StepError("StepWarm", "the clean-up of the warm-up (the run number and the log rows)", tSC)
    Write "Warm: one game of ", ##class(OcuRush.Season.Active).Id(), " played in ", tSeconds, " s (re-advances ", tReraised, "); new game, run ", tRun, ", at the starting fingerprint", $Select(tFirst '= "": "; played again after: " _ tFirst, 1: ""), !
    Return $$$OK
}

/// The number of times the game <var>record</var> (a play-through's record, "" when there is none) advanced a day again because a scene was still <b>raising</b>: the sum of its days'
/// <b>probe.reraised</b>. Pure.
ClassMethod Reraised(record As %DynamicObject) As %Integer
{
    Set tTotal = 0
    If '$IsObject(record) || '$IsObject(record.days) Return 0
    Set tIter = record.days.%GetIterator()
    While tIter.%GetNext(, .tDay) {
        If $IsObject(tDay.probe) Set tTotal = tTotal + +tDay.probe.reraised
    }
    Return tTotal
}

/// The words of phase 2's failures since <var>mark</var> (an <method>OcuRush.Engine.Log.LastId</method>): for each engine log row after it whose kind is <b>failure</b> and whose source is
/// <parameter>OcuRush.Engine.Advance.RAISESOURCE</parameter>, its subject and ": " (none when the row has no subject) and its text up to the first ": " (OcuRush's own sentence, without the product's text that
/// follows it), the rows joined by "; ", in id order. "" when there is none.
ClassMethod RaiseWords(mark As %Integer) As %String
{
    Set tWords = ""
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Subject, Text FROM OcuRush_Engine.Log WHERE ID > ? AND Kind = 'failure' AND Source = ? ORDER BY ID", +mark, ##class(OcuRush.Engine.Advance).#RAISESOURCE)
    While tRS.%Next() {
        Set tWords = tWords _ $Select(tWords = "": "", 1: "; ") _ $Select(tRS.%GetData(1) = "": "", 1: tRS.%GetData(1) _ ": ") _ $Piece(tRS.%GetData(2), ": ", 1)
    }
    Return tWords
}

/// Starts a new game through <method>OcuRush.Engine.Turn.NewGame</method>, which takes the turn, AD-15's "reset to day 0": the game is at day 0
/// of the active season and the run number is one higher. Prints <b>Game: new game, run &lt;n&gt;, day 0 (&lt;date&gt;) in
/// &lt;s.s&gt; s</b>; the seconds are a call timing (AD-19). When the turn is held elsewhere the step stops on the turn's busy words and changes nothing.
ClassMethod StepNewGame(root As %String, profile As %String) As %Status
{
    Set tStart = $ZHorolog
    Set tSC = ##class(OcuRush.Engine.Turn).NewGame(.tReply)
    If $$$ISERR(tSC) {
        If $IsObject($Get(tReply)) && (tReply.refusal '= "") Set tSC = $$$ERROR($$$GeneralError, tReply.message)
        Return ..StepError("StepNewGame", "the new game", tSC)
    }
    Write "Game: new game, run ", tReply.run, ", day 0 (", ##class(OcuRush.Engine.Clock).Today(), ") in ", $FNumber($ZHorolog - tStart, "", 1), " s", !
    Return $$$OK
}

/// The last step: records the start of the production now as the start the duty has finished for (<b>^OcuRush.Start("done")</b>, <class>OcuRush.Engine.Restart</class>), so that the first start after the install runs the duty and an
/// install never does. With <var>image</var> 1 (the Docker build) it then seals the service user (<method>OcuRush.Product.ServiceUser.Seal</method>), so that the image holds no password that signs in.
/// Prints a <b>Start:</b> line, and an <b>Image:</b> line after a seal; never a password.
ClassMethod StepStart(root As %String, profile As %String, image As %Boolean = 0) As %Status
{
    Set ^OcuRush.Start("done") = ##class(OcuRush.Product.Production).ProductionStartedAt()
    Kill ^OcuRush.Start("retry")
    Write "Start: the production's start is recorded as set up", !
    If image {
        Set tSC = ##class(OcuRush.Product.ServiceUser).Seal()
        If $$$ISERR(tSC) Return ..StepError("StepStart", "the seal of the service user " _ ##class(OcuRush.Product.ServiceUser).#SERVICEUSER, tSC)
        Write "Image: the service user's password is sealed; the first start makes a new one", !
    }
    Return $$$OK
}

/// Makes the season <var>id</var> the active season, the one way to do it (AD-4). <var>contentDir</var> is the
/// folder of the content (empty: <b>content/</b> under the installed root). <var>replace</var> 1 is for
/// <method>ReloadContent</method> only: the refusals that need a reload become the removal of the season's generated rows. Prints plain <b>Season:</b> lines.
/// The steps, in order:
/// <ol>
/// <li>Load the content (<method>OcuRush.Content.Loader.Load</method>); on a fault, stop and name each fault's
/// file, path and message.</li>
/// <li>Stop unless the kit is loaded. The kit rows are counted as <method>OcuRush.Install.Kit.State</method> counts
/// them and, only when that reads partial, again with the rows of the season's own prefix left out, so that an
/// activation that stopped after its rows loaded finishes.</li>
/// <li>Generate the season's dataset under <method>OcuRush.Install.Kit.WorkDir</method>/season/<var>id</var>/
/// (<method>OcuRush.Season.Generator.Generate</method>).</li>
/// <li>Decide the load. With <var>replace</var> 0: with another season active and its rows present, stop; with this season active but its
/// dataset changed and any of its rows present, under its recorded prefix or the new one, stop; with none of the
/// season's rows present, load; with the rows as generated, load nothing; otherwise stop, naming the first table
/// out of line. With <var>replace</var> 1 the three stops become the removal of the rows of the active season's prefix and of the new
/// prefix (never a kit row or a game row), unless the rows held are this dataset's, recorded and in line. Every refusal is decided here,
/// and so is the one of the reset below (<method>OcuRush.Engine.Reset.Precondition</method>): a refusal changes nothing.</li>
/// <li>When the snapshot will be taken again (it does not match the new dataset and the current registry) and it is the snapshot of the active
/// dataset, reset the game to it first (<method>OcuRush.Engine.Reset.Reset</method> with 1, with the turn held,
/// <method>OcuRush.Engine.Turn.Hold</method>), so that a game's changes are never the target and no game row is left in the product. Both callers,
/// <method>StepActivateSeason</method> and <method>ReloadContent</method>, hold the turn from before this step to the end, so that no player
/// request runs between the reset and the new snapshot.</li>
/// <li>With <var>replace</var> 1 and rows to remove: delete them through the documented data API, children first (the kit manifest's load order
/// reversed), in <method>OcuRush.Engine.Reset.PatchBack</method>'s workers; the uids are read by <method>OcuRush.Product.Dataset.KitTableUids</method>.</li>
/// <li>When it loads: record that the product cubes are not built (<method>OcuRush.Engine.Config.SetProductCubesBuilt</method>),
/// then load the <b>additions/</b> folder with only the loaders of the files that hold generated rows
/// (<method>OcuRush.Product.Dataset.LoadKit</method>); the product's loader inserts and rejects a row that is
/// already there, so the kit is never loaded twice.</li>
/// <li>Keep the accepted copy and the record (<method>OcuRush.Season.Active.Keep</method>, with the hashes of the files it was loaded from,
/// <method>Source</method>), so that a run that stops
/// after the rows loaded is finished by the next one.</li>
/// <li>Check the counts: the kit rows equal the manifest and the season's rows equal the generated rows.</li>
/// <li>Create or update the KPI definition of each event kind the season's scenes use and each business KPI (<method>EnsureKpis</method>), and make
/// the production's items hold the season's pool sizes
/// (<method>OcuRush.Product.Production.EnsureProductionItems</method> with <method>OcuRush.Install.ProductionItems.List</method> of the
/// season's <b>rules.maxScenesPerDay</b>); it prints nothing for the items.</li>
/// <li>Rebuild the product cubes (<method>BuildProductCubes</method>) when it loaded, when this season was not
/// recorded before, or when the config says they are not built.</li>
/// <li>Take the starting snapshot (<method>OcuRush.Engine.Snapshot.Take</method>) unless it matches this dataset
/// and the registry: then print <b>Snapshot: dataset &lt;12 hex&gt; already taken</b>. Prints
/// <b>Snapshot: taken for dataset &lt;12 hex&gt; (&lt;table&gt; &lt;n&gt; rows, ...)</b>.</li>
/// <li>When a game row exists, arm the forecast fetch for the game's next day
/// (<method>OcuRush.Engine.Weather.Ahead</method>, live mode only): a forecast is kept for the run, not for the season, so at a
/// fresh install, where the next step's new game would discard it, none is armed.</li>
/// <li>Do the choice path's reads once (<method>OcuRush.Engine.Choice.Warm</method>), so that the first click of a game is not the first use of that code; its
/// errors are logged and never fail the activation.</li>
/// <li>Print one <b>Season:</b> line, its time covering the whole activation.</li>
/// </ol>
ClassMethod ActivateSeason(id As %String, contentDir As %String = "", replace As %Boolean = 0) As %Status
{
    Try {
        Set tStart = $ZHorolog
        If contentDir = "" Set contentDir = ##class(OcuRush.Engine.Config).Root() _ "content/"
        Set tSC = ##class(OcuRush.Content.Loader).Load(contentDir, id, .tSeason, .tFaults)
        If $$$ISERR(tSC) Return $Select($IsObject($Get(tFaults)): ..FaultsStatus(id, tFaults), 1: tSC)
        Set tPrefix = tSeason.design.idPrefix
        Set tState = ##class(OcuRush.Install.Kit).State(.tDetail)
        If tState = "partial" Set tState = ##class(OcuRush.Install.Kit).State(.tDetail, tPrefix)
        If tState '= "loaded" {
            Return $$$ERROR($$$GeneralError, "The season " _ id _ " needs the kit loaded, and the kit tables are " _ tState _ $Select(tDetail '= "": " (" _ tDetail _ ")", 1: "") _ ".")
        }
        Set tLoadDir = ##class(OcuRush.Install.Kit).LoadDir()
        Set tSC = ..EnsureLoadDir(tLoadDir)
        If $$$ISERR(tSC) Return tSC
        Set tSC = tSeason.design.%JSONExportToString(.tDesign)
        If $$$ISERR(tSC) Return tSC
        Set tOut = ##class(%File).NormalizeDirectory(##class(OcuRush.Install.Kit).WorkDir() _ "season/" _ id)
        Set tSC = ##class(OcuRush.Season.Generator).Generate(tDesign, tLoadDir, tOut, .tSummary, tSeason.dayZero)
        If $$$ISERR(tSC) Return tSC
        Set tSC = ..Source(contentDir, id, tSeason, .tSource)
        If $$$ISERR(tSC) Return tSC
        Set tDataset = tSummary.dataset
        Kill tByName, tGenerated, tLoaders
        Set tLoaders = []
        Set tIter = ##class(OcuRush.Install.KitManifest).Get().files.%GetIterator()
        While tIter.%GetNext(, .tEntry) {
            Set tByName($Select(tEntry.%IsDefined("loadAs"): tEntry.loadAs, 1: tEntry.file)) = tEntry
        }
        Set tIter = tSummary.files.%GetIterator()
        While tIter.%GetNext(, .tFile) {
            If 'tFile.generatedRows Continue
            Set tEntry = tByName(tFile.file)
            Set tGenerated(tEntry.table) = tFile.generatedRows
            Do tLoaders.%Push(tEntry.loader)
        }
        Set tTables = ##class(OcuRush.Install.Kit).Tables()
        Set tSC = ##class(OcuRush.Product.Dataset).KitTableCounts(tTables, .tHeld, "", tPrefix _ "-")
        If $$$ISERR(tSC) Return tSC
        Set tAny = 0, tFirstOff = ""
        Set tIter = tTables.%GetIterator()
        While tIter.%GetNext(, .tTable) {
            If tHeld(tTable) > 0 Set tAny = 1
            If (tHeld(tTable) '= +$Get(tGenerated(tTable))) && (tFirstOff = "") Set tFirstOff = tTable
        }
        Set tActive = ##class(OcuRush.Season.Active).Id(), tActivePrefix = ##class(OcuRush.Season.Active).Prefix()
        Set tOld = 0
        If (tActive '= "") && ((tActive '= id) || (tActivePrefix '= tPrefix)) {
            Set tSC = ##class(OcuRush.Product.Dataset).KitTableCounts(tTables, .tOther, "", tActivePrefix _ "-")
            If $$$ISERR(tSC) Return tSC
            Set tIter = tTables.%GetIterator()
            While tIter.%GetNext(, .tTable) {
                If tOther(tTable) > 0 Set tOld = 1
            }
        }
        Set tRecorded = (tActive = id) && (##class(OcuRush.Season.Active).Dataset() = tDataset)
        If 'replace {
            If tOld && (tActive '= id) {
                Return $$$ERROR($$$GeneralError, "The season " _ tActive _ " is active and its rows are loaded, so the season " _ id _ " is not activated. Replacing a season's rows needs ReloadSeason or a fresh instance.")
            }
            If (tActive = id) && 'tRecorded && (tAny || tOld) {
                Return $$$ERROR($$$GeneralError, "The design of the season " _ id _ " changed and its rows are already loaded, so replacing them needs ReloadSeason or a fresh instance.")
            }
            If tAny && (tFirstOff '= "") {
                Return $$$ERROR($$$GeneralError, "The season " _ id _ " holds " _ +$Get(tHeld(tFirstOff)) _ " rows in " _ tFirstOff _ " and its dataset has " _ +$Get(tGenerated(tFirstOff)) _ "; the installer deletes no product data, so it stops here.")
            }
        }
        Set tRemove = replace && (tAny || tOld) && ('tRecorded || (tAny && (tFirstOff '= "")))
        Set tReset = '##class(OcuRush.Engine.Snapshot).Matches(tDataset) && (##class(OcuRush.Engine.Snapshot).Dataset() '= "") && (##class(OcuRush.Engine.Snapshot).Dataset() = ##class(OcuRush.Season.Active).Dataset())
        If tReset {
            Set tSC = ##class(OcuRush.Engine.Reset).Precondition(1)
            If $$$ISERR(tSC) Return tSC
            Set tSC = ##class(OcuRush.Engine.Turn).Hold()
            If $$$ISERR(tSC) Return tSC
            Try {
                Set tSC = ##class(OcuRush.Engine.Reset).Reset(1)
            } Catch ex {
                Set tSC = ex.AsStatus()
            }
            Do ##class(OcuRush.Engine.Turn).Free()
            If $$$ISERR(tSC) Return tSC
        }
        If tRemove {
            Do ##class(OcuRush.Engine.Config).SetProductCubesBuilt(0)
            Set tPrefixes = $ListBuild(tPrefix)
            If (tActivePrefix '= "") && (tActivePrefix '= tPrefix) Set tPrefixes = tPrefixes _ $ListBuild(tActivePrefix)
            Set tSC = ..RemoveSeasonRows(tPrefixes)
            If $$$ISERR(tSC) Return tSC
            Set tAny = 0
        }
        Set tLoad = 'tAny && (tLoaders.%Size() > 0)
        If tLoad {
            Do ##class(OcuRush.Engine.Config).SetProductCubesBuilt(0)
            Set tSC = ##class(OcuRush.Product.Dataset).LoadKit(tOut _ "additions", tLoaders)
            If $$$ISERR(tSC) Return tSC
        }
        Set tSC = ##class(OcuRush.Season.Active).Keep(tSeason, tDataset, .tGenerated, tSource)
        If $$$ISERR(tSC) Return tSC
        Set tSC = ..CheckSeasonCounts(tPrefix, .tGenerated)
        If $$$ISERR(tSC) Return tSC
        Set tSC = ..EnsureKpis(tSeason)
        If $$$ISERR(tSC) Return tSC
        Set tSC = ##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).List(tSeason.rules.maxScenesPerDay))
        If $$$ISERR(tSC) Return ..StepError("ActivateSeason", "the production items", tSC)
        If tLoad || 'tRecorded || '##class(OcuRush.Engine.Config).ProductCubesBuilt() {
            Set tSC = ..BuildProductCubes()
            If $$$ISERR(tSC) Return tSC
        }
        Set tSC = ..EnsureSnapshot(tDataset)
        If $$$ISERR(tSC) Return tSC
        Set tGame = ##class(OcuRush.Store.Game).Current()
        If $IsObject(tGame) Do ##class(OcuRush.Engine.Weather).Ahead(##class(OcuRush.Engine.Reset).Run(), tGame.Day, $Select(tGame.Day + 1 <= tSeason.days.Count(): tGame.Day + 1, 1: ""))
        Do ##class(OcuRush.Engine.Choice).Warm()
        Set tHash = $Extract(tDataset, 1, 12)
        If 'tLoad {
            Write "Season: ", id, " active; dataset ", tHash, " already loaded", !
        } Else {
            Set tRows = 0, tText = "", tTable = ""
            For {
                Set tTable = $Order(tGenerated(tTable))
                Quit:tTable=""
                Set tRows = tRows + tGenerated(tTable)
                Set tText = tText _ $Select(tText = "": "", 1: ", ") _ tTable _ " " _ tGenerated(tTable)
            }
            Write "Season: ", id, " active; loaded ", tRows, " generated ", $Select(tRows = 1: "row", 1: "rows"), $Select(tText '= "": " (" _ tText _ ")", 1: ""), " in ", $FNumber($ZHorolog - tStart, "", 1), " s; dataset ", tHash, !
        }
    } Catch ex {
        Return $$$ERROR($$$GeneralError, "ActivateSeason stopped on a runtime error: " _ ex.DisplayString())
    }
    Return $$$OK
}

/// The hashes of the files the season <var>id</var> was loaded from in the content folder <var>contentDir</var>: <var>source</var> is
/// <b>$ListBuild(&lt;season folder hash&gt;, &lt;inputs hash&gt;)</b> (<method>OcuRush.Content.Loader.Hash</method>, and <method>OcuRush.Content.Loader.FilesHash</method>
/// of the files <method>OcuRush.Content.Loader.Inputs</method> names for <var>season</var>), which <method>OcuRush.Season.Active.Keep</method>
/// records and <method>OcuRush.Engine.PlayThrough.Run</method> compares. An error, and <var>source</var> "", when a file cannot be read.
ClassMethod Source(contentDir As %String, id As %String, season As %RegisteredObject, Output source As %List) As %Status
{
    Set source = ""
    Set tSC = ##class(OcuRush.Content.Loader).Hash(contentDir, id, .tHash)
    If $$$ISERR(tSC) Return tSC
    Set tSC = ##class(OcuRush.Content.Loader).FilesHash(contentDir, ##class(OcuRush.Content.Loader).Inputs(season), .tInputs)
    If $$$ISERR(tSC) Return tSC
    Set source = $ListBuild(tHash, tInputs)
    Return $$$OK
}

/// Deletes, through the documented data API, every row of the kit tables whose uid starts with a prefix of <var>prefixes</var> (a $List of season
/// prefixes without the dash): table by table, children first (the kit manifest's load order reversed), a table's rows in
/// <method>OcuRush.Engine.Reset.PatchBack</method>'s workers (<method>OcuRush.Product.Dataset.KitTableUids</method> lists the uids). A kit row never
/// starts with a season prefix (the generator refuses a prefix that starts a kit uid), and a game row starts <b>OCR-</b>, a prefix the content loader
/// refuses, so neither is deleted. Stops at the first table that fails.
ClassMethod RemoveSeasonRows(prefixes As %List) As %Status [ Private ]
{
    Set tFiles = ##class(OcuRush.Install.KitManifest).Get().files
    For i = tFiles.%Size() - 1:-1:0 {
        Set tEntry = tFiles.%Get(i)
        Set tPointer = 0
        While $ListNext(prefixes, tPointer, tPrefix) {
            Set tSC = ##class(OcuRush.Product.Dataset).KitTableUids(tEntry.table, tPrefix _ "-", .tUids)
            If $$$ISERR(tSC) Return tSC
            If 'tUids.%Size() Continue
            Set tCalls = [], tIter = tUids.%GetIterator()
            While tIter.%GetNext(, .tUid) {
                Do tCalls.%Push({"action": "delete", "uid": (tUid)})
            }
            Set tSC = ##class(OcuRush.Engine.Reset).PatchBack(tEntry, tCalls, "")
            If $$$ISERR(tSC) Return tSC
        }
    }
    Return $$$OK
}

/// Puts the season <var>id</var> from <var>contentDir</var> (empty: <b>content/</b> under the installed root) into the running instance and starts a new game,
/// with the turn held throughout (<method>OcuRush.Engine.Turn.Hold</method>; AD-6). It refuses, changing nothing, when the turn stays busy for its
/// usual wait, when no season is active, when the content has faults (it prints one <b>Reload: fault &lt;file&gt; &lt;path&gt;: &lt;message&gt;</b> line for
/// each), when a player holds the seat (after the idle rule of <method>OcuRush.Engine.Seat.Gate</method> was applied as any request applies it), and for
/// what <method>ActivateSeason</method> refuses with <var>replace</var> 1. With the same season id, the same design, a snapshot that matches the
/// active dataset, the kit rows and the season's rows as recorded (<method>CheckSeasonCounts</method>) and the product cubes built, it keeps the new
/// copy, updates the KPI definitions and the production's pool sizes, and prints <b>Reload: &lt;id&gt;: scenes and rules
/// loaded; dataset &lt;12 hex&gt; unchanged</b>; otherwise it activates the season in replace mode (its <b>Season:</b> and <b>Snapshot:</b> lines),
/// which also puts back rows that an earlier reload removed and did not load again.
/// Then it starts a new game (<method>StepNewGame</method>, the <b>Game:</b> line). A place in the queue is kept, and nobody is admitted during the
/// reload, because the turn is held.
ClassMethod ReloadContent(id As %String, contentDir As %String = "") As %Status
{
    Set tSC = ##class(OcuRush.Engine.Turn).Hold()
    If $$$ISERR(tSC) Return tSC
    Set tSC = ..ReloadHeld(id, contentDir)
    Do ##class(OcuRush.Engine.Turn).Free()
    Return tSC
}

/// The steps of <method>ReloadContent</method>, with the turn held by the caller.
ClassMethod ReloadHeld(id As %String, contentDir As %String) As %Status [ Private ]
{
    Try {
        If contentDir = "" Set contentDir = ##class(OcuRush.Engine.Config).Root() _ "content/"
        Set tActive = ##class(OcuRush.Season.Active).Id()
        If tActive = "" {
            Return $$$ERROR($$$GeneralError, "No season is active, so there is nothing to reload; the season " _ id _ " was not loaded and nothing was changed. Run the installer first.")
        }
        Set tSC = ##class(OcuRush.Content.Loader).Load(contentDir, id, .tSeason, .tFaults)
        If $$$ISERR(tSC) {
            If '$IsObject($Get(tFaults)) Return tSC
            Set tIter = tFaults.%GetIterator()
            While tIter.%GetNext(, .tFault) {
                Write "Reload: fault ", tFault.file, " ", tFault.path, ": ", tFault.message, !
            }
            Return ..FaultsStatus(id, tFaults)
        }
        Set tSC = ##class(OcuRush.Engine.Seat).Gate("", .tView, .tDue)
        If $$$ISERR(tSC) Return tSC
        If ##class(OcuRush.Engine.Seat).Held() {
            Return $$$ERROR($$$GeneralError, "The seat is held by a player, so the season " _ id _ " was not reloaded and nothing was changed. The player can give up the seat, or it ends after its idle time; then run the reload again.")
        }
        Set tSC = tSeason.design.%JSONExportToString(.tDesign)
        If $$$ISERR(tSC) Return tSC
        Set tSC = ##class(OcuRush.Season.Active).Copy(.tCopy)
        If $$$ISERR(tSC) Return tSC
        Set tSC = tCopy.design.%JSONExportToString(.tActiveDesign)
        If $$$ISERR(tSC) Return tSC
        Set tDataset = ##class(OcuRush.Season.Active).Dataset()
        Do ##class(OcuRush.Season.Active).Generated(.tGenerated)
        If (tActive = id) && (tDesign = tActiveDesign) && (tSeason.dayZero = tCopy.dayZero) && ##class(OcuRush.Engine.Snapshot).Matches(tDataset) && ##class(OcuRush.Engine.Config).ProductCubesBuilt() && $$$ISOK(..CheckSeasonCounts(##class(OcuRush.Season.Active).Prefix(), .tGenerated)) {
            Set tSC = ..Source(contentDir, id, tSeason, .tSource)
            If $$$ISERR(tSC) Return tSC
            Set tSC = ##class(OcuRush.Season.Active).Keep(tSeason, tDataset, .tGenerated, tSource)
            If $$$ISERR(tSC) Return tSC
            Set tSC = ..EnsureKpis(tSeason)
            If $$$ISERR(tSC) Return tSC
            Set tSC = ##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).List(tSeason.rules.maxScenesPerDay))
            If $$$ISERR(tSC) Return ..StepError("ReloadContent", "the production items", tSC)
            Write "Reload: ", id, ": scenes and rules loaded; dataset ", $Extract(tDataset, 1, 12), " unchanged", !
        } Else {
            Set tSC = ..ActivateSeason(id, contentDir, 1)
            If $$$ISERR(tSC) Return tSC
        }
        Return ..StepNewGame("", "")
    } Catch ex {
        Return $$$ERROR($$$GeneralError, "ReloadContent stopped on a runtime error: " _ ex.DisplayString())
    }
}

/// Reloads the season <var>id</var> (<method>ReloadContent</method>) and plays it through (<method>OcuRush.Engine.PlayThrough.Run</method>, which
/// writes its report next to the season in <var>contentDir</var> and ends with a new game), holding the turn from the first step to the last
/// (<method>OcuRush.Engine.Turn.Hold</method>). <var>report</var> is the play-through's report; when the turn is busy or the reload refuses it is
/// <b>{season, result: "refused", faults: [&lt;the status text&gt;]}</b>, and the status is the refusal. A reload that succeeded stays in force when the play-through finds a fault:
/// the status is then the play-through's and the game is at day 0.
ClassMethod ReloadSeason(id As %String, contentDir As %String = "", Output report As %DynamicObject) As %Status
{
    Set report = {"season": (id), "result": "refused", "faults": []}
    Set tSC = ##class(OcuRush.Engine.Turn).Hold()
    If $$$ISERR(tSC) {
        Do report.faults.%Push($System.Status.GetOneStatusText(tSC))
        Return tSC
    }
    Try {
        Set tSC = ..ReloadContent(id, contentDir)
        If $$$ISERR(tSC) {
            Do report.faults.%Push($System.Status.GetOneStatusText(tSC))
        } Else {
            Set tSC = ##class(OcuRush.Engine.PlayThrough).Run(id, .report, contentDir)
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
        Do report.faults.%Push($System.Status.GetOneStatusText(tSC))
    }
    Do ##class(OcuRush.Engine.Turn).Free()
    Return tSC
}

/// Makes the issue-raising KPI definition of each event kind that the scenes of <var>season</var> (an
/// <class>OcuRush.Content.Season</class>, typed loosely because this class compiles before the content classes exist) use exist as
/// <class>OcuRush.Install.KpiDefinitions</class> lists it, with the season's rules (AD-2, AD-4: the condition of the humidity KPI is built from the season's damp-air line, so a changed
/// line changes the definition). The kinds are the distinct
/// <b>trigger.kind</b> of the scenes, in the declared order. First every kind's entry is resolved: a kind with no entry is
/// an error that names it, and then nothing is sent. Then, for each kind, the service user is given its cube's listing
/// access (<method>OcuRush.Product.Security.EnsureKpiListingAccess</method>) and the definition is made or updated
/// (<method>OcuRush.Product.Issues.EnsureKpiDefinition</method>). Last, the business KPIs of
/// <class>OcuRush.Install.KpiDefinitions</class> (<b>business</b>, which raise no issue) are made or updated the same way for every
/// season, with no listing access. Prints nothing.
ClassMethod EnsureKpis(season As %RegisteredObject) As %Status
{
    Set tWork = [], tMissing = ""
    For i = 1:1:season.sceneObjects.Count() {
        Set tKind = season.sceneObjects.GetAt(i).trigger.kind
        If $Data(tSeen(tKind)) Continue
        Set tSeen(tKind) = ""
        Try {
            Set tDefinition = ##class(OcuRush.Install.KpiDefinitions).ForKind(tKind, season.rules)
        } Catch tEx {
            Return ..StepError("EnsureKpis", "the KPI definition of the kind " _ tKind, tEx.AsStatus())
        }
        If tDefinition = "" {
            Set tMissing = tMissing _ $Select(tMissing = "": "", 1: ", ") _ tKind
            Continue
        }
        Do tWork.%Push(tDefinition)
    }
    If tMissing '= "" {
        Return $$$ERROR($$$GeneralError, "The season " _ season.id _ " has scenes for the event kind " _ tMissing _ ", and OcuRush.Install.KpiDefinitions lists no KPI definition for it, so no KPI was made.")
    }
    Set tIter = tWork.%GetIterator()
    While tIter.%GetNext(, .tDefinition) {
        Set tSC = ##class(OcuRush.Product.Security).EnsureKpiListingAccess(tDefinition.deepseeKpiSpec.cube)
        If $$$ISERR(tSC) Return ..StepError("EnsureKpis", "the listing access for " _ tDefinition.name, tSC)
        Set tSC = ##class(OcuRush.Product.Issues).EnsureKpiDefinition(tDefinition, .tChange)
        If $$$ISERR(tSC) Return ..StepError("EnsureKpis", "the KPI definition " _ tDefinition.name, tSC)
    }
    Set tIter = ##class(OcuRush.Install.KpiDefinitions).List().business.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tSC = ##class(OcuRush.Product.Issues).EnsureKpiDefinition(tEntry.definition, .tChange)
        If $$$ISERR(tSC) Return ..StepError("EnsureKpis", "the KPI definition " _ tEntry.definition.name, tSC)
    }
    Return $$$OK
}

/// Makes the starting snapshot (<class>OcuRush.Engine.Snapshot</class>) the one for <var>dataset</var> and the current
/// registry and prints its <b>Snapshot:</b> line: one that matches is kept, any other is replaced. A game's changes are never the
/// target: <method>ActivateSeason</method> has reset the game to the old snapshot before it changed anything.
ClassMethod EnsureSnapshot(dataset As %String) As %Status [ Private ]
{
    Set tHash = $Extract(dataset, 1, 12)
    If ##class(OcuRush.Engine.Snapshot).Matches(dataset) {
        Write "Snapshot: dataset ", tHash, " already taken", !
        Return $$$OK
    }
    Set tSC = ##class(OcuRush.Engine.Snapshot).Take(dataset)
    If $$$ISERR(tSC) Return tSC
    Do ##class(OcuRush.Engine.Snapshot).RowCounts(.tCounts)
    Set tText = "", tTable = ""
    For {
        Set tTable = $Order(tCounts(tTable))
        Quit:tTable=""
        Set tText = tText _ $Select(tText = "": "", 1: ", ") _ tTable _ " " _ tCounts(tTable) _ $Select(tCounts(tTable) = 1: " row", 1: " rows")
    }
    Write "Snapshot: taken for dataset ", tHash, $Select(tText '= "": " (" _ tText _ ")", 1: ""), !
    Return $$$OK
}

/// The error status for the faults of a season that was not accepted: plain words naming each fault's file, path
/// and message.
ClassMethod FaultsStatus(id As %String, faults As %DynamicArray) As %Status [ Private ]
{
    Set tText = ""
    Set tIter = faults.%GetIterator()
    While tIter.%GetNext(, .tFault) {
        Set tText = tText _ " " _ tFault.file _ " " _ tFault.path _ ": " _ tFault.message
    }
    Return $$$ERROR($$$GeneralError, "The season " _ id _ " was not accepted and nothing was changed:" _ tText)
}

/// Makes sure <var>dir</var> holds the files the product's loader reads: when any manifest file is missing there,
/// the load folder is prepared again from the fetched kit.
ClassMethod EnsureLoadDir(dir As %String) As %Status [ Private ]
{
    Set tIter = ##class(OcuRush.Install.KitManifest).Get().files.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If '##class(%File).Exists(##class(%File).NormalizeFilename($Select(tEntry.%IsDefined("loadAs"): tEntry.loadAs, 1: tEntry.file), dir)) {
            Return ##class(OcuRush.Install.Kit).PrepareLoad(##class(OcuRush.Install.Kit).KitDir(), dir)
        }
    }
    Return $$$OK
}

/// Checks the tables after a season load: the kit rows (every row that is not <b>OCR-</b> or <var>prefix</var>
/// <b>-</b>) equal the manifest, and the rows of <var>prefix</var> equal <var>generated</var> (the generated row
/// count by table), table by table. The first table out of line is named.
ClassMethod CheckSeasonCounts(prefix As %String, ByRef generated) As %Status
{
    Set tTables = ##class(OcuRush.Install.Kit).Tables()
    Do ##class(OcuRush.Install.Kit).ExpectedCounts(.tExpected)
    Set tSC = ##class(OcuRush.Product.Dataset).KitTableCounts(tTables, .tKit, $ListBuild("OCR-", prefix _ "-"))
    If $$$ISERR(tSC) Return tSC
    Set tSC = ##class(OcuRush.Product.Dataset).KitTableCounts(tTables, .tSeason, "", prefix _ "-")
    If $$$ISERR(tSC) Return tSC
    Set tIter = tTables.%GetIterator()
    While tIter.%GetNext(, .tTable) {
        If tKit(tTable) '= tExpected(tTable) {
            Return $$$ERROR($$$GeneralError, tTable _ " holds " _ tKit(tTable) _ " kit rows; the kit has " _ tExpected(tTable))
        }
        If tSeason(tTable) '= +$Get(generated(tTable)) {
            Return $$$ERROR($$$GeneralError, tTable _ " holds " _ tSeason(tTable) _ " rows of the season; the generator wrote " _ +$Get(generated(tTable)))
        }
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
