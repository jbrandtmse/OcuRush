/// Pins the one world lock (<class>OcuRush.Engine.WorldLock</class>, Conventions, Concurrency, DW-59) and the turn lock
/// (<class>OcuRush.Engine.TurnLock</class>, which has a name of its own and does not block it): this process holds it from
/// <method>Take</method> until the matching <method>Release</method> (a second take needs a second release), and while another process
/// holds it this process does not (<method>Held</method> is 0) and <method>Take</method> waits its 10 seconds and returns an error that
/// holds nothing more. The other process is a job of this class that takes the lock through the engine, its holder, which
/// <method>StartHolder</method> can start for the turn lock as well. Each test lets go of what it
/// holds and stops the job, so it runs in any order; it needs no game.
Class OcuRush.Test.WorldLock Extends %UnitTest.TestCase
{

/// The global that tells the test what the holder job does (<b>held</b>, <b>released</b>, <b>failed</b>) and, under <b>"stop"</b>, asks it to let go.
Parameter FLAG = "^OcuRush.Test.WorldLock";

/// The elapsed-time counter, for the waits of this class (call timing).
ClassMethod Seconds() As %Numeric
{
    Return $ZHorolog
}

/// Lets go of every hold of this process of either lock, stops the holder job and clears its global.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Test.GameCase).ReleaseLocks()
    Do ..StopHolder()
    Return $$$OK
}

/// The holder job: takes the lock of the class <var>lockClass</var> through the engine, says so, and lets go when asked or after
/// 60 seconds.
ClassMethod Hold(lockClass As %String = "OcuRush.Engine.WorldLock")
{
    If $$$ISERR($ClassMethod(lockClass, "Take")) {
        Set ^OcuRush.Test.WorldLock = "failed"
        Quit
    }
    Set ^OcuRush.Test.WorldLock = "held"
    Set tEnd = ..Seconds() + 60
    While (..Seconds() < tEnd) && '$Get(^OcuRush.Test.WorldLock("stop")) {
        Hang 0.1
    }
    Do $ClassMethod(lockClass, "Release")
    Set ^OcuRush.Test.WorldLock = "released"
}

/// Starts the holder job for the lock of the class <var>lockClass</var> and waits up to 10 seconds until it holds the lock;
/// an error when it does not.
ClassMethod StartHolder(lockClass As %String = "OcuRush.Engine.WorldLock") As %Status
{
    Kill ^OcuRush.Test.WorldLock
    Job ##class(OcuRush.Test.WorldLock).Hold(lockClass)::5
    If '$Test Return $$$ERROR($$$GeneralError, "The lock holder did not start.")
    Set tEnd = ..Seconds() + 10
    While (..Seconds() < tEnd) && ($Get(^OcuRush.Test.WorldLock) = "") {
        Hang 0.1
    }
    If $Get(^OcuRush.Test.WorldLock) '= "held" {
        Return $$$ERROR($$$GeneralError, "The lock holder did not take the lock (state '" _ $Get(^OcuRush.Test.WorldLock) _ "').")
    }
    Return $$$OK
}

/// Asks the holder job to let go and waits up to 10 seconds until it has; clears its global.
ClassMethod StopHolder()
{
    If $Get(^OcuRush.Test.WorldLock) = "held" {
        Set ^OcuRush.Test.WorldLock("stop") = 1
        Set tEnd = ..Seconds() + 10
        While (..Seconds() < tEnd) && ($Get(^OcuRush.Test.WorldLock) '= "released") {
            Hang 0.1
        }
    }
    Kill ^OcuRush.Test.WorldLock
}

/// The lock is held from <b>Take</b> and not before; a second take is matched by a second release: after one release it is still held,
/// after both it is not.
Method TestTheLockIsHeldFromTakeUntilItsRelease()
{
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "nothing is held at the start")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.WorldLock).Take(), "the lock is taken")
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 1, "this process holds it")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.WorldLock).Take(), "it is taken again")
    Do ##class(OcuRush.Engine.WorldLock).Release()
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 1, "after one release of two it is still held")
    Do ##class(OcuRush.Engine.WorldLock).Release()
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "after the second release it is not held")
}

/// While another process holds the lock this process does not hold it, <b>Take(0)</b> is refused at once (under half a second) and <b>Take</b> waits 10 seconds and returns an error that names
/// the wait and leaves this process holding nothing. Once the other process lets go, <b>Take</b> succeeds.
Method TestAnotherProcessHoldingTheLockRefusesTake()
{
    Do $$$AssertStatusOK(..StartHolder(), "another process holds the lock")
    If $Get(^OcuRush.Test.WorldLock) '= "held" Return
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "this process does not hold it")
    Set tStart = ..Seconds()
    Set tSC = ##class(OcuRush.Engine.WorldLock).Take(0)
    Set tWaited = ..Seconds() - tStart
    Do $$$AssertStatusNotOK(tSC, "a take that does not wait is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "not taken within 0 seconds", "the error names the wait: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertTrue(tWaited < 0.5, "it did not wait: " _ tWaited)
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "this process holds nothing after it")
    Set tStart = ..Seconds()
    Set tSC = ##class(OcuRush.Engine.WorldLock).Take()
    Set tWaited = ..Seconds() - tStart
    Do $$$AssertStatusNotOK(tSC, "the take is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "not taken within 10 seconds", "the error names the wait: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertTrue(tWaited >= 9.5, "the take waited the 10 seconds: " _ tWaited)
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "this process still holds nothing")
    Do ..StopHolder()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.WorldLock).Take(), "once the other process let go, the take succeeds")
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 1, "this process holds it")
    Do ##class(OcuRush.Engine.WorldLock).Release()
}

/// The turn is a lock of its own (Conventions, Concurrency): its name is <b>^OcuRush.Lock("turn")</b>, holding it does not hold the
/// world lock and the world lock may be taken while it is held, another process holding it makes <b>Take</b> wait 5 seconds and
/// return an error that calls it the engine turn, and the world lock held elsewhere does not stop this process from taking the turn.
Method TestTheTurnIsALockOfItsOwn()
{
    Set tTurn = "OcuRush.Engine.TurnLock", tWorld = "OcuRush.Engine.WorldLock"
    Do $$$AssertEquals($Parameter(tTurn, "NAME"), "^OcuRush.Lock(""turn"")", "the turn is named in the lock table")
    Do $$$AssertNotTrue($Parameter(tTurn, "NAME") = $Parameter(tWorld, "NAME"), "and not as the world lock")
    Do $$$AssertEquals($ClassMethod(tTurn, "Held") _ $ClassMethod(tWorld, "Held"), "00", "nothing is held at the start")
    Do $$$AssertStatusOK($ClassMethod(tTurn, "Take"), "the turn is taken")
    Do $$$AssertEquals($ClassMethod(tTurn, "Held") _ $ClassMethod(tWorld, "Held"), "10", "this process holds the turn and not the world lock")
    Do $$$AssertStatusOK($ClassMethod(tWorld, "Take"), "the world lock is taken under the turn")
    Do $$$AssertEquals($ClassMethod(tTurn, "Held") _ $ClassMethod(tWorld, "Held"), "11", "this process holds both")
    Do $ClassMethod(tWorld, "Release")
    Do $$$AssertEquals($ClassMethod(tTurn, "Held") _ $ClassMethod(tWorld, "Held"), "10", "giving back the world lock keeps the turn")
    Do $ClassMethod(tTurn, "Release")
    Do $$$AssertEquals($ClassMethod(tTurn, "Held") _ $ClassMethod(tWorld, "Held"), "00", "giving back the turn holds nothing")
    Do $$$AssertStatusOK(..StartHolder(tTurn), "another process holds the turn")
    If $Get(^OcuRush.Test.WorldLock) '= "held" Return
    Do $$$AssertEquals($ClassMethod(tTurn, "Held"), 0, "this process does not hold the turn")
    Do $$$AssertStatusOK($ClassMethod(tWorld, "Take"), "the world lock is free while another process holds the turn")
    Do $ClassMethod(tWorld, "Release")
    Set tStart = ..Seconds()
    Set tSC = $ClassMethod(tTurn, "Take")
    Set tWaited = ..Seconds() - tStart
    Do $$$AssertStatusNotOK(tSC, "the take of the turn is refused")
    Do $$$AssertEquals($System.Status.GetOneStatusText(tSC), "The engine turn was not taken within 5 seconds.", "the error names the turn and its 5 seconds")
    Do $$$AssertTrue((tWaited >= 4.5) && (tWaited < 9), "the take waited the 5 seconds: " _ tWaited)
    Do $$$AssertEquals($ClassMethod(tTurn, "Held"), 0, "this process still holds nothing")
    Do ..StopHolder()
    Do $$$AssertStatusOK($ClassMethod(tTurn, "Take"), "once the other process let go, the turn is taken")
    Do $ClassMethod(tTurn, "Release")
    Do $$$AssertStatusOK(..StartHolder(tWorld), "another process holds the world lock")
    If $Get(^OcuRush.Test.WorldLock) '= "held" Return
    Do $$$AssertStatusOK($ClassMethod(tTurn, "Take"), "the turn is free while another process holds the world lock")
    Do $ClassMethod(tTurn, "Release")
}

}
