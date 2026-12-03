/// A double for the product's cube task (<parameter>OcuRush.Product.Gateway.CUBETASK</parameter>), used
/// through <class>OcuRush.Test.GatewayDouble</class> by <class>OcuRush.Test.CubeBuild</class>. Like the
/// product's task, its OnTask returns OK whatever it wrote. <method>Arm</method> sets what the next
/// calls write to the cube event log, always for the cube key <parameter>CUBEKEY</parameter>, which is no
/// real cube; <method>Reset</method> deletes every row the double wrote. This class has no tests
/// of its own.
Class OcuRush.Test.CubeTaskDouble Extends %RegisteredObject
{

/// The cube key of every row the double writes.
Parameter CUBEKEY = "OCURUSHDOUBLECUBE";

/// The text of the failure that is not a lock failure.
Parameter MESSAGE = "The double's cube failed for a reason that is not its lock.";

/// Sets the mode: "mixed" writes two failed build rows, one for a lost lock and one that is not, and
/// "none" writes no row.
ClassMethod Arm(mode As %String)
{
    Set ^||OcuRush.Test.CubeTask = mode
}

Method OnTask() As %Status
{
    If $Get(^||OcuRush.Test.CubeTask) '= "mixed" Return $$$OK
    Set tSC = ..WriteBuild($System.Status.Error(20005, ..#CUBEKEY, "OcuRush.Test.CubeTaskDouble"))
    Return $$$ADDSC(tSC, ..WriteBuild($$$ERROR($$$GeneralError, ..#MESSAGE)))
}

/// Writes one failed build row with <var>status</var> and notes its ID for <method>Reset</method>.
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
