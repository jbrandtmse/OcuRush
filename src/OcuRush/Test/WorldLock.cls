/// Pins the one world lock (<class>OcuRush.Engine.WorldLock</class>, Conventions, Concurrency, DW-59): this process holds it from
/// <method>Take</method> until the matching <method>Release</method> (a second take needs a second release), and while another process
/// holds it this process does not (<method>Held</method> is 0) and <method>Take</method> waits its 10 seconds and returns an error that
/// holds nothing more. The other process is a job of this class that takes the lock through the engine. Each test lets go of what it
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

/// Lets go of every hold of this process, stops the holder job and clears its global.
Method OnAfterOneTest(testname As %String) As %Status
{
    For i = 1:1:10 {
        If '##class(OcuRush.Engine.WorldLock).Held() Quit
        Do ##class(OcuRush.Engine.WorldLock).Release()
    }
    Do ..StopHolder()
    Return $$$OK
}

/// The holder job: takes the lock through the engine, says so, and lets go when asked or after 60 seconds.
ClassMethod Hold()
{
    If $$$ISERR(##class(OcuRush.Engine.WorldLock).Take()) {
        Set ^OcuRush.Test.WorldLock = "failed"
        Quit
    }
    Set ^OcuRush.Test.WorldLock = "held"
    Set tEnd = ..Seconds() + 60
    While (..Seconds() < tEnd) && '$Get(^OcuRush.Test.WorldLock("stop")) {
        Hang 0.1
    }
    Do ##class(OcuRush.Engine.WorldLock).Release()
    Set ^OcuRush.Test.WorldLock = "released"
}

/// Starts the holder job and waits up to 10 seconds until it holds the lock; an error when it does not.
Method StartHolder() As %Status
{
    Kill ^OcuRush.Test.WorldLock
    Job ##class(OcuRush.Test.WorldLock).Hold()::5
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
Method StopHolder()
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

/// While another process holds the lock this process does not hold it, and <b>Take</b> waits 10 seconds and returns an error that names
/// the wait and leaves this process holding nothing. Once the other process lets go, <b>Take</b> succeeds.
Method TestAnotherProcessHoldingTheLockRefusesTake()
{
    Do $$$AssertStatusOK(..StartHolder(), "another process holds the lock")
    If $Get(^OcuRush.Test.WorldLock) '= "held" Return
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, "this process does not hold it")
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

}
