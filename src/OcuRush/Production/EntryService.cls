/// The production item <b>OcuRush Entry</b> (AD-3, AD-14): the one way a recorded decision or weather call reaches the production. Its
/// polling adapter (<class>OcuRush.Production.DecisionAdapter</class>) hands it each claimed decision as an
/// <class>OcuRush.Production.ChoiceRequest</class> and each claimed weather call as an <class>OcuRush.Production.WeatherRequest</class>.
/// The service sends a choice request to <b>OcuRush Choice</b> and a weather request to <b>OcuRush Weather</b>, and does not wait for
/// the answer. Any other input is an error. The service
/// takes no lock, opens no transaction and makes no product call. Plain ObjectScript.
Class OcuRush.Production.EntryService Extends Ens.BusinessService
{

Parameter ADAPTER = "OcuRush.Production.DecisionAdapter";

/// 1 when <var>input</var> is what the service takes, an <class>OcuRush.Production.ChoiceRequest</class> or an
/// <class>OcuRush.Production.WeatherRequest</class>; else 0.
ClassMethod Takes(input) As %Boolean
{
    Return $IsObject(input) && (input.%IsA("OcuRush.Production.ChoiceRequest") || input.%IsA("OcuRush.Production.WeatherRequest"))
}

/// Sends <var>pInput</var>, an <class>OcuRush.Production.ChoiceRequest</class> to <b>OcuRush Choice</b> or an
/// <class>OcuRush.Production.WeatherRequest</class> to <b>OcuRush Weather</b>, with no wait. Returns an error for any other input
/// (<method>Takes</method>).
Method OnProcessInput(pInput As %RegisteredObject, Output pOutput As %RegisteredObject, ByRef pHint As %String) As %Status
{
    If '..Takes(pInput) {
        Return $$$ERROR($$$GeneralError, "OcuRush Entry takes only a choice request or a weather request.")
    }
    Return ..SendRequestAsync($Select(pInput.%IsA("OcuRush.Production.WeatherRequest"): "OcuRush Weather", 1: "OcuRush Choice"), pInput)
}

}
