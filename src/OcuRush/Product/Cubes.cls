/// The gateway's cube builds (AD-1 exceptions (a), (c) and (d)): the product's cube rebuild and synchronization (the issue cube's included),
/// OcuRush's own cubes and the retry on a cube lock that they use.
Class OcuRush.Product.Cubes Extends OcuRush.Product.Gateway
{

/// The product's cube rebuild task.
Parameter CUBETASK = "SC.Core.Tasks.BuildCubes";

/// The product's on-demand cube synchronization task.
Parameter SYNCHTASK = "SC.Core.Tasks.SynchCube";

/// The product's on-demand synchronization task for its issue cube.
Parameter ISSUESYNCHTASK = "SC.Core.Tasks.SynchIssueCube";

/// The product's error number for a cube lock that is held by another process.
Parameter LOCKERROR = 20005;

/// How many attempts the cube calls of the game make when a cube lock is lost (see <method>RetryOnLock</method>).
Parameter LOCKATTEMPTS = 9;

/// The longest pause, in seconds, between two attempts of those calls. The pauses are <parameter>LOCKSTEP</parameter>, twice that, and so on up to this
/// (0.1, 0.2, 0.4, 0.8, 1.6, then 2 seconds), 9.1 seconds in all over <parameter>LOCKATTEMPTS</parameter> attempts.
Parameter LOCKPAUSE = 2;

/// The first pause, in seconds, after a lost cube lock. A lock that the product reports at once is retried this soon, so a player's click that meets it
/// does not wait a longer step (AD-17: a click is read in 1 second).
Parameter LOCKSTEP = 0.1;

/// Exception (c), the dataset load's cube rebuild: runs the product's own rebuild of every
/// product cube (see <method>RebuildAllCubes</method>), retrying when another process holds a cube
/// lock (see <method>RetryOnLock</method>): up to <var>maxAttempts</var> attempts, the pauses growing to <var>pauseSeconds</var>.
/// <var>attempts</var> returns how many were made. The defaults ("") are <parameter>LOCKATTEMPTS</parameter> and
/// <parameter>LOCKPAUSE</parameter>, which the installer uses. Nothing is written to the current device.
ClassMethod BuildProductCubes(maxAttempts As %Integer = "", pauseSeconds As %Numeric = "", Output attempts As %Integer) As %Status
{
    If maxAttempts = "" Set maxAttempts = ..#LOCKATTEMPTS
    If pauseSeconds = "" Set pauseSeconds = ..#LOCKPAUSE
    Set tCapture = ..CaptureStart()
    Set tSC = ..RetryOnLock($CLASSNAME(), "RebuildAllCubes", maxAttempts, pauseSeconds, .attempts)
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (a), on-demand cube synchronization: runs the product's synchronization task
/// (<parameter>SYNCHTASK</parameter>, its OnTask method; the product has no REST call for it) once through
/// <method>SynchAllCubes</method>, which brings every product cube up to date with its fact table and checks the
/// <b>synch</b> row each cube's synchronization writes to the cube event log. A cube lock that another process holds makes the
/// product's synchronization wait for it inside the task (its lock wait is 30 seconds); a lost lock that the task reports (the error
/// <parameter>LOCKERROR</parameter> in its status or in a finished row it wrote) is retried through <method>RetryOnLock</method>
/// (<parameter>LOCKATTEMPTS</parameter> attempts, the pauses growing from <parameter>LOCKSTEP</parameter> to <parameter>LOCKPAUSE</parameter>). The task returns only after it has finished every row it wrote, so a <b>synch</b> row with no finish time belongs to another
/// process and is ignored (<method>CheckEventRows</method>). Nothing is written to the current device: what the task
/// prints, a line per cube, is captured and discarded. <var>attempts</var> returns how many calls <method>RetryOnLock</method> made.
ClassMethod SynchProductCubes(Output attempts As %Integer) As %Status
{
    Set tCapture = ..CaptureStart()
    Set tSC = ..RetryOnLock($CLASSNAME(), "SynchAllCubes", ..#LOCKATTEMPTS, ..#LOCKPAUSE, .attempts)
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (a), on-demand cube synchronization: the product's issue cube. Runs the product's issue cube synchronization task
/// (<parameter>ISSUESYNCHTASK</parameter>, its OnTask method; the product has no REST call for it) once through
/// <method>SynchAllCubes</method>, which checks the <b>synch</b> rows the task wrote to the cube event log (<method>CheckEventRows</method>:
/// an error when it wrote none or one failed; a row that another process has not finished is ignored). It goes through
/// <method>RetryOnLock</method>, as <method>SynchProductCubes</method> does. Nothing is written to the current
/// device: what the task prints is captured and discarded.
ClassMethod SynchIssueCube() As %Status
{
    Set tCapture = ..CaptureStart()
    Set tSC = ..RetryOnLock($CLASSNAME(), "SynchAllCubes", ..#LOCKATTEMPTS, ..#LOCKPAUSE, , ..#ISSUESYNCHTASK)
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (a), on-demand cube synchronization: runs the product's synchronization task
/// (<var>task</var>, its OnTask method; "" is <parameter>SYNCHTASK</parameter>, the task of every product cube) once and then reads the cube event log, as
/// <method>RebuildAllCubes</method> does for the cube task: <method>CheckEventRows</method> checks every <b>synch</b>
/// row the task wrote. What the task prints is captured and discarded.
Method SynchAllCubes(task As %String = "") As %Status
{
    Set tLast = ..LastCubeEventId()
    Set tCapture = ..CaptureStart()
    Try {
        Set tSC = $Method($ClassMethod($Select(task = "": ..#SYNCHTASK, 1: task), "%New"), "OnTask")
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ..CaptureStop(tCapture)
    If $$$ISERR(tSC) Return tSC
    Return ..CheckEventRows(tLast, "synch")
}

/// Exception (c), the dataset load's cube rebuild: runs the product's cube task
/// (<parameter>CUBETASK</parameter>, its OnTask method) once and then reads the cube event log. The task
/// reports success when one cube's build lost its lock to another process, so every <b>build</b> row
/// it wrote is checked (<method>CheckEventRows</method>). Returns the task's own error if it has one; an error saying the
/// task built no cube when it wrote no build row; the failures of any build row it wrote whose error is not the lock error
/// <parameter>LOCKERROR</parameter>, at once; otherwise the lock failures combined, so that
/// <method>RetryOnLock</method> retries; otherwise OK. A build row that another process has not finished is ignored. What the
/// task prints is captured and discarded.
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
    Return ..CheckEventRows(tLast, "build")
}

/// Exception (c) and (a), a read of the cube event log: checks every row of the kind <var>event</var> (<b>build</b>
/// or <b>synch</b>) written after the event ID <var>last</var>. The product's task has finished every row it wrote
/// when it returns, so a row with no finish time belongs to another process that is still writing it: it is ignored,
/// neither a failure nor a lock failure, and does not count as a row of the task's own. No row of the task's own is an error that
/// says the task wrote none (for <b>build</b>, that it built no cube); a failed row whose error is not the lock error
/// <parameter>LOCKERROR</parameter> is returned at once, with every such failure combined; otherwise the lock
/// failures of the task's own rows combined, so that <method>RetryOnLock</method> retries; otherwise OK.
ClassMethod CheckEventRows(last As %Integer, event As %String) As %Status [ Private ]
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID FROM %DeepSee_CubeManager.CubeEvent WHERE ID > ? AND CubeEvent = ? ORDER BY ID", last, event)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "Reading the cube event log failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    Set tRows = 0, tLocked = $$$OK, tOther = $$$OK
    While tRS.%Next() {
        Set tEvent = ##class(%DeepSee.CubeManager.CubeEvent).%OpenId(tRS.%GetData(1))
        If $IsObject(tEvent), tEvent.FinishTime = "" Continue
        Set tRows = tRows + 1
        If '$IsObject(tEvent) Continue
        Set tStatus = tEvent.EventStatus
        If $$$ISOK(tStatus) Continue
        If ("," _ $System.Status.GetErrorCodes(tStatus) _ ",") [ ("," _ ..#LOCKERROR _ ",") {
            Set tLocked = $$$ADDSC(tLocked, tStatus)
        } Else {
            Set tOther = $$$ADDSC(tOther, tStatus)
        }
    }
    If tRows = 0 {
        If event = "build" Return $$$ERROR($$$GeneralError, "The product's cube task built no cube: it wrote no build row to the cube event log.")
        Return $$$ERROR($$$GeneralError, "The product's synchronization task wrote no " _ event _ " row to the cube event log.")
    }
    If $$$ISERR(tOther) Return tOther
    Return tLocked
}

/// Exception (c), a read of the cube event log: the highest event ID, 0 when the log is empty.
ClassMethod LastCubeEventId() As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT MAX(ID) FROM %DeepSee_CubeManager.CubeEvent")
    If (tRS.%SQLCODE < 0) || 'tRS.%Next() Return 0
    Return +tRS.%GetData(1)
}

/// Exception (c), a read of the cube event log: how many finished rows written after the event ID <var>after</var>, of any cube, event kind and user, carry the
/// lock error <parameter>LOCKERROR</parameter> in their status. A row with no finish time is not counted.
ClassMethod LockRows(after As %Integer) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID FROM %DeepSee_CubeManager.CubeEvent WHERE ID > ? ORDER BY ID", +after)
    If tRS.%SQLCODE < 0 Return 0
    Set tCount = 0
    While tRS.%Next() {
        Set tEvent = ##class(%DeepSee.CubeManager.CubeEvent).%OpenId(tRS.%GetData(1))
        If '$IsObject(tEvent) || (tEvent.FinishTime = "") Continue
        Set tStatus = tEvent.EventStatus
        If $$$ISOK(tStatus) Continue
        If ("," _ $System.Status.GetErrorCodes(tStatus) _ ",") [ ("," _ ..#LOCKERROR _ ",") Set tCount = tCount + 1
    }
    Return tCount
}

/// Exception (c), a read of the cube event log: the latest row of the event kind <var>event</var> (<b>build</b> or
/// <b>synch</b>) of the cube <var>cube</var> (the name in any case) as a dynamic object with <b>found</b> (false when
/// there is none, and then nothing else), <b>id</b>, <b>size</b> (the cube's fact count, "" when the build did not
/// finish), <b>facts</b> (the facts the event updated, "" when it recorded none), <b>ok</b> (true when the row's status
/// is OK), <b>codes</b> (the row's error numbers, comma separated, "" when OK) and <b>message</b> (the row's status
/// text without the error prefix, "" when OK). A build that is under way reads as not OK.
ClassMethod LatestCubeBuild(cube As %String, event As %String = "build") As %DynamicObject
{
    Set tResult = {"found": false}
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT TOP 1 ID FROM %DeepSee_CubeManager.CubeEvent WHERE CubeKey = ? AND CubeEvent = ? ORDER BY ID DESC", $ZConvert(cube, "U"), event)
    If (tRS.%SQLCODE < 0) || 'tRS.%Next() Return tResult
    Set tEvent = ##class(%DeepSee.CubeManager.CubeEvent).%OpenId(tRS.%GetData(1))
    If '$IsObject(tEvent) Return tResult
    Set tStatus = tEvent.EventStatus
    Set tOK = $$$ISOK(tStatus)
    Set tResult = {"found": true, "id": (+tEvent.%Id()), "size": (tEvent.CubeSize), "facts": (tEvent.FactsUpdated), "ok": (tOK), "codes": ($Select(tOK: "", 1: $System.Status.GetErrorCodes(tStatus))), "message": ($Select(tOK: "", 1: $System.Status.GetOneStatusText(tStatus)))}
    Return tResult
}

/// Creates an instance of <var>class</var> and calls its <var>method</var> (with <var>args</var>, returning
/// a status), up to <var>maxAttempts</var> times. A status whose error numbers include the lock
/// error 20005 is retried after a pause; any other status or error is returned at
/// once. The pause after the first attempt is <parameter>LOCKSTEP</parameter>, and each later pause is twice the one before, up to
/// <var>pauseSeconds</var> (no pause at all when that is 0), so that a lock lost at once costs a click a tenth of a second, and a lock that stays lost is still waited
/// for. <var>attempts</var> returns how many calls were made. When every attempt hit the lock the
/// status says so in plain words and ends with the last attempt's own text, closed with a period so
/// that a caller can add a sentence. The product call this makes falls under its caller's exception:
/// (c) when <method>BuildProductCubes</method> calls it, (a) when <method>SynchProductCubes</method> does and (d) when
/// <method>BuildOwnCubes</method> does, and (a) when <method>SynchIssueCube</method> does.
ClassMethod RetryOnLock(class As %String, method As %String, maxAttempts As %Integer, pauseSeconds As %Numeric, Output attempts As %Integer, args...) As %Status
{
    Set attempts = 0
    Set tSC = $$$OK
    Set tPause = ..#LOCKSTEP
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
        If attempts < maxAttempts {
            Hang $Select(tPause < pauseSeconds: tPause, 1: pauseSeconds)
            Set tPause = tPause * 2
        }
    }
    Set tText = $System.Status.GetOneStatusText(tSC)
    Return $$$ERROR($$$GeneralError, "The cube work " _ class _ ":" _ method _ " was locked on all " _ maxAttempts _ " attempts, up to " _ pauseSeconds _ " seconds apart; the last attempt said: " _ tText _ $Select($Extract(tText, *) = ".": "", 1: "."))
}

/// Exception (d), building OcuRush's own cubes: builds each cube named in <var>cubes</var> (a dynamic
/// array of cube names, for example <b>OcuRushEventCube</b>) in order with <method>BuildOwnCube</method>,
/// retrying a build that loses its lock to another process (see <method>RetryOnLock</method>): up to
/// <var>maxAttempts</var> attempts per cube, the pauses growing to <var>pauseSeconds</var> (the defaults, "", are <parameter>LOCKATTEMPTS</parameter> and
/// <parameter>LOCKPAUSE</parameter>). <var>attempts</var> returns the most
/// attempts any one cube needed. <var>facts</var>, subscripted by cube name as listed, returns the fact count of
/// each cube's latest build. Stops at the first cube that fails; <var>failed</var> returns its name, "" when none
/// failed. Nothing is written to the current device.
ClassMethod BuildOwnCubes(cubes As %DynamicArray, maxAttempts As %Integer = "", pauseSeconds As %Numeric = "", Output attempts As %Integer, Output facts, Output failed As %String) As %Status
{
    If maxAttempts = "" Set maxAttempts = ..#LOCKATTEMPTS
    If pauseSeconds = "" Set pauseSeconds = ..#LOCKPAUSE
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

}
