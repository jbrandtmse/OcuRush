/// A double for the product's cube task (<parameter>OcuRush.Product.Cubes.CUBETASK</parameter>) and its
/// synchronization task (<parameter>OcuRush.Product.Cubes.SYNCHTASK</parameter>), used
/// through <class>OcuRush.Test.GatewayDouble</class> by <class>OcuRush.Test.CubeBuild</class>. Like the
/// product's tasks, its OnTask prints a line and returns OK whatever rows it wrote, except in the
/// "error" mode. <method>Arm</method> sets what the next
/// calls write to the cube event log, and of which event kind (<b>build</b> or <b>synch</b>), always for the cube key
/// <parameter>CUBEKEY</parameter>, which is no real cube. <method>StartWriter</method> starts a background process that keeps
/// writing rows with no finish time for that key, as another process does while it synchronizes a cube, and
/// <method>StopWriter</method> stops it. <method>Reset</method> stops the writer and deletes every row the double wrote.
/// This class has no tests of its own.
Class OcuRush.Test.CubeTaskDouble Extends %RegisteredObject
{

/// The cube key of every row the double writes.
Parameter CUBEKEY = "OCURUSHDOUBLECUBE";

/// The text of the failure that is not a lock failure.
Parameter MESSAGE = "The double's cube failed for a reason that is not its lock.";

/// The text of the error the task itself returns in the "error" mode.
Parameter TASKERROR = "The double's cube task failed on its own.";

/// Sets the mode: "mixed" writes two failed build rows, one for a lost lock and one that is not;
/// "error" writes one OK row and returns <parameter>TASKERROR</parameter>; "unfinished" writes one OK row and one row
/// with no finish time and an "in progress" error, as another process's row that is still being written; "unfinished-locked" writes
/// one finished row that lost its lock (error 20005) and one such unfinished row; "unfinished-only" writes only the unfinished row; "locked-once" writes one finished row
/// that lost its lock (error 20005) at its first call and one OK row at each later call, as a task would that reports a lost lock at once and finds the lock free at its next call
/// (<method>Calls</method> counts the calls); "none" writes no
/// row. <var>event</var> is the event kind of the rows: <b>build</b> or <b>synch</b>.
ClassMethod Arm(mode As %String, event As %String = "build")
{
    Kill ^||OcuRush.Test.CubeTask
    Set ^||OcuRush.Test.CubeTask = mode
    Set ^||OcuRush.Test.CubeTask("event") = event
}

/// How many times the task has run since <method>Arm</method>, in the "locked-once" mode.
ClassMethod Calls() As %Integer
{
    Return +$Get(^||OcuRush.Test.CubeTask("calls"))
}

/// Prints a line, as the product's task prints its progress, then writes what the mode says.
Method OnTask() As %Status
{
    Write "The double's cube task ran.", !
    Set tKind = $Get(^||OcuRush.Test.CubeTask("event"), "build")
    If $Get(^||OcuRush.Test.CubeTask) = "error" {
        Set tSC = ..WriteBuild($$$OK, tKind)
        Return $$$ADDSC(tSC, $$$ERROR($$$GeneralError, ..#TASKERROR))
    }
    If $Get(^||OcuRush.Test.CubeTask) = "unfinished" {
        Set tSC = ..WriteBuild($$$OK, tKind)
        Return $$$ADDSC(tSC, ..WriteBuild($$$ERROR($$$GeneralError, "Synchronize In Progress"), tKind, 1))
    }
    If $Get(^||OcuRush.Test.CubeTask) = "unfinished-locked" {
        Set tSC = ..WriteBuild($System.Status.Error(20005, ..#CUBEKEY, "OcuRush.Test.CubeTaskDouble"), tKind)
        Return $$$ADDSC(tSC, ..WriteBuild($$$ERROR($$$GeneralError, "Synchronize In Progress"), tKind, 1))
    }
    If $Get(^||OcuRush.Test.CubeTask) = "locked-once" {
        If $Increment(^||OcuRush.Test.CubeTask("calls")) = 1 Return ..WriteBuild($System.Status.Error(20005, ..#CUBEKEY, "OcuRush.Test.CubeTaskDouble"), tKind)
        Return ..WriteBuild($$$OK, tKind)
    }
    If $Get(^||OcuRush.Test.CubeTask) = "unfinished-only" Return ..WriteBuild($$$ERROR($$$GeneralError, "Synchronize In Progress"), tKind, 1)
    If $Get(^||OcuRush.Test.CubeTask) '= "mixed" Return $$$OK
    Set tSC = ..WriteBuild($System.Status.Error(20005, ..#CUBEKEY, "OcuRush.Test.CubeTaskDouble"), tKind)
    Return $$$ADDSC(tSC, ..WriteBuild($$$ERROR($$$GeneralError, ..#MESSAGE), tKind))
}

/// Writes one row of the event kind <var>event</var> with <var>status</var>, with no finish time when <var>unfinished</var>
/// is 1, and notes its ID for <method>Reset</method>; <var>id</var> returns the row's ID.
ClassMethod WriteBuild(status As %Status, event As %String = "build", unfinished As %Boolean = 0, Output id As %String) As %Status
{
    Set id = ""
    Set tEvent = ##class(%DeepSee.CubeManager.CubeEvent).%New()
    Set tEvent.CubeKey = ..#CUBEKEY
    Set tEvent.CubeEvent = event
    Set tEvent.StartTime = $ZDateTime($Horolog, 3)
    If 'unfinished Set tEvent.FinishTime = tEvent.StartTime
    Set tEvent.EventStatus = status
    Set tSC = tEvent.%Save()
    If $$$ISOK(tSC) {
        Set id = tEvent.%Id()
        Set ^||OcuRush.Test.CubeTaskRows($Increment(^||OcuRush.Test.CubeTaskRows)) = id
    }
    Return tSC
}

/// Starts the writer process (<method>Write</method>) and waits up to 10 seconds until it has written its first row; an error
/// when it does not. <b>^OcuRush.Test.CubeTaskDouble(</b>"writer"<b>)</b> reads "starting" once the process is started, "running" once it has
/// written its first row and "stopped" after it ends.
ClassMethod StartWriter() As %Status
{
    Kill ^OcuRush.Test.CubeTaskDouble("writer")
    Set ^OcuRush.Test.CubeTaskDouble("writer") = "starting"
    Job ##class(OcuRush.Test.CubeTaskDouble).Write()::5
    If '$Test {
        Kill ^OcuRush.Test.CubeTaskDouble("writer")
        Return $$$ERROR($$$GeneralError, "The writer of unfinished rows did not start.")
    }
    Set tEnd = $ZHorolog + 10
    While ($ZHorolog < tEnd) && ($Get(^OcuRush.Test.CubeTaskDouble("writer")) = "starting") {
        Hang 0.01
    }
    If $Get(^OcuRush.Test.CubeTaskDouble("writer")) '= "running" {
        Return $$$ERROR($$$GeneralError, "The writer of unfinished rows did not write a row within 10 seconds (state '" _ $Get(^OcuRush.Test.CubeTaskDouble("writer")) _ "').")
    }
    Return $$$OK
}

/// The writer process: about every 5 milliseconds writes a <b>synch</b> row with no finish time and an "in progress" error for the cube key
/// <parameter>CUBEKEY</parameter>, and notes its ID under <b>^OcuRush.Test.CubeTaskDouble(</b>"writer"<b>,</b>n<b>)</b>. It stops when
/// <b>^OcuRush.Test.CubeTaskDouble(</b>"writer"<b>,</b>"stop"<b>)</b> is set and after 20 seconds at the latest.
ClassMethod Write()
{
    Set tEnd = $ZHorolog + 20
    Try {
        While ($ZHorolog < tEnd) && '$Get(^OcuRush.Test.CubeTaskDouble("writer", "stop")) {
            If $$$ISOK(..WriteBuild($$$ERROR($$$GeneralError, "Synchronize In Progress"), "synch", 1, .tId)) {
                Set tN = $Increment(^OcuRush.Test.CubeTaskDouble("writer", "last"))
                Set ^OcuRush.Test.CubeTaskDouble("writer", tN) = tId
                If tN = 1 Set ^OcuRush.Test.CubeTaskDouble("writer") = "running"
            }
            Hang 0.005
        }
    } Catch ex {
    }
    Set ^OcuRush.Test.CubeTaskDouble("writer") = "stopped"
}

/// The number of rows the writer has written so far.
ClassMethod WrittenCount() As %Integer
{
    Return +$Get(^OcuRush.Test.CubeTaskDouble("writer", "last"))
}

/// Asks the writer to stop, also one whose first row is not written yet, and waits up to 10 seconds until it has; an error when it had not stopped in
/// time. Safe to call when none was started. The rows it wrote stay until <method>Reset</method>.
ClassMethod StopWriter() As %Status
{
    Set tSC = $$$OK
    Set ^OcuRush.Test.CubeTaskDouble("writer", "stop") = 1
    If $Get(^OcuRush.Test.CubeTaskDouble("writer")) '= "" {
        Set tEnd = $ZHorolog + 10
        While ($ZHorolog < tEnd) && ($Get(^OcuRush.Test.CubeTaskDouble("writer")) '= "stopped") {
            Hang 0.01
        }
        If $Get(^OcuRush.Test.CubeTaskDouble("writer")) '= "stopped" {
            Set tSC = $$$ERROR($$$GeneralError, "The writer of unfinished rows did not stop within 10 seconds.")
        }
    }
    Return tSC
}

/// Stops the writer, then deletes every row the double wrote, the writer's included, and clears its mode; an error status when a row cannot be deleted
/// or the writer does not stop, and then its stop request is kept, so that it still stops.
ClassMethod Reset() As %Status
{
    Set tStop = ..StopWriter()
    Set tSC = tStop, tN = ""
    For {
        Set tN = $Order(^OcuRush.Test.CubeTaskDouble("writer", tN), 1, tId)
        If (tN = "") || '$IsValidNum(tN) Quit
        Set tSC = $$$ADDSC(tSC, ##class(%DeepSee.CubeManager.CubeEvent).%DeleteId(tId))
        Kill ^OcuRush.Test.CubeTaskDouble("writer", tN)
    }
    If $$$ISOK(tStop) Kill ^OcuRush.Test.CubeTaskDouble("writer")
    Set tN = ""
    For {
        Set tN = $Order(^||OcuRush.Test.CubeTaskRows(tN), 1, tId)
        Quit:tN=""
        Set tSC = $$$ADDSC(tSC, ##class(%DeepSee.CubeManager.CubeEvent).%DeleteId(tId))
    }
    Kill ^||OcuRush.Test.CubeTaskRows, ^||OcuRush.Test.CubeTask
    Return tSC
}

}
