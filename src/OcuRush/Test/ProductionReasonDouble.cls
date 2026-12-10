/// A double of <class>OcuRush.Product.Production</class> whose <method>NeedsUpdate</method> gives the answer and the reason a test sets with <method>Script</method>, so that a
/// test can show what <method>OcuRush.Product.Production.EnsureProductionItems</method> does when the running production cannot say whether it differs from the saved one,
/// which a real answer gives only while another process holds the product's runtime lock. Every other step is the gateway's own and runs for real, so a test uses
/// it only on a throwaway stack. The script is the global <b>^OcuRush.Test.ProductionReason</b>. This class has no tests of its own; <class>OcuRush.Test.Production</class> uses it.
Class OcuRush.Test.ProductionReasonDouble Extends OcuRush.Product.Production
{

/// Sets the answer <method>NeedsUpdate</method> gives: <var>behind</var> (1 when the running production differs from the saved one) and <var>reason</var>.
ClassMethod Script(behind As %Boolean, reason As %String = "")
{
    Set ^OcuRush.Test.ProductionReason = $ListBuild(behind, reason)
}

/// The scripted answer, with its reason in <var>reason</var>; 0 and "" when nothing is scripted.
ClassMethod NeedsUpdate(Output reason As %String) As %Boolean [ Private ]
{
    Set tScript = $Get(^OcuRush.Test.ProductionReason)
    Set reason = $ListGet(tScript, 2)
    Return +$ListGet(tScript, 1)
}

/// Forgets the script.
ClassMethod Clear()
{
    Kill ^OcuRush.Test.ProductionReason
}

}
