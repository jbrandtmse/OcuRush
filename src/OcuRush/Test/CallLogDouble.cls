/// A stand-in for <class>OcuRush.Store.CallLog</class> whose <method>Record</method> writes no row and fails, so a
/// test can see what <method>OcuRush.Product.Gateway.Rest</method> answers when a call's row cannot be written.
/// This class has no tests of its own.
Class OcuRush.Test.CallLogDouble Extends %RegisteredObject
{

/// The reason every <method>Record</method> gives.
Parameter REASON = "the call log double writes no row";

/// Writes nothing and returns an error naming <parameter>REASON</parameter>.
ClassMethod Record(method As %String, path As %String, status As %Integer, ms As %Numeric, run As %Integer = "", day As %Integer = "", eventUid As %String = "") As %Status
{
    Return $$$ERROR($$$GeneralError, ..#REASON)
}

}
