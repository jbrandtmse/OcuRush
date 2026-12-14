/// A double of <class>OcuRush.Product.World</class> whose <method>InsertLedger</method> writes the first ledger line of a scene as the
/// real one does and returns an error for every later one, so that <class>OcuRush.Test.ChoiceStepDouble</class> can make
/// <method>OcuRush.Engine.Choice.Apply</method> fail after its lot and first ledger line were written. This class has no tests of its own.
Class OcuRush.Test.LedgerGatewayDouble Extends OcuRush.Product.World
{

/// The text of the error <method>InsertLedger</method> returns for a line after the first.
Parameter FAILURE = "The double's second ledger line failed on its own.";

/// The real insert for a uid that ends <b>-L1</b>; the error <parameter>FAILURE</parameter> for any other, with nothing written.
ClassMethod InsertLedger(uid As %String, run As %Integer, day As %Integer, gameDate As %String, sceneId As %String, optionId As %String, verb As %String, account As %String, amount As %Numeric, units As %Integer, payload As %String) As %Status
{
    If $Extract(uid, *-2, *) '= "-L1" Return $$$ERROR($$$GeneralError, ..#FAILURE)
    Return ##super(uid, run, day, gameDate, sceneId, optionId, verb, account, amount, units, payload)
}

}
