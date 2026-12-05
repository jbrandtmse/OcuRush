/// A double of <class>OcuRush.Engine.Advance</class> for a test of the repair's branches that a real product cannot be made to take: its read of
/// an issue (<method>ReadIssue</method>) gives the status that <method>ReadAs</method> set for this process, with no call to the product, or, for
/// <parameter>THROW</parameter>, throws an error as a failed read would, and
/// <method>RepairAll</method> runs the engine's own <method>OcuRush.Engine.Advance.Repair</method> (private to the engine and its subclasses) and
/// <method>OcuRush.Engine.Advance.RepairOne</method>. Every other step is the engine's own, so the report of the action status
/// (<method>OcuRush.Product.Analysis.ReportAction</method>) is the real call, which fails at once for an issue the product does not hold. A test
/// uses it only on a throwaway stack. This class has no tests of its own.
Class OcuRush.Test.AdvanceRepairDouble Extends OcuRush.Engine.Advance
{

/// The value of <method>ReadAs</method> that makes <method>ReadIssue</method> throw an error in place of giving a status.
Parameter THROW = "throw";

/// The status <method>ReadIssue</method> gives while <method>ReadAs</method> has set one for this process; the engine's own read otherwise.
ClassMethod ReadIssue(issue As %String, context As %DynamicObject, Output record) As %Boolean [ Private ]
{
    Set tStatus = $Get(^||OcuRush.Test.AdvanceRepairDouble)
    If tStatus = "" Return ##super(issue, context, .record)
    If tStatus = ..#THROW $$$ThrowStatus($$$ERROR($$$GeneralError, "The double's read of the issue failed on purpose."))
    Set record = {"status": (tStatus)}
    Return 0
}

/// Makes <method>ReadIssue</method> give an issue at <var>status</var> for this process; "" gives the engine's own read back.
ClassMethod ReadAs(status As %String = "")
{
    If status = "" {
        Kill ^||OcuRush.Test.AdvanceRepairDouble
    } Else {
        Set ^||OcuRush.Test.AdvanceRepairDouble = status
    }
}

/// The engine's repair (<method>OcuRush.Engine.Advance.Repair</method>) called from outside, with the same result.
ClassMethod RepairAll() As %Status
{
    Return ..Repair()
}

}
