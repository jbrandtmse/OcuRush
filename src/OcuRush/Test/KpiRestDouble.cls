/// <class>OcuRush.Product.Issues</class> with its REST call swapped for a canned answer, so a test can show how
/// <method>OcuRush.Product.Issues.KpiValue</method> and <method>OcuRush.Product.Issues.KpiDefinition</method> read an answer the real product
/// does not give (no entry labeled <b>kpi</b>, an answer that is not 2xx). <method>Answer</method> sets the HTTP status and the JSON text
/// that <method>Rest</method> returns, and <method>Sent</method> and <method>SentContext</method> say what it was asked. Nothing is sent
/// and no call log row is written. The state is in process-private globals, so a test of another process is not touched.
/// This class has no tests of its own.
Class OcuRush.Test.KpiRestDouble Extends OcuRush.Product.Issues
{

/// Sets the answer the next calls of <method>Rest</method> give: the HTTP status <var>status</var> and the JSON text <var>text</var>
/// ("" for an answer with no body), and forgets what was sent.
ClassMethod Answer(status As %Integer, text As %String = "")
{
    Kill ^||OcuRush.Test.KpiRestDouble
    Set ^||OcuRush.Test.KpiRestDouble("status") = status
    Set ^||OcuRush.Test.KpiRestDouble("text") = text
}

/// Forgets the answer and what was sent.
ClassMethod Clear()
{
    Kill ^||OcuRush.Test.KpiRestDouble
}

/// The method and path of the last request, as <b>GET /api/...</b>; "" when none was made.
ClassMethod Sent() As %String
{
    Return $Get(^||OcuRush.Test.KpiRestDouble("sent"))
}

/// The JSON text of the context of the last request; "" when it had none.
ClassMethod SentContext() As %String
{
    Return $Get(^||OcuRush.Test.KpiRestDouble("context"))
}

/// The number of requests made since <method>Answer</method>.
ClassMethod Count() As %Integer
{
    Return +$Get(^||OcuRush.Test.KpiRestDouble("count"))
}

/// Answers as <method>Answer</method> says: <var>reply</var> is the parsed JSON text ("" for no body), <var>httpStatus</var> the status,
/// and a status that is not 2xx comes back as an error that names the method, the path and the status, as the gateway's does.
ClassMethod Rest(method As %String, path As %String, body As %DynamicAbstractObject = "", Output reply, context As %DynamicObject = "", Output httpStatus As %Integer) As %Status
{
    Set ^||OcuRush.Test.KpiRestDouble("count") = $Get(^||OcuRush.Test.KpiRestDouble("count")) + 1
    Set ^||OcuRush.Test.KpiRestDouble("sent") = $ZConvert(method, "U") _ " " _ path
    Set ^||OcuRush.Test.KpiRestDouble("context") = $Select($IsObject(context): context.%ToJSON(), 1: "")
    Set httpStatus = +$Get(^||OcuRush.Test.KpiRestDouble("status"), 200)
    Set tText = $Get(^||OcuRush.Test.KpiRestDouble("text"))
    Set reply = $Select(tText = "": "", 1: {}.%FromJSON(tText))
    If (httpStatus < 200) || (httpStatus > 299) {
        Set reply = ""
        Return $$$ERROR($$$GeneralError, "The product answered " _ $ZConvert(method, "U") _ " " _ path _ " with HTTP " _ httpStatus _ ".")
    }
    Return $$$OK
}

}
