/// A double for the product's cube task (<parameter>OcuRush.Product.Cubes.CUBETASK</parameter>) and its
/// synchronization task (<parameter>OcuRush.Product.Cubes.SYNCHTASK</parameter>), used
/// through <class>OcuRush.Test.GatewayDouble</class> by <class>OcuRush.Test.CubeBuild</class>. Like the
/// product's tasks, its OnTask prints a line and returns OK whatever rows it wrote, except in the
/// "error" mode. <method>Arm</method> sets what the next
/// calls write to the cube event log, and of which event kind (<b>build</b> or <b>synch</b>), always for the cube key
/// <parameter>CUBEKEY</parameter>, which is no real cube; <method>Reset</method> deletes every row the double wrote.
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
/// with no finish time and an "in progress" error, as another process's row that is still being written; "none" writes no
/// row. <var>event</var> is the event kind of the rows: <b>build</b> or <b>synch</b>.
ClassMethod Arm(mode As %String, event As %String = "build")
{
    Set ^||OcuRush.Test.CubeTask = mode
    Set ^||OcuRush.Test.CubeTask("event") = event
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
    If $Get(^||OcuRush.Test.CubeTask) '= "mixed" Return $$$OK
    Set tSC = ..WriteBuild($System.Status.Error(20005, ..#CUBEKEY, "OcuRush.Test.CubeTaskDouble"), tKind)
    Return $$$ADDSC(tSC, ..WriteBuild($$$ERROR($$$GeneralError, ..#MESSAGE), tKind))
}

/// Writes one row of the event kind <var>event</var> with <var>status</var>, with no finish time when <var>unfinished</var>
/// is 1, and notes its ID for <method>Reset</method>.
ClassMethod WriteBuild(status As %Status, event As %String = "build", unfinished As %Boolean = 0) As %Status
{
    Set tEvent = ##class(%DeepSee.CubeManager.CubeEvent).%New()
    Set tEvent.CubeKey = ..#CUBEKEY
    Set tEvent.CubeEvent = event
    Set tEvent.StartTime = $ZDateTime($Horolog, 3)
    If 'unfinished Set tEvent.FinishTime = tEvent.StartTime
    Set tEvent.EventStatus = status
    Set tSC = tEvent.%Save()
    If $$$ISOK(tSC) Set ^||OcuRush.Test.CubeTaskRows($Increment(^||OcuRush.Test.CubeTaskRows)) = tEvent.%Id()
    Return tSC
}

/// Deletes every row the double wrote and clears its mode; an error status when a row cannot be deleted.
ClassMethod Reset() As %Status
{
    Set tSC = $$$OK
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
