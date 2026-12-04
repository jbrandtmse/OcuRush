/// A double of <class>OcuRush.Product.World</class> whose <method>SetLotQuantity</method> returns an error and runs no SQL,
/// so that <class>OcuRush.Test.WorldStepDouble</class> can make the day's world step fail after its lots were inserted. Its
/// <method>InsertLot</method> is the real one. This class has no tests of its own.
Class OcuRush.Test.WorldGatewayDouble Extends OcuRush.Product.World
{

/// The text of the error <method>SetLotQuantity</method> returns.
Parameter FAILURE = "The double's lot write failed on its own.";

/// Returns the error <parameter>FAILURE</parameter> and writes nothing.
ClassMethod SetLotQuantity(uid As %String, before As %Integer, after As %Integer) As %Status
{
    Return $$$ERROR($$$GeneralError, ..#FAILURE)
}

}
