/// Tests of the gateway's product cube rebuild and synchronization when another process holds a cube's lock (on
/// <b>SalesShipmentCube</b>, or on the ledger cube for the board's sync) or is still writing its own cube event rows. <class>OcuRush.Test.SynchDouble</class> stands in for the product's
/// minute synch, and <class>OcuRush.Test.CubeTaskDouble</class> stands in for the product's cube task
/// where a test needs a build the product does not make, and, with its writer, for another process that keeps writing unfinished
/// <b>synch</b> rows. Needs an installed instance. After each test the
/// doubles are stopped and their log rows deleted, a cube a test left unbuilt is rebuilt and
/// <b>ProductCubesBuilt</b> is put back.
Class OcuRush.Test.CubeBuild Extends OcuRush.Test.ScratchCase
{

/// The product cube whose lock most tests hold.
Parameter CUBE = "SalesShipmentCube";

/// <b>ProductCubesBuilt</b> as it was before the running test.
Property Built As %Boolean;

/// The tests build cubes over the installed kit; a run on an instance without it stops here with a
/// message that says what is missing.
Method OnBeforeAllTests() As %Status
{
    Set tState = ##class(OcuRush.Install.Kit).State(.tDetail)
    If tState '= "loaded" {
        Return $$$ERROR($$$GeneralError, "OcuRush.Test.CubeBuild needs an installed instance: the kit state is " _ tState _ " (" _ tDetail _ ").")
    }
    Return $$$OK
}

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

Method OnBeforeOneTest(testname As %String) As %Status
{
    Set ..Built = ##class(OcuRush.Engine.Config).ProductCubesBuilt()
    Return $$$OK
}

/// Lets the locks go (this cube's and the ledger cube's), stops the task double's writer and deletes every row the task double wrote, rebuilds the product cubes when the
/// cube's latest build did not succeed, and restores <b>ProductCubesBuilt</b>; returns the status of
/// all of it with the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    Set tSC = ##class(OcuRush.Test.SynchDouble).Stop(..#CUBE)
    Set tSC = $$$ADDSC(tSC, ##class(OcuRush.Test.SynchDouble).Stop(##class(OcuRush.Engine.Board).#CUBE))
    Set tSC = $$$ADDSC(tSC, ##class(OcuRush.Test.CubeTaskDouble).Reset())
    If '##class(OcuRush.Product.Cubes).LatestCubeBuild(..#CUBE).ok {
        Set tSC = $$$ADDSC(tSC, ##class(OcuRush.Product.Cubes).BuildProductCubes())
    }
    Do ##class(OcuRush.Engine.Config).SetProductCubesBuilt(..Built)
    Return $$$ADDSC(tSC, ##super(testname))
}

/// The lock is lost on the first attempt and let go after it: the rebuild succeeds on a later
/// attempt and the cube holds every row of its fact table.
Method TestALockedCubeIsBuiltOnRetry()
{
    Do $$$AssertStatusOK(##class(OcuRush.Test.SynchDouble).Start(..#CUBE, 1, 60), "the lock is held")
    Set tSC = ##class(OcuRush.Product.Cubes).BuildProductCubes(5, 1, .tAttempts)
    Do $$$AssertStatusOK(tSC, "the rebuild succeeds once the lock clears")
    Do $$$AssertTrue(tAttempts >= 2, "the lost lock cost an attempt: " _ tAttempts)
    Set tBuild = ##class(OcuRush.Product.Cubes).LatestCubeBuild(..#CUBE)
    Do $$$AssertTrue(tBuild.ok, "the cube's latest build is OK: " _ tBuild.message)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).KitTableCounts(["SC_Data.SalesShipment"], .tCounts), "the table is counted")
    Do $$$AssertEquals(+tBuild.size, +$Get(tCounts("SC_Data.SalesShipment")), "the cube holds every row of the table")
}

/// The lock is held through every attempt: the rebuild fails and the message names the cube.
Method TestALockThatNeverClearsFailsNamingTheCube()
{
    Do $$$AssertStatusOK(##class(OcuRush.Test.SynchDouble).Start(..#CUBE, 0, 120), "the lock is held")
    Set tSC = ##class(OcuRush.Product.Cubes).BuildProductCubes(2, 0, .tAttempts)
    Do $$$AssertStatusNotOK(tSC, "a lock that never clears fails")
    Do $$$AssertEquals(tAttempts, 2, "every attempt was made")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "SALESSHIPMENTCUBE", "the message names the cube: " _ tText)
    Do $$$AssertTrue(tText [ "locked on all 2 attempts", "the message says every attempt was locked: " _ tText)
    Do $$$AssertTrue(tText '[ "ERROR #", "no error prefix is repeated: " _ tText)
}

/// The install's load step with the lock held through every attempt (<parameter>OcuRush.Product.Cubes.LOCKATTEMPTS</parameter> rebuilds; the holder is stopped
/// after the test, so its longest hold costs no time) stops with the cube named and does not record the cubes as built.
Method TestInstallStopsWhileACubeStaysLocked()
{
    Do $$$AssertStatusOK(##class(OcuRush.Test.SynchDouble).Start(..#CUBE, 0, 300), "the lock is held")
    Do ##class(OcuRush.Engine.Config).SetProductCubesBuilt(0)
    Set tSC = ..CallText("OcuRush.Install.Installer", "StepLoadKit", .tText, ##class(OcuRush.Engine.Config).Root(), ##class(OcuRush.Engine.Config).Profile())
    Do $$$AssertStatusNotOK(tSC, "the load step stops")
    Set tMessage = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tMessage [ "SALESSHIPMENTCUBE", "the message names the cube: " _ tMessage)
    Do $$$AssertTrue(tMessage [ "not built", "the message says the cubes are not built: " _ tMessage)
    Do $$$AssertTrue(tMessage [ ". The kit is loaded", "the cube's text ends its sentence before the installer's: " _ tMessage)
    Do $$$AssertTrue(tText '[ "Kit: product cubes built", "the step did not print that the cubes are built: " _ tText)
    Do $$$AssertEquals(##class(OcuRush.Engine.Config).ProductCubesBuilt(), 0, "the cubes are still recorded as not built")
}

/// The install's load step with the lock let go after one failed attempt finishes with the cubes
/// built, on the installer's own retry settings.
Method TestInstallSucceedsWhenALockClears()
{
    Do $$$AssertStatusOK(##class(OcuRush.Test.SynchDouble).Start(..#CUBE, 1, 60), "the lock is held")
    Do ##class(OcuRush.Engine.Config).SetProductCubesBuilt(0)
    Set tSC = ..CallText("OcuRush.Install.Installer", "StepLoadKit", .tText, ##class(OcuRush.Engine.Config).Root(), ##class(OcuRush.Engine.Config).Profile())
    Do $$$AssertStatusOK(tSC, "the load step succeeds once the lock clears")
    Do $$$AssertTrue(tText [ "Kit: product cubes built", "the step printed that the cubes are built: " _ tText)
    Do $$$AssertEquals(##class(OcuRush.Engine.Config).ProductCubesBuilt(), 1, "the cubes are recorded as built")
    Set tBuild = ##class(OcuRush.Product.Cubes).LatestCubeBuild(..#CUBE)
    Do $$$AssertTrue(tBuild.ok, "the cube's latest build is OK: " _ tBuild.message)
}

/// A build row that fails for a reason other than the lock, written next to one that lost its lock,
/// is returned at once, with the product's text once; no retry follows.
Method TestANonLockFailureIsReturnedAtOnce()
{
    Set tMessage = ##class(OcuRush.Test.CubeTaskDouble).#MESSAGE
    Do ##class(OcuRush.Test.CubeTaskDouble).Arm("mixed")
    Set tSC = ##class(OcuRush.Test.GatewayDouble).%New().RebuildAllCubes()
    Do $$$AssertStatusNotOK(tSC, "the failed build is an error")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertEquals($Length(tText, tMessage), 2, "the product's text is kept once: " _ tText)
    Do $$$AssertTrue(tText '[ "ERROR #", "no error prefix is repeated: " _ tText)
    Set tSC = ##class(OcuRush.Test.GatewayDouble).RetryOnLock("OcuRush.Test.GatewayDouble", "RebuildAllCubes", 5, 0, .tAttempts)
    Do $$$AssertStatusNotOK(tSC, "the failure is returned")
    Do $$$AssertEquals(tAttempts, 1, "a failure that is not the lock error is not retried")
}

/// A task that writes no build row built no cube, and that is an error; what the task printed does
/// not reach the current device.
Method TestATaskThatBuildsNothingFails()
{
    Do ##class(OcuRush.Test.CubeTaskDouble).Arm("none")
    Set tSC = ..CallText("OcuRush.Test.GatewayDouble", "RetryOnLock", .tOut, "OcuRush.Test.GatewayDouble", "RebuildAllCubes", 1, 0)
    Do $$$AssertStatusNotOK(tSC, "a task that built nothing is an error")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "built no cube", "the message says no cube was built: " _ tText)
    Do $$$AssertEquals(tOut, "", "nothing reached the current device: " _ tOut)
}

/// A synchronization task whose <b>synch</b> rows hold a failure that is not the lock error, written next to one that lost its
/// lock, is returned at once, with the product's text once, through the retry and through the gateway's own
/// synchronization call; the task's output does not reach the current device.
Method TestASynchFailureIsReturned()
{
    Set tMessage = ##class(OcuRush.Test.CubeTaskDouble).#MESSAGE
    Do ##class(OcuRush.Test.CubeTaskDouble).Arm("mixed", "synch")
    Set tSC = ##class(OcuRush.Test.GatewayDouble).%New().SynchAllCubes()
    Do $$$AssertStatusNotOK(tSC, "the failed synch is an error")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertEquals($Length(tText, tMessage), 2, "the product's text is kept once: " _ tText)
    Do $$$AssertTrue(tText '[ "ERROR #", "no error prefix is repeated: " _ tText)
    Set tSC = ##class(OcuRush.Test.GatewayDouble).RetryOnLock("OcuRush.Test.GatewayDouble", "SynchAllCubes", 5, 0, .tAttempts)
    Do $$$AssertStatusNotOK(tSC, "the failure is returned")
    Do $$$AssertEquals(tAttempts, 1, "a failure that is not the lock error is not retried")
    Set tSC = ..CallText("OcuRush.Test.GatewayDouble", "SynchProductCubes", .tOut)
    Do $$$AssertStatusNotOK(tSC, "the gateway's synchronization call returns the failure")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ tMessage, "with the product's text: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(tOut, "", "nothing reached the current device: " _ tOut)
}

/// A synchronization task that writes no <b>synch</b> row is an error that says so, and is not retried: its OK status is
/// not trusted.
Method TestASynchThatWritesNoRowFails()
{
    Do ##class(OcuRush.Test.CubeTaskDouble).Arm("none", "synch")
    Set tSC = ##class(OcuRush.Test.GatewayDouble).RetryOnLock("OcuRush.Test.GatewayDouble", "SynchAllCubes", 5, 0, .tAttempts)
    Do $$$AssertStatusNotOK(tSC, "a synchronization that wrote no row is an error")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "wrote no synch row", "the message says no synch row was written: " _ tText)
    Do $$$AssertEquals(tAttempts, 1, "it is not retried")
}

/// A row with no finish time is another process's, still being written: the product's task has finished every row it wrote when it returns. It is
/// ignored, so a task whose only other rows are OK succeeds on its first attempt, for <b>synch</b> and <b>build</b>. A finished row that lost its lock
/// beside it is still a lock failure and is retried to the last attempt; a task whose only rows are unfinished wrote none of its own, which is an error that is not retried.
Method TestAnotherProcesssUnfinishedRowIsNotALostLock()
{
    Do ##class(OcuRush.Test.CubeTaskDouble).Arm("unfinished", "synch")
    Set tSC = ##class(OcuRush.Test.GatewayDouble).RetryOnLock("OcuRush.Test.GatewayDouble", "SynchAllCubes", 2, 0, .tAttempts)
    Do $$$AssertStatusOK(tSC, "an unfinished row beside an OK row is no failure")
    Do $$$AssertEquals(tAttempts, 1, "no attempt was repeated")
    Do ##class(OcuRush.Test.CubeTaskDouble).Reset()
    Do ##class(OcuRush.Test.CubeTaskDouble).Arm("unfinished-locked", "synch")
    Set tSC = ##class(OcuRush.Test.GatewayDouble).RetryOnLock("OcuRush.Test.GatewayDouble", "SynchAllCubes", 2, 0, .tAttempts)
    Do $$$AssertStatusNotOK(tSC, "a lost lock of the task's own row is still an error")
    Do $$$AssertEquals(tAttempts, 2, "it is retried")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "locked on all 2 attempts", "the message says every attempt was locked: " _ tText)
    Do ##class(OcuRush.Test.CubeTaskDouble).Reset()
    Do ##class(OcuRush.Test.CubeTaskDouble).Arm("unfinished-only", "synch")
    Set tSC = ##class(OcuRush.Test.GatewayDouble).RetryOnLock("OcuRush.Test.GatewayDouble", "SynchAllCubes", 2, 0, .tAttempts)
    Do $$$AssertStatusNotOK(tSC, "a task whose rows are all unfinished wrote none of its own")
    Do $$$AssertEquals(tAttempts, 1, "it is not retried")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "wrote no synch row", "the message says no synch row was written: " _ tText)
    Do ##class(OcuRush.Test.CubeTaskDouble).Reset()
    Do ##class(OcuRush.Test.CubeTaskDouble).Arm("unfinished", "build")
    Set tSC = ##class(OcuRush.Test.GatewayDouble).RetryOnLock("OcuRush.Test.GatewayDouble", "RebuildAllCubes", 2, 0, .tAttempts)
    Do $$$AssertStatusOK(tSC, "an unfinished build row beside an OK row is no failure")
    Do $$$AssertEquals(tAttempts, 1, "no attempt was repeated")
}

/// The board's cube synchronization (<method>OcuRush.Engine.Reset.SyncCubes</method> of the ledger cube alone, the call a supplier click's state read makes) does not wait on
/// another process's unfinished <b>synch</b> rows: while <class>OcuRush.Test.CubeTaskDouble</class>'s writer keeps writing them, the call returns OK in under 1 second, and the
/// writer wrote rows while it ran. Needs an installed instance.
Method TestTheBoardsSyncDoesNotWaitOnAnotherProcesssUnfinishedRows()
{
    Do $$$AssertStatusOK(##class(OcuRush.Test.CubeTaskDouble).StartWriter(), "the writer of unfinished rows runs")
    Set tBefore = ##class(OcuRush.Test.CubeTaskDouble).WrittenCount()
    Set tStart = $ZHorolog
    Set tSC = ##class(OcuRush.Engine.Reset).SyncCubes([(##class(OcuRush.Engine.Board).#CUBE)])
    Set tSeconds = $ZHorolog - tStart
    Set tAfter = ##class(OcuRush.Test.CubeTaskDouble).WrittenCount()
    Do $$$AssertStatusOK(##class(OcuRush.Test.CubeTaskDouble).StopWriter(), "the writer stops")
    Do $$$AssertStatusOK(tSC, "the sync succeeds beside the writer: " _ $Select($$$ISERR(tSC): $System.Status.GetOneStatusText(tSC), 1: ""))
    Do $$$AssertTrue(tSeconds < 1, "the sync took under 1 second: " _ tSeconds)
    Do $$$AssertTrue(tAfter > tBefore, "the writer wrote rows while the sync ran: " _ tBefore _ " to " _ tAfter)
}

/// A lost cube lock that a synchronization task reports at once (<class>OcuRush.Test.CubeTaskDouble</class>'s <b>locked-once</b> mode: a finished
/// <b>synch</b> row with error 20005 at the first call, an OK row at the second) is retried after the first, short pause: <method>OcuRush.Product.Cubes.SynchProductCubes</method> and
/// <method>OcuRush.Product.Cubes.SynchIssueCube</method> succeed in under half a second (AD-17's click target), with two calls of the task each, and <method>OcuRush.Product.Cubes.SynchProductCubes</method>
/// returns the two attempts in its <var>attempts</var>. Needs an installed instance.
Method TestALockLostAtOnceOnTheBoardsProductSyncIsRetriedAfterAShortPause()
{
    For tMethod = "SynchProductCubes", "SynchIssueCube" {
        Do ##class(OcuRush.Test.CubeTaskDouble).Arm("locked-once", "synch")
        Set tSeconds = ..Timed(.tSC, "OcuRush.Test.GatewayDouble", tMethod, , .tAttempts)
        Do $$$AssertStatusOK(tSC, tMethod _ " succeeds on the second attempt: " _ $Select($$$ISERR(tSC): $System.Status.GetOneStatusText(tSC), 1: ""))
        Do $$$AssertEquals(##class(OcuRush.Test.CubeTaskDouble).Calls(), 2, tMethod _ " made two attempts")
        If tMethod = "SynchProductCubes" Do $$$AssertEquals(tAttempts, 2, tMethod _ " returns its two attempts")
        Do $$$AssertTrue(tSeconds < 0.5, tMethod _ " took under half a second: " _ tSeconds)
    }
}

/// A cube lock that the product holds on the ledger cube (<class>OcuRush.Test.SynchDouble</class> holds the lock the product's synchronization takes, until one build has failed on it)
/// makes the board's sync (<method>OcuRush.Engine.Reset.SyncCubes</method> of the ledger cube alone, the call a supplier click's state read makes) lose the lock once: the product's
/// build waits 1 second for it, and the retry then pauses for the short first step, not for 2 seconds. The sync succeeds in under 2.5 seconds with exactly one lost build row in
/// the cube event log, and the ledger cube's latest build is OK. The sync's probe reads one synchronization attempt, two build attempts and at least one lock row, where a sync that loses no lock reads one attempt each and no lock row. Needs an installed instance.
Method TestALockLostOnTheBoardsLedgerBuildIsRetriedAfterAShortPause()
{
    Set tCube = ##class(OcuRush.Engine.Board).#CUBE
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes([(tCube)], .tClean), "a sync that loses no lock succeeds")
    Do $$$AssertTrue($IsObject(tClean), "and returns its probe")
    If $IsObject(tClean) Do $$$AssertEquals(tClean.synchAttempts _ "/" _ tClean.buildAttempts _ "/" _ tClean.lockRows, "1/1/0", "which reads one attempt each and no lock row: " _ tClean.%ToJSON())
    Do $$$AssertStatusOK(##class(OcuRush.Test.SynchDouble).Start(tCube, 1, 60), "the ledger cube's lock is held until one build has failed on it")
    Set tBefore = ..LastEventId()
    Set tSeconds = ..Timed(.tSC, "OcuRush.Engine.Reset", "SyncCubes", [(tCube)], .tProbe)
    Set tAfter = ..LastEventId()
    Do $$$AssertStatusOK(tSC, "the sync succeeds once the lock is let go: " _ $Select($$$ISERR(tSC): $System.Status.GetOneStatusText(tSC), 1: ""))
    Do $$$AssertEquals(..LostBuildRows(tBefore, tAfter, tCube), 1, "the lock was lost once (one build row of the cube with error 20005 in the window ID " _ tBefore _ " to " _ tAfter _ ")")
    Do $$$AssertTrue(tSeconds < 2.5, "the sync took under 2.5 seconds, the product's 1 second wait and a short pause: " _ tSeconds)
    Do $$$AssertTrue(##class(OcuRush.Product.Cubes).LatestCubeBuild(tCube).ok, "the cube's latest build is OK")
    Do $$$AssertTrue($IsObject(tProbe), "the sync returns its probe")
    If '$IsObject(tProbe) Return
    Do $$$AssertEquals(tProbe.synchAttempts, 1, "the product's synchronization took one attempt")
    Do $$$AssertEquals(tProbe.buildAttempts, 2, "the ledger build took two attempts")
    Do $$$AssertTrue(tProbe.lockRows >= 1, "the probe counts the lost lock row: " _ tProbe.lockRows)
}

/// <method>OcuRush.Product.Cubes.LockRows</method> counts the finished rows after an event ID that carry the lock error, and only those, of any event kind: rows the test writes with
/// <class>OcuRush.Test.CubeTaskDouble</class> that are finished and OK, finished with an error that is not the lock error, or lock errors with no finish time are not counted, a finished lock
/// error of the <b>build</b> kind and of the <b>synch</b> kind are, and a row at or before the ID given is not. Needs an installed instance.
Method TestLockRowsCountsOnlyFinishedRowsWithTheLockError()
{
    Set tLock = $System.Status.Error(20005, ##class(OcuRush.Test.CubeTaskDouble).#CUBEKEY, "OcuRush.Test.CubeTaskDouble")
    Set tBefore = ..LastEventId()
    Do $$$AssertEquals(##class(OcuRush.Product.Cubes).LockRows(tBefore), 0, "no row is written after the ID: no lock row")
    Do $$$AssertStatusOK(##class(OcuRush.Test.CubeTaskDouble).WriteBuild($$$OK, "build"), "a finished OK row is written")
    Do $$$AssertStatusOK(##class(OcuRush.Test.CubeTaskDouble).WriteBuild($$$ERROR($$$GeneralError, ##class(OcuRush.Test.CubeTaskDouble).#MESSAGE), "build"), "a finished row with another error is written")
    Do $$$AssertStatusOK(##class(OcuRush.Test.CubeTaskDouble).WriteBuild(tLock, "build", 1), "an unfinished row with the lock error is written")
    Do $$$AssertEquals(##class(OcuRush.Product.Cubes).LockRows(tBefore), 0, "a finished OK row, a finished row with another error and an unfinished lock row are no lock row")
    Do $$$AssertStatusOK(##class(OcuRush.Test.CubeTaskDouble).WriteBuild(tLock, "build", 0, .tFirst), "a finished build row with the lock error is written")
    Do $$$AssertEquals(##class(OcuRush.Product.Cubes).LockRows(tBefore), 1, "the finished build row with the lock error is the one lock row")
    Do $$$AssertStatusOK(##class(OcuRush.Test.CubeTaskDouble).WriteBuild(tLock, "synch"), "a finished synch row with the lock error is written")
    Do $$$AssertEquals(##class(OcuRush.Product.Cubes).LockRows(tBefore), 2, "a finished synch row with the lock error counts too")
    Do $$$AssertEquals(##class(OcuRush.Product.Cubes).LockRows(tFirst), 1, "a row at the ID given is not counted: only the synch row after it")
}

/// The retry pauses start at <parameter>OcuRush.Product.Cubes.LOCKSTEP</parameter> and double up to the caller's cap: a call that loses its lock on four attempts and succeeds on
/// the fifth, with a cap of 0.2 seconds, pauses 0.1, 0.2, 0.2 and 0.2 seconds (0.7 in all), not 0.4 (no doubling) and not 1.5 (no cap).
Method TestTheRetryPausesDoubleUpToTheCap()
{
    Kill ^||OcuRush.Test.CubeBuildCalls
    Set tStart = $ZHorolog
    Set tSC = ##class(OcuRush.Product.Cubes).RetryOnLock($CLASSNAME(), "LockedFourTimes", 9, 0.2, .tAttempts)
    Set tSeconds = $ZHorolog - tStart
    Do $$$AssertStatusOK(tSC, "the call succeeds on its fifth attempt")
    Do $$$AssertEquals(tAttempts, 5, "five attempts were made")
    Do $$$AssertTrue(tSeconds >= 0.65, "the pauses doubled: at least 0.65 seconds in all: " _ tSeconds)
    Do $$$AssertTrue(tSeconds < 1.4, "the pauses stopped at the cap: under 1.4 seconds in all: " _ tSeconds)
    Kill ^||OcuRush.Test.CubeBuildCalls
}

/// A double that fails with the lock error on its first four calls, then succeeds.
Method LockedFourTimes() As %Status
{
    If $Increment(^||OcuRush.Test.CubeBuildCalls) <= 4 Return $System.Status.Error(20005, "the cube is locked")
    Return $$$OK
}

/// A task that returns its own error is answered with that error at once, even when the build rows
/// it wrote are OK.
Method TestATaskErrorIsReturnedAtOnce()
{
    Do ##class(OcuRush.Test.CubeTaskDouble).Arm("error")
    Set tSC = ##class(OcuRush.Test.GatewayDouble).RetryOnLock("OcuRush.Test.GatewayDouble", "RebuildAllCubes", 5, 0, .tAttempts)
    Do $$$AssertEquals($System.Status.GetOneStatusText(tSC), ##class(OcuRush.Test.CubeTaskDouble).#TASKERROR, "the task's own error is returned")
    Do $$$AssertEquals(tAttempts, 1, "a task error is not retried")
}

/// Calls the class method <var>method</var> of <var>class</var> with <var>arg</var> and returns the seconds it took; <var>status</var> returns its status. <var>result</var> returns the
/// output argument of <b>SyncCubes</b> (its probe, called with a dynamic array) or of <b>SynchProductCubes</b> (its attempts), "" for another call.
ClassMethod Timed(Output status As %Status, class As %String, method As %String, arg As %String = "", Output result) As %Numeric
{
    Set result = ""
    Set tStart = $ZHorolog
    If $IsObject(arg) {
        Set status = $ClassMethod(class, method, arg, .result)
    } ElseIf method = "SynchProductCubes" {
        Set status = $ClassMethod(class, method, .result)
    } Else {
        Set status = $ClassMethod(class, method)
    }
    Return $ZHorolog - tStart
}

/// The number of build rows of the cube <var>cube</var> in the window <var>before</var> (exclusive) to <var>after</var> (inclusive) of the cube event log that were written by this
/// process's user and hold the lock error 20005.
ClassMethod LostBuildRows(before As %Integer, after As %Integer, cube As %String) As %Integer
{
    Set tCount = 0
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID FROM %DeepSee_CubeManager.CubeEvent WHERE ID > ? AND ID <= ? AND CubeEvent = 'build' AND CubeKey = ? AND UserName = ? ORDER BY ID", +before, +after, $ZConvert(cube, "U"), $Username)
    While tRS.%Next() {
        Set tEvent = ##class(%DeepSee.CubeManager.CubeEvent).%OpenId(tRS.%GetData(1))
        If $IsObject(tEvent), $$$ISERR(tEvent.EventStatus), ("," _ $System.Status.GetErrorCodes(tEvent.EventStatus) _ ",") [ ("," _ ##class(OcuRush.Product.Cubes).#LOCKERROR _ ",") Set tCount = tCount + 1
    }
    Return tCount
}

/// The greatest ID of the cube event log, 0 when it holds no row.
ClassMethod LastEventId() As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT MAX(ID) FROM %DeepSee_CubeManager.CubeEvent")
    Return $Select(tRS.%Next(): +tRS.%GetData(1), 1: 0)
}

/// The number of rows of the cube event log in the window <var>before</var> (exclusive) to <var>after</var> (inclusive) that are of the event kind <var>event</var>
/// (<b>build</b> or <b>synch</b>), were written by this process's user and have no finish time. <var>named</var> returns those rows, one a line:
/// <b>ID, CubeKey, StartTime</b>.
ClassMethod UnfinishedRows(before As %Integer, after As %Integer, event As %String, Output named As %String) As %Integer
{
    Set named = "", tCount = 0
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID, CubeKey, StartTime FROM %DeepSee_CubeManager.CubeEvent WHERE ID > ? AND ID <= ? AND CubeEvent = ? AND UserName = ? AND FinishTime IS NULL ORDER BY ID", +before, +after, event, $Username)
    While tRS.%Next() {
        Set tCount = tCount + 1
        Set named = named _ "id " _ tRS.%GetData(1) _ ", cube " _ tRS.%GetData(2) _ ", started " _ tRS.%GetData(3) _ $Char(10)
    }
    Return tCount
}

/// The number of rows of the event kind <var>event</var> in the window <var>before</var> (exclusive) to <var>after</var> (inclusive) of the cube event log that were written
/// by this process's user (a row of the product's own minute task, written by another user, is not counted).
ClassMethod EventRows(before As %Integer, after As %Integer, event As %String) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM %DeepSee_CubeManager.CubeEvent WHERE ID > ? AND ID <= ? AND CubeEvent = ? AND UserName = ?", +before, +after, event, $Username)
    Return $Select(tRS.%Next(): +tRS.%GetData(1), 1: 0)
}

/// The product's real synchronization of its cubes (<method>OcuRush.Product.Cubes.SynchProductCubes</method>), of its issue cube (<method>OcuRush.Product.Cubes.SynchIssueCube</method>) and its
/// cube rebuild (<method>OcuRush.Product.Cubes.BuildProductCubes</method>) each leave at least one row of their event kind, written by this process's user, in the cube event log, and every
/// such row has a finish time: the premise of <method>OcuRush.Product.Cubes.CheckEventRows</method>, which ignores a row with no finish time as another process's. A row
/// that fails is named by ID, cube and start time. <method>UnfinishedRows</method> reports the one unfinished <b>synch</b> row that <class>OcuRush.Test.CubeTaskDouble</class> writes, so the assertion can fail.
Method TestTheRealSyncTasksFinishEveryEventRowTheyWrite()
{
    For tCall = "SynchProductCubes|synch", "SynchIssueCube|synch", "BuildProductCubes|build" {
        Set tMethod = $Piece(tCall, "|", 1), tEvent = $Piece(tCall, "|", 2)
        Set tBefore = ..LastEventId()
        Set tSC = $ClassMethod("OcuRush.Product.Cubes", tMethod)
        Set tAfter = ..LastEventId()
        Do $$$AssertStatusOK(tSC, tMethod _ " succeeds: " _ $Select($$$ISERR(tSC): $System.Status.GetOneStatusText(tSC), 1: ""))
        Do $$$AssertTrue(..EventRows(tBefore, tAfter, tEvent) >= 1, tMethod _ " left at least one " _ tEvent _ " row of " _ $Username _ " in the cube event log (ID " _ tBefore _ " to " _ tAfter _ ")")
        Set tUnfinished = ..UnfinishedRows(tBefore, tAfter, tEvent, .tNamed)
        Do $$$AssertEquals(tUnfinished, 0, tMethod _ ": every " _ tEvent _ " row written by " _ $Username _ " has a finish time; the rows with none are:" _ $Char(10) _ tNamed)
    }
    Set tBefore = ..LastEventId()
    Do ##class(OcuRush.Test.CubeTaskDouble).Arm("unfinished", "synch")
    Do ##class(OcuRush.Test.GatewayDouble).%New().SynchAllCubes()
    Set tAfter = ..LastEventId()
    Do $$$AssertEquals(..UnfinishedRows(tBefore, tAfter, "synch", .tNamed), 1, "the helper reports the double's one unfinished synch row: " _ tNamed)
}

}
