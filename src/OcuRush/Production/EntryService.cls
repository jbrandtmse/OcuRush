/// The production item <b>OcuRush Entry</b> (AD-3): the one way a recorded decision reaches the production. Its polling adapter
/// (<class>OcuRush.Production.DecisionAdapter</class>) hands it each claimed decision as an <class>OcuRush.Production.ChoiceRequest</class>,
/// and the service sends that request to <b>OcuRush Choice</b> and does not wait for the answer. Any other input is an error. The service
/// takes no lock, opens no transaction and makes no product call. Plain ObjectScript.
Class OcuRush.Production.EntryService Extends Ens.BusinessService
{

Parameter ADAPTER = "OcuRush.Production.DecisionAdapter";

/// 1 when <var>input</var> is what the service takes, an <class>OcuRush.Production.ChoiceRequest</class>; else 0.
ClassMethod Takes(input) As %Boolean
{
    Return $IsObject(input) && input.%IsA("OcuRush.Production.ChoiceRequest")
}

/// Sends <var>pInput</var>, an <class>OcuRush.Production.ChoiceRequest</class>, to <b>OcuRush Choice</b> with no wait. Returns an error
/// for any other input (<method>Takes</method>).
Method OnProcessInput(pInput As %RegisteredObject, Output pOutput As %RegisteredObject, ByRef pHint As %String) As %Status
{
    If '..Takes(pInput) {
        Return $$$ERROR($$$GeneralError, "OcuRush Entry takes only a choice request.")
    }
    Return ..SendRequestAsync("OcuRush Choice", pInput)
}

}
