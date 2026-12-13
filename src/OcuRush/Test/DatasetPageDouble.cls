/// A double of <class>OcuRush.Product.Dataset</class> whose <method>Rest</method> sends nothing: it notes each request path and answers a data API page from a script, so that a
/// test can show how <method>OcuRush.Product.Dataset.ListAllRecords</method> pages without a product and without a network. <method>Script</method> says how many rows each page holds (the pages
/// after the list hold none) and which page, if any, is answered with an error; <method>Paths</method> lists the requests, in order. The note is the global
/// <b>^OcuRush.Test.DatasetPage</b>. This class has no tests of its own; <class>OcuRush.Test.DatasetPaging</class> uses it.
Class OcuRush.Test.DatasetPageDouble Extends OcuRush.Product.Dataset
{

/// The rows a page holds when the script says every page is full.
Parameter FULL = 1000;

/// Sets the script: <var>sizes</var> is a <b>$List</b> of the number of rows of page 0, 1 and on (a page after the list holds none, and every page holds
/// <parameter>FULL</parameter> rows when <var>always</var> is 1); <var>failAt</var> is the page index answered with an error, "" for none. Forgets the requests noted so far.
ClassMethod Script(sizes As %List = "", failAt As %Integer = "", always As %Boolean = 0)
{
    Kill ^OcuRush.Test.DatasetPage
    Set ^OcuRush.Test.DatasetPage("sizes") = sizes
    Set ^OcuRush.Test.DatasetPage("failAt") = failAt
    Set ^OcuRush.Test.DatasetPage("always") = always
}

/// Notes the request and answers the page the path asks for: an array of rows <b>{"uid": &lt;n&gt;}</b> numbered from the first row of the page on (so that no two pages share a uid), or an error for the page the script fails.
/// Sends nothing.
ClassMethod Rest(method As %String, path As %String, body As %DynamicAbstractObject = "", Output reply, context As %DynamicObject = "", Output httpStatus As %Integer) As %Status
{
    Set tCalls = $Get(^OcuRush.Test.DatasetPage("calls")) + 1
    Set ^OcuRush.Test.DatasetPage("calls") = tCalls
    Set ^OcuRush.Test.DatasetPage("path", tCalls) = method _ " " _ path
    Set tIndex = $Select(path [ "pageIndex=": +$Piece($Piece(path, "pageIndex=", 2), "&", 1), 1: 0)
    Set reply = "", httpStatus = 0
    If $Get(^OcuRush.Test.DatasetPage("failAt")) = tIndex {
        Return $$$ERROR($$$GeneralError, "The double answers page " _ tIndex _ " with an error.")
    }
    Set tSize = $Select($Get(^OcuRush.Test.DatasetPage("always")): ..#FULL, 1: $ListGet($Get(^OcuRush.Test.DatasetPage("sizes")), tIndex + 1, 0))
    Set reply = []
    For tRow = 1:1:tSize {
        Set tNumber = tIndex * ..#FULL + tRow
        Set tEntry = {"uid": (tNumber)}
        If $Data(^OcuRush.Test.DatasetPage("gameFrom")) {
            Set tEntry.impactedObjectId = $Select(tNumber '< ^OcuRush.Test.DatasetPage("gameFrom"): "OCR-1-D1-expiry-1", 1: "")
            Set tEntry.triggerObjectId = "SomeProductKpi"
        }
        Do reply.%Push(tEntry)
    }
    Set httpStatus = 200
    Return $$$OK
}

/// The number of requests noted since <method>Script</method>.
ClassMethod Calls() As %Integer
{
    Return +$Get(^OcuRush.Test.DatasetPage("calls"))
}

/// The <var>n</var>th request noted since <method>Script</method>, as <b>&lt;METHOD&gt; &lt;path&gt;</b>, "" when there is none.
ClassMethod Path(n As %Integer) As %String
{
    Return $Get(^OcuRush.Test.DatasetPage("path", n))
}

/// Makes the rows from the number <var>from</var> on (the rows are numbered from 1 over the pages) issues of a game, whose <b>impactedObjectId</b> starts <b>OCR-</b>; the others name another object.
ClassMethod GameFrom(from As %Integer)
{
    Set ^OcuRush.Test.DatasetPage("gameFrom") = from
}

/// Forgets the script and the requests.
ClassMethod Clear()
{
    Kill ^OcuRush.Test.DatasetPage
}

}
