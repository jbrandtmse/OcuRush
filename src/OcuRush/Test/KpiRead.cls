/// Pins the KPI reads of Story 2.5b, <method>OcuRush.Product.Issues.KpiValue</method> and
/// <method>OcuRush.Product.Issues.KpiDefinition</method>, and the read by dimension of Story 3.1 (<method>OcuRush.Product.Issues.KpiValues</method>), over the answers the real product does not give a test (QA): the value is the
/// entry of <b>values</b> labeled <b>kpi</b> whatever its place, is "" when the answer has no such entry or no <b>values</b> or no body, and
/// a status that is not 2xx is an error with "" for the value; the definition and its HTTP status come back as the product gave them. Each
/// call asks for the documented path with the method <b>GET</b> and hands its context on unchanged. The reads run on
/// <class>OcuRush.Test.KpiRestDouble</class>, which answers from the test and sends nothing, so the test needs no game and no product call.
Class OcuRush.Test.KpiRead Extends %UnitTest.TestCase
{

/// The path of the value read of the expiry KPI.
Parameter VALUEPATH = "GET /api/SC/scbi/v1/kpi/values/OcuRushExpiry";

/// The path of the definition read of the expiry KPI.
Parameter DEFINITIONPATH = "GET /api/SC/scbi/v1/kpi/definitions/OcuRushExpiry";

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// Forgets the double's answer, also after a failed test.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Test.KpiRestDouble).Clear()
    Return ##super(testname)
}

/// The value is the one of the entry labeled <b>kpi</b>, with the other entries before and after it ignored; the call is the documented
/// <b>GET</b> and the context goes to it unchanged.
Method TestTheValueIsTheEntryLabeledKpi()
{
    Do ##class(OcuRush.Test.KpiRestDouble).Answer(200, "{""kpiName"":""OcuRushExpiry"",""values"":[{""label"":""other"",""value"":5},{""label"":""kpi"",""value"":7},{""label"":""kpi2"",""value"":9}]}")
    Do $$$AssertStatusOK(##class(OcuRush.Test.KpiRestDouble).KpiValue("OcuRushExpiry", .tValue, {"run": 3}), "the read succeeds")
    Do $$$AssertEquals(tValue, 7, "the value is the one of the entry labeled kpi")
    Do $$$AssertEquals(##class(OcuRush.Test.KpiRestDouble).Sent(), ..#VALUEPATH, "and the call is the documented GET")
    Do $$$AssertEquals(##class(OcuRush.Test.KpiRestDouble).SentContext(), "{""run"":3}", "with the context given")
    Do $$$AssertEquals(##class(OcuRush.Test.KpiRestDouble).Count(), 1, "in one request")
}

/// An answer with no entry labeled <b>kpi</b>, with no <b>values</b>, with <b>values</b> that is not an array or with no body gives "" and
/// no error: the state then shows a <b>null</b> value.
Method TestAnAnswerWithNoKpiEntryGivesAnEmptyValue()
{
    Set tAnswers = $ListBuild("{""kpiName"":""OcuRushExpiry"",""values"":[{""label"":""other"",""value"":5}]}", "{""kpiName"":""OcuRushExpiry"",""values"":[]}", "{""kpiName"":""OcuRushExpiry""}", "{""values"":""none""}", "{""values"":[5,""kpi""]}", "")
    For i = 1:1:$ListLength(tAnswers) {
        Set tText = $List(tAnswers, i)
        Do ##class(OcuRush.Test.KpiRestDouble).Answer(200, tText)
        Set tValue = "unset"
        Do $$$AssertStatusOK(##class(OcuRush.Test.KpiRestDouble).KpiValue("OcuRushExpiry", .tValue), "the answer " _ i _ " is read without an error")
        Do $$$AssertEquals(tValue, "", "and gives the empty value: '" _ tText _ "'")
    }
}

/// An answer that is not 2xx is an error that names the call and the status, and the value is "" (an answer's own entry is not used).
Method TestAnAnswerThatIsNotSuccessIsAnError()
{
    For tHttp = 404, 500, 400 {
        Do ##class(OcuRush.Test.KpiRestDouble).Answer(tHttp, "{""values"":[{""label"":""kpi"",""value"":7}]}")
        Set tValue = "unset"
        Set tSC = ##class(OcuRush.Test.KpiRestDouble).KpiValue("OcuRushExpiry", .tValue)
        Do $$$AssertStatusNotOK(tSC, "HTTP " _ tHttp _ " is an error")
        Do $$$AssertTrue($System.Status.GetErrorText(tSC) [ ("HTTP " _ tHttp), "that names the status: " _ $System.Status.GetErrorText(tSC))
        Do $$$AssertEquals(tValue, "", "and the value is empty")
    }
}

/// A product that refuses a KPI definition with an answer of 200 and <b>Status</b> <b>Error</b> may echo the request in its message
/// (U-42): the error <method>OcuRush.Product.Issues.EnsureKpiDefinition</method> builds from that message holds neither the value of an
/// <b>Authorization</b> header nor the login of a URL, and still holds the rest of the message.
Method TestAKpiRefusalHoldsNoHeaderValueAndNoUrlLogin()
{
    Do ##class(OcuRush.Test.KpiRestDouble).Answer(200, "{""Status"":""Error"",""Message"":""Rejected at http://ocruser:ocrStandIn@127.0.0.1/x\nAuthorization: Basic b2NydXNlcjpwdw==\nbecause of the name.""}")
    Set tSC = ##class(OcuRush.Test.KpiRestDouble).EnsureKpiDefinition({"name": "OcuRushExpiry"}, .tChange)
    Do $$$AssertStatusNotOK(tSC, "a refused definition is an error")
    Set tText = $System.Status.GetErrorText(tSC)
    Do $$$AssertTrue(tText [ "did not accept the KPI definition OcuRushExpiry", "the error names the definition")
    Do $$$AssertTrue(tText [ "because of the name.", "it keeps the rest of the product's message")
    Do $$$AssertEquals(tText [ "b2NydXNlcjpwdw==", 0, "it holds no value of the Authorization header")
    Do $$$AssertEquals(tText [ "ocrStandIn", 0, "it holds no login of the URL")
}

/// The definition comes back as the product gave it with its HTTP status, from the documented path, with the context handed on; an answer
/// that is not 2xx is an error that keeps the status.
Method TestTheDefinitionComesBackWithItsHttpStatus()
{
    Do ##class(OcuRush.Test.KpiRestDouble).Answer(200, "{""name"":""OcuRushExpiry"",""watchingThreshold"":0,""warningThreshold"":1}")
    Do $$$AssertStatusOK(##class(OcuRush.Test.KpiRestDouble).KpiDefinition("OcuRushExpiry", .tDefinition, {"run": 3, "day": 1}, .tHttp), "the read succeeds")
    Do $$$AssertEquals(tDefinition.warningThreshold _ "|" _ tDefinition.watchingThreshold, "1|0", "the definition is the product's")
    Do $$$AssertEquals(tHttp, 200, "with its HTTP status")
    Do $$$AssertEquals(##class(OcuRush.Test.KpiRestDouble).Sent(), ..#DEFINITIONPATH, "and the call is the documented GET")
    Do $$$AssertEquals(##class(OcuRush.Test.KpiRestDouble).SentContext(), "{""run"":3,""day"":1}", "with the context given")
    Do ##class(OcuRush.Test.KpiRestDouble).Answer(404, "")
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.KpiRestDouble).KpiDefinition("OcuRushExpiry", .tDefinition, , .tHttp), "a missing definition is an error")
    Do $$$AssertEquals(tHttp _ "|" _ tDefinition, "404|", "that keeps the status and gives no definition")
}


/// The values by dimension come back as the product lists them, from the path with <b>?expandDimension=</b> and the dimension; with no
/// dimension the path has no query. A dimension that is not letters is refused with nothing sent, and an answer with no <b>values</b> array gives "".
Method TestTheValuesByDimensionComeBackAsTheProductListsThem()
{
    Do ##class(OcuRush.Test.KpiRestDouble).Answer(200, "{""kpiName"":""OcuRushSupplierOnTime"",""expandDimension"":""supplier"",""values"":[{""label"":""B"",""value"":50},{""label"":""A"",""value"":90}]}")
    Do $$$AssertStatusOK(##class(OcuRush.Test.KpiRestDouble).KpiValues("OcuRushSupplierOnTime", "supplier", .tValues, {"run": 3}), "the read succeeds")
    Do $$$AssertEquals(##class(OcuRush.Test.KpiRestDouble).Sent(), "GET /api/SC/scbi/v1/kpi/values/OcuRushSupplierOnTime?expandDimension=supplier", "the path carries the dimension")
    Do $$$AssertEquals(tValues.%ToJSON(), "[{""label"":""B"",""value"":50},{""label"":""A"",""value"":90}]", "the array comes back in the product's order")
    Do $$$AssertEquals(##class(OcuRush.Test.KpiRestDouble).SentContext(), "{""run"":3}", "with the context given")
    Do ##class(OcuRush.Test.KpiRestDouble).Answer(200, "{""values"":[]}")
    Do $$$AssertStatusOK(##class(OcuRush.Test.KpiRestDouble).KpiValues("OcuRushSupplierOnTime", "", .tValues), "a read with no dimension succeeds")
    Do $$$AssertEquals(##class(OcuRush.Test.KpiRestDouble).Sent(), "GET /api/SC/scbi/v1/kpi/values/OcuRushSupplierOnTime", "its path has no query")
    Do ##class(OcuRush.Test.KpiRestDouble).Answer(200, "{""kpiName"":""x""}")
    Do $$$AssertStatusOK(##class(OcuRush.Test.KpiRestDouble).KpiValues("OcuRushSupplierOnTime", "supplier", .tValues), "an answer with no values is no error")
    Do $$$AssertEquals(tValues, "", "and gives no array")
    Do ##class(OcuRush.Test.KpiRestDouble).Answer(200, "{""values"":[]}")
    For tBad = "sup plier", "supplier&x=1", "a-b", "1" {
        Set tSC = ##class(OcuRush.Test.KpiRestDouble).KpiValues("OcuRushSupplierOnTime", tBad, .tValues)
        Do $$$AssertStatusNotOK(tSC, "the dimension '" _ tBad _ "' is refused")
        Do $$$AssertTrue($System.Status.GetErrorText(tSC) [ "Nothing was sent", "and says nothing was sent")
    }
    Do $$$AssertEquals(##class(OcuRush.Test.KpiRestDouble).Count(), 0, "the refused dimensions sent nothing")
}
}
