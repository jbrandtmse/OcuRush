/// A double for the product's cube task (<parameter>OcuRush.Product.Gateway.CUBETASK</parameter>), used
/// through <class>OcuRush.Test.GatewayDouble</class> by <class>OcuRush.Test.CubeBuild</class>. Like the
/// product's task, its OnTask prints a line and returns OK whatever rows it wrote, except in the
/// "error" mode. <method>Arm</method> sets what the next
/// calls write to the cube event log, always for the cube key <parameter>CUBEKEY</parameter>, which is no
/// real cube; <method>Reset</method> deletes every row the double wrote. This class has no tests
/// of its own.
Class OcuRush.Test.CubeTaskDouble Extends %RegisteredObject
{

/// The cube key of every row the double writes.
Parameter CUBEKEY = "OCURUSHDOUBLECUBE";

/// The text of the failure that is not a lock failure.
Parameter MESSAGE = "The double's cube failed for a reason that is not its lock.";

/// The text of the error the task itself returns in the "error" mode.
Parameter TASKERROR = "The double's cube task failed on its own.";

/// Sets the mode: "mixed" writes two failed build rows, one for a lost lock and one that is not;
/// "error" writes one OK build row and returns <parameter>TASKERROR</parameter>; "none" writes no row.
ClassMethod Arm(mode As %String)
{
    Set ^||OcuRush.Test.CubeTask = mode
}

/// Prints a line, as the product's task prints its progress, then writes what the mode says.
Method OnTask() As %Status
{
    Write "The double's cube task ran.", !
    If $Get(^||OcuRush.Test.CubeTask) = "error" {
        Set tSC = ..WriteBuild($$$OK)
        Return $$$ADDSC(tSC, $$$ERROR($$$GeneralError, ..#TASKERROR))
    }
    If $Get(^||OcuRush.Test.CubeTask) '= "mixed" Return $$$OK
    Set tSC = ..WriteBuild($System.Status.Error(20005, ..#CUBEKEY, "OcuRush.Test.CubeTaskDouble"))
    Return $$$ADDSC(tSC, ..WriteBuild($$$ERROR($$$GeneralError, ..#MESSAGE)))
}

/// Writes one build row with <var>status</var> and notes its ID for <method>Reset</method>.
ClassMethod WriteBuild(status As %Status) As %Status
{
    Set tEvent = ##class(%DeepSee.CubeManager.CubeEvent).%New()
    Set tEvent.CubeKey = ..#CUBEKEY
    Set tEvent.CubeEvent = "build"
    Set tEvent.StartTime = $ZDateTime($Horolog, 3)
    Set tEvent.FinishTime = tEvent.StartTime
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
