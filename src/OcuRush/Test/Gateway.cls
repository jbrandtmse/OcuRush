/// Tests of <method>OcuRush.Product.Gateway.Rest</method> on an installed instance: it signs in from the
/// service credential, parses the answer, writes one call log row per request it sends, turns a non-2xx answer
/// and a transport failure into a plain error status, refuses a path outside /api/SC/ and a method and path pair that
/// is not on its list of routes before it sends, never
/// reports success for a call whose row was not written, and writes nothing to the current device. The gateway class
/// keeps only its own members, and the other classes of the package extend it. Each test gives its calls its own event uid, and the call log rows a
/// test made are removed after it. A run on an instance without the service user stops at the start with a
/// message that says so.
Class OcuRush.Test.Gateway Extends OcuRush.Test.ScratchCase
{

/// The path of a product route that lists the data model objects.
Parameter OBJECTS = "/api/SC/scmodel/v1/objects";

/// A number for the event uids of this class's tests.
Property Seq As %Integer [ InitialExpression = 0 ];

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The tests sign in as the service user; a run without it stops here.
Method OnBeforeAllTests() As %Status
{
    If '##class(OcuRush.Product.ServiceUser).ServiceUserState().credentialExists {
        Return $$$ERROR($$$GeneralError, "OcuRush.Test.Gateway needs an installed instance: the credential " _ ##class(OcuRush.Product.Gateway).#CREDENTIAL _ " does not exist.")
    }
    Return $$$OK
}

Method OnBeforeOneTest(testname As %String) As %Status
{
    Do ..MarkCallLog()
    Return $$$OK
}

/// An event uid no other test or run uses.
Method NewUid() As %String
{
    Return "OCRTEST-" _ $JOB _ "-" _ $Increment(i%Seq)
}

/// Sends <var>method</var> <var>path</var> through <var>class</var> (the gateway or a subclass) while the
/// current device is a file, and checks that the call wrote nothing to it. <var>reply</var> returns the parsed
/// answer and <var>httpStatus</var> the HTTP status of the answer.
Method Send(class As %String, method As %String, path As %String, body, context, Output reply, Output httpStatus) As %Status
{
    Set tSC = ..CallText(class, "Rest", .tText, method, path, body, .reply, context, .httpStatus)
    Do $$$AssertEquals(tText, "", method _ " " _ path _ " wrote nothing to the device")
    Return tSC
}

/// Sends a request the gateway must refuse and checks that it was refused before anything was sent;
/// <var>what</var> names the case in the assertions.
Method AssertRefused(method As %String, path As %String, body, context, what As %String)
{
    Set tText = $System.Status.GetOneStatusText(..Send("OcuRush.Product.Gateway", method, path, body, context, .tReply))
    Do $$$AssertTrue(tText [ "Nothing was sent", "refused before sending: " _ what _ ": " _ $Extract(tText, 1, 160))
}

/// The call log row <var>id</var> as a dynamic object.
ClassMethod Row(id As %Integer) As %DynamicObject
{
    Set tRow = ##class(OcuRush.Store.CallLog).%OpenId(id)
    Return {"id": (id), "method": (tRow.Method), "path": (tRow.Path), "status": (tRow.Status), "ms": (tRow.Ms), "run": (tRow.Run), "day": (tRow.Day), "eventUid": (tRow.EventUid), "at": (tRow.At)}
}

Method TestRestHappyPath()
{
    Set tUid = ..NewUid()
    Set tSC = ..Send("OcuRush.Product.Gateway", "GET", ..#OBJECTS, "", {"run": 7, "day": 2, "eventUid": (tUid)}, .tReply, .tHttp)
    Do $$$AssertStatusOK(tSC, "the call succeeds")
    Do $$$AssertEquals(tHttp, 200, "the HTTP status comes back")
    Do $$$AssertTrue($IsObject(tReply) && (tReply.%IsA("%Library.DynamicArray")), "the answer is a dynamic array")
    Set tFound = 0
    Set tIter = tReply.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If tEntry.objectName = "BOM" Set tFound = 1
    }
    Do $$$AssertTrue(tFound, "the answer lists the BOM object")
    Set tIds = ..CallLogRowsSince()
    Do $$$AssertEquals(tIds.%Size(), 1, "exactly one call log row")
    Set tRow = ..Row(tIds.%Get(0))
    Do $$$AssertEquals(tRow.method, "GET", "the row holds the method")
    Do $$$AssertEquals(tRow.path, ..#OBJECTS, "the row holds the path")
    Do $$$AssertEquals(tRow.status, 200, "the row holds the HTTP status")
    Do $$$AssertTrue(tRow.ms > 0, "the row holds the milliseconds: " _ tRow.ms)
    Do $$$AssertEquals(tRow.run, 7, "the row holds the run")
    Do $$$AssertEquals(tRow.day, 2, "the row holds the day")
    Do $$$AssertEquals(tRow.eventUid, tUid, "the row holds the event uid")
    Do $$$AssertTrue(tRow.at ? 4N1"-"2N1"-"2N1"T"2N1":"2N1":"2N1"."3N1"Z", "the row holds a UTC ISO 8601 time: " _ tRow.at)
}

Method TestRestWithoutContextLeavesRunDayAndUidEmpty()
{
    Set tSC = ..Send("OcuRush.Product.Gateway", "GET", ..#OBJECTS, "", "", .tReply)
    Do $$$AssertStatusOK(tSC, "the call succeeds")
    Set tIds = ..CallLogRowsSince()
    Do $$$AssertEquals(tIds.%Size(), 1, "exactly one call log row")
    Set tRow = ..Row(tIds.%Get(0))
    Do $$$AssertEquals(tRow.status, 200, "the row holds the HTTP status")
    Do $$$AssertEquals(tRow.run, "", "the run is empty")
    Do $$$AssertEquals(tRow.day, "", "the day is empty")
    Do $$$AssertEquals(tRow.eventUid, "", "the event uid is empty")
}

Method TestRestProductErrorReply()
{
    Set tUid = ..NewUid()
    Set tPath = "/api/SC/scdata/v1/issues/" _ tUid
    Set tSC = ..Send("OcuRush.Product.Gateway", "GET", tPath, "", {"eventUid": (tUid)}, .tReply, .tHttp)
    Do $$$AssertStatusNotOK(tSC, "a missing issue is an error")
    Do $$$AssertEquals(tHttp, 404, "the HTTP status of the error comes back")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "GET", "the text names the method: " _ tText)
    Do $$$AssertTrue(tText [ tPath, "the text names the path: " _ tText)
    Do $$$AssertTrue(tText [ "404", "the text names the HTTP status: " _ tText)
    Do $$$AssertEquals($Length(tText, "No Issue with uid") - 1, 1, "the product's message is in the text once: " _ tText)
    Do $$$AssertEquals(tText [ "ERROR #", 0, "the text holds no error prefix: " _ tText)
    Set tIds = ..CallLogRowsSince()
    Do $$$AssertEquals(tIds.%Size(), 1, "exactly one call log row")
    Do $$$AssertEquals(..Row(tIds.%Get(0)).status, 404, "the row holds the HTTP status")
}

Method TestRestEmptyBodyError()
{
    Set tPath = "/api/SC/scmodel/v1/nosuchroute"
    Set tSC = ..Send("OcuRush.Test.GatewayOpenDouble", "GET", tPath, "", "", .tReply)
    Do $$$AssertStatusNotOK(tSC, "an unknown route is an error")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "404", "the text names the HTTP status: " _ tText)
    Do $$$AssertTrue(tText [ tPath, "the text names the path: " _ tText)
    Do $$$AssertEquals(tText [ "ERROR #", 0, "the text holds no error prefix: " _ tText)
    Do $$$AssertEquals(..Row(..CallLogRowsSince().%Get(0)).status, 404, "the row holds the HTTP status")
}

Method TestProductMessageRemovesTheErrorPrefix()
{
    Do $$$AssertEquals(##class(OcuRush.Product.Gateway).ProductMessage("ERROR #5001: Bad thing"), "Bad thing", "one prefix is removed")
    Do $$$AssertEquals(##class(OcuRush.Product.Gateway).ProductMessage("ERROR #5001: ERROR #6059: Bad thing"), "Bad thing", "every leading prefix is removed")
    Do $$$AssertEquals(##class(OcuRush.Product.Gateway).ProductMessage("Bad thing: ERROR #5001: kept"), "Bad thing: ERROR #5001: kept", "a prefix inside the text stays")
    Do $$$AssertEquals(##class(OcuRush.Product.Gateway).ProductMessage("No Issue with uid [X] was found."), "No Issue with uid [X] was found.", "a plain message is unchanged")
}

Method TestRestTransportFailure()
{
    Set tUid = ..NewUid()
    Set tSC = ..Send("OcuRush.Test.GatewayDouble", "GET", ..#OBJECTS, "", {"eventUid": (tUid)}, .tReply, .tHttp)
    Do $$$AssertStatusNotOK(tSC, "nothing listens on port 1, so the call fails")
    Do $$$AssertEquals(tHttp, 0, "no answer came, so the HTTP status is 0")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "127.0.0.1:1", "the text names the host and port: " _ tText)
    Do $$$AssertTrue(tText [ ..#OBJECTS, "the text names the path: " _ tText)
    Do $$$AssertEquals(tText [ "ERROR #", 0, "the text holds no error prefix: " _ tText)
    Set tIds = ..CallLogRowsSince()
    Do $$$AssertEquals(tIds.%Size(), 1, "exactly one call log row")
    Set tRow = ..Row(tIds.%Get(0))
    Do $$$AssertEquals(tRow.status, 0, "the row holds status 0")
    Do $$$AssertEquals(tRow.eventUid, tUid, "the row holds the event uid")
}

/// The gateway calls the web port the install stored (<method>OcuRush.Engine.Config.WebPort</method>), not a fixed one: with a stored port where nothing listens, the call fails in
/// transport and its error names that port; with the instance's own port stored again, the same call succeeds. The stored port is put back after the test.
Method TestTheGatewayCallsTheStoredWebPort()
{
    Set tKept = ##class(OcuRush.Engine.Config).WebPort(), tFault = ""
    Try {
        Do ##class(OcuRush.Engine.Config).Put("webPort", 1)
        Set tSC = ..Send("OcuRush.Product.Gateway", "GET", ..#OBJECTS, "", {"eventUid": (..NewUid())}, .tReply, .tHttp)
        Do $$$AssertStatusNotOK(tSC, "nothing listens on the stored port 1, so the call fails")
        Do $$$AssertEquals(tHttp, 0, "no answer came")
        Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "127.0.0.1:1 ", "the error names the stored port: " _ $System.Status.GetOneStatusText(tSC))
        Do ##class(OcuRush.Engine.Config).Put("webPort", tKept)
        Set tSC = ..Send("OcuRush.Product.Gateway", "GET", ..#OBJECTS, "", {"eventUid": (..NewUid())}, .tReply, .tHttp)
        Do $$$AssertStatusOK(tSC, "with the instance's own port stored the call succeeds")
    } Catch ex {
        Set tFault = ex.DisplayString()
    }
    Do ##class(OcuRush.Engine.Config).Put("webPort", tKept)
    Do $$$AssertEquals(tFault, "", "the test ran to its end")
}

/// Paths, methods, bodies and contexts the gateway does not send are refused before anything is sent and with no row, and a refusal that
/// names a path holding the login of a URL names it without the login.
Method TestRestRefusesPathsOutsideTheProductApi()
{
    Set tPaths = $ListBuild("/csp/sys/x", "/api/SC", "/api/SCx/y", "api/SC/scmodel/v1/objects", "/api/SC/a b", "", "/api/SC/../../csp/sys/x", "/api/SC/a/..", "/api/SC/a/%2E%2e/b", "/api/SC/..?x", "/api/SC/..%2fcsp/sys/x", "/api/SC/a#b", "/api/SC/a" _ $Char(9) _ "b", "/api/SC/a" _ $Char(13, 10) _ "b", "/api/SC/a\b", "/api/SC/" _ $Translate($Justify("", 1993), " ", "a"))
    For i = 1:1:$ListLength(tPaths) {
        Set tPath = $List(tPaths, i)
        Do ..AssertRefused("GET", tPath, "", "", "the path '" _ $Extract(tPath, 1, 40) _ "' (" _ $Length(tPath) _ " characters)")
    }
    Do ..AssertRefused("TRACE", ..#OBJECTS, "", "", "a method the gateway does not send")
    Do ..AssertRefused("POST", ..#OBJECTS, "a text", "", "a body that is not a dynamic object or array")
    Do ..AssertRefused("GET", ..#OBJECTS, "", [], "a context that is not a dynamic object")
    Do ..AssertRefused("GET", ..#OBJECTS, "", {"run": "seven"}, "a run that is not a whole number")
    Do ..AssertRefused("GET", ..#OBJECTS, "", {"day": 2.5}, "a day that is not a whole number")
    Do ..AssertRefused("GET", ..#OBJECTS, "", {"eventUid": ($Translate($Justify("", 201), " ", "u"))}, "an event uid longer than the call log keeps")
    Set tText = $System.Status.GetOneStatusText(..Send("OcuRush.Product.Gateway", "GET", "/api/SC/nosuch/x?u=http://ocruser:ocrStandIn@h/x", "", "", .tReply))
    Do $$$AssertTrue((tText [ "Nothing was sent") && (tText [ "http://h/x") && (tText '[ "ocrStandIn"), "a refusal names the path without the login of a URL in it")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "no request was sent, so no row was written")
}

/// A request with a body sends it as JSON: the product reads it and answers from its content, where an
/// empty request gets a media type error.
Method TestRestSendsTheBodyAsJson()
{
    Set tPath = "/api/SC/scdata/v1/issues"
    Set tSC = ..Send("OcuRush.Test.GatewayOpenDouble", "POST", tPath, {}, {"eventUid": (..NewUid())}, .tReply)
    Do $$$AssertStatusNotOK(tSC, "the product rejects an empty issue")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "POST", "the text names the method: " _ tText)
    Do $$$AssertTrue(tText [ "404", "the product read the JSON body and answered from it: " _ tText)
    Do $$$AssertTrue(tText [ "Unable to find", "the text holds the product's message: " _ tText)
    Do $$$AssertEquals(tText [ "415", 0, "it was not refused for a missing content type: " _ tText)
    Set tSC = ..Send("OcuRush.Test.GatewayOpenDouble", "POST", tPath, "", "", .tReply)
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "415", "with no body the product answers 415, so the body above did arrive: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 2, "one row for each of the two requests")
}

/// The text built from a product reply holds its message once, with no error prefix, and names the method, the
/// path and the HTTP status, with or without a message in the reply.
Method TestErrorTextHoldsAPrefixedMessageOnce()
{
    Set tText = ##class(OcuRush.Product.Gateway).ErrorText("PUT", "/api/SC/x/y", 400, {"Status": "Error", "Message": "ERROR #5001: Bad thing"})
    Do $$$AssertEquals($Length(tText, "Bad thing") - 1, 1, "the message is in the text once: " _ tText)
    Do $$$AssertEquals(tText [ "ERROR #", 0, "the text holds no error prefix: " _ tText)
    Do $$$AssertTrue((tText [ "PUT") && (tText [ "/api/SC/x/y") && (tText [ "400"), "the text names the method, the path and the status: " _ tText)
    Set tText = ##class(OcuRush.Product.Gateway).ErrorText("GET", "/api/SC/x", 404, "")
    Do $$$AssertTrue((tText [ "GET") && (tText [ "404") && (tText [ "no message"), "an empty reply gives plain words: " _ tText)
    Set tText = ##class(OcuRush.Product.Gateway).ErrorText("GET", "/api/SC/x", 500, [1, 2])
    Do $$$AssertTrue((tText [ "500") && (tText [ "no message"), "a reply that is not an object gives plain words: " _ tText)
}

/// A product 500 whose reply holds only <b>errors</b> and a <b>summary</b> (no <b>Message</b>) is read from the summary: its
/// text names the call and the status, holds the summary once with the error prefix removed and the three escapes
/// decoded, and does not say "no message". A reply with a <b>Message</b> keeps using it.
Method TestErrorTextReadsTheSummary()
{
    Set tReply = {"errors": [{"code": 5002, "text": "x"}], "summary": "ERROR #5002: ERROR #5001: &lt;INVALID OREF&gt; in A &amp; B &amp;lt;"}
    Set tText = ##class(OcuRush.Product.Gateway).ErrorText("POST", "/api/SC/scbi/v1/kpiissues", 500, tReply)
    Do $$$AssertTrue((tText [ "POST") && (tText [ "/api/SC/scbi/v1/kpiissues") && (tText [ "500"), "the text names the call and the status: " _ tText)
    Do $$$AssertTrue(tText [ "<INVALID OREF> in A & B &lt;", "the summary is in the text, decoded once: " _ tText)
    Do $$$AssertEquals($Length(tText, "INVALID OREF") - 1, 1, "the summary is in the text once: " _ tText)
    Do $$$AssertEquals(tText [ "ERROR #", 0, "the text holds no error prefix: " _ tText)
    Do $$$AssertEquals(tText [ "no message", 0, "the text does not say there is no message: " _ tText)
    Set tText = ##class(OcuRush.Product.Gateway).ErrorText("POST", "/api/SC/x", 500, {"Message": "the message", "summary": "the summary"})
    Do $$$AssertTrue((tText [ "the message") && (tText '[ "the summary"), "a Message is used before a summary: " _ tText)
    Set tText = ##class(OcuRush.Product.Gateway).ErrorText("POST", "/api/SC/x", 500, {"errors": []})
    Do $$$AssertTrue(tText [ "no message", "a reply with neither says there is no message: " _ tText)
}

/// A call the product answers but whose call log row cannot be written is an error, never a success, and passes
/// on no answer; a failed call whose row cannot be written either gives both reasons.
Method TestRestWithoutItsCallLogRowIsAnError()
{
    Set tReason = ##class(OcuRush.Test.CallLogDouble).#REASON
    Set tSC = ..Send("OcuRush.Test.GatewayLogDouble", "GET", ..#OBJECTS, "", "", .tReply)
    Do $$$AssertStatusNotOK(tSC, "a call whose row was not written is not a success")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ "worked but its call log row was not written") && (tText [ tReason), "the text says the row was not written and why: " _ tText)
    Do $$$AssertEquals(tReply, "", "no answer is passed on")
    Set tText = $System.Status.GetOneStatusText(..Send("OcuRush.Test.GatewayLogDouble", "GET", "/api/SC/scdata/v1/nosuchapi", "", "", .tReply))
    Do $$$AssertTrue((tText [ "404") && (tText [ "not written either") && (tText [ tReason), "a failed call gives both reasons: " _ tText)
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "the double wrote no row")
}

/// When the credential cannot be read, <method>OcuRush.Product.Gateway.Rest</method> says so, sends nothing and
/// writes no row. The double names a credential that does not exist; the real credential is untouched.
Method TestRestWithoutACredentialSendsNothing()
{
    Set tSC = ..Send("OcuRush.Test.GatewayNoCredential", "GET", ..#OBJECTS, "", "", .tReply)
    Do $$$AssertStatusNotOK(tSC, "no credential, no call")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "does not exist", "the text says the credential is missing: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "nothing was sent, so no row was written")
}

/// A method and path pair that is not on the gateway's list of routes is refused before anything is sent, and one that is
/// on it passes the check; a path that fits a listed route but holds two dots in a row or is longer than 2000 characters, and a
/// method the gateway does not send, are still refused by their own checks. The requests go through a double whose credential does not exist, so that a request that passes the
/// check stops at the credential read (nothing is sent and no row is written), while a refused one stops earlier with the
/// refusal's words; only the last two requests reach the product.
Method TestRestSendsOnlyTheListedRoutes()
{
    Set tDouble = "OcuRush.Test.GatewayNoCredential"
    Set tListed = $ListBuild("GET /api/SC/scdata/v1/issues", "GET /api/SC/scdata/v1/productinventories?pageSize=1000", "GET /api/SC/scdata/v1/issues?pageSize=1000&impactedObjectId=OCR-2-D1-expiry-1", "GET /api/SC/scdata/v1/issues/OCR-2-D1-expiry-1", "PATCH /api/SC/scdata/v1/issues/a.b_c-1", "DELETE /api/SC/scdata/v1/issues/x", "GET /api/SC/scmodel/v1/objects", "POST /api/SC/scmodel/v1/objects", "GET /api/SC/scmodel/v1/objects/RushEvent", "POST /api/SC/scmodel/v1/attributes/RushEvent", "POST /api/SC/scbi/v1/kpi/definitions", "GET /api/SC/scbi/v1/kpi/definitions/OcuRushExpiry", "GET /api/SC/scbi/v1/kpi/values/OcuRushExpiry", "GET /api/SC/scbi/v1/kpi/values/OcuRushSupplierOnTime?expandDimension=supplier", "PUT /api/SC/scbi/v1/kpi/definitions/OcuRushExpiry", "POST /api/SC/scbi/v1/kpiissues", "POST /api/SC/scbi/v1/runissueanalysis/OCR-2-D1-expiry-1", "POST /api/SC/scbi/v1/completeissueworkflow/OCR-2-D1-expiry-1")
    Set tOff = $ListBuild("POST /api/SC/scdata/v1/issues", "DELETE /api/SC/scdata/v1/issues", "PUT /api/SC/scdata/v1/issues/x", "DELETE /api/SC/scbi/v1/kpiissues", "GET /api/SC/scbi/v1/kpiissues", "GET /api/SC/scmodel/v1/nosuchroute", "GET /api/SC/scmodel/v1/objects/", "GET /api/SC/scmodel/v1/objects/a_b", "GET /api/SC/scmodel/v1/objects?x=1", "GET /api/SC/scdata/v1/issues/x?a=b", "GET /api/SC/scdata/v1/issues/", "GET /api/SC/scdata/v1/issues/.", "GET /api/SC/scdata/v1/issues?", "GET /api/SC/scdata/v1/issues?pageSize=", "GET /api/SC/scdata/v1/issues?1a=b", "GET /api/SC/scdata/v1/issues?a=b/c", "GET /api/SC/scdata/v1/issues?a=b?c", "GET /api/SC/scdata/v1/issues?a=b&", "GET /api/SC/scdata/v1/issue-s", "GET /api/SC/scdata/v1/issues/x/y", "GET /api/SC/scdata/v1/", "GET /api/SC/scdata/v2/issues", "POST /api/SC/scbi/v1/runissueanalysis/", "POST /api/SC/scbi/v1/runissueanalysis/a/b", "POST /api/SC/scbi/v1/completeissueworkflow/", "POST /api/SC/scbi/v1/completeissueworkflow/a/b")
    For i = 1:1:$ListLength(tListed) {
        Set tPair = $List(tListed, i)
        Set tText = $System.Status.GetOneStatusText(..Send(tDouble, $Piece(tPair, " ", 1), $Piece(tPair, " ", 2), "", "", .tReply))
        Do $$$AssertTrue((tText [ "does not exist") && (tText '[ "Nothing was sent"), "a listed route passes the check: " _ tPair _ ": " _ $Extract(tText, 1, 120))
    }
    For i = 1:1:$ListLength(tOff) {
        Set tPair = $List(tOff, i)
        Set tText = $System.Status.GetOneStatusText(..Send(tDouble, $Piece(tPair, " ", 1), $Piece(tPair, " ", 2), "", "", .tReply))
        Do $$$AssertTrue((tText [ "is not one the game sends") && (tText [ "Nothing was sent"), "an unlisted route is refused before sending: " _ tPair _ ": " _ $Extract(tText, 1, 120))
    }
    Set tShaped = $ListBuild("GET /api/SC/scdata/v1/issues/..", "DELETE /api/SC/scdata/v1/issues/a..b", "POST /api/SC/scbi/v1/runissueanalysis/..", "GET /api/SC/scdata/v1/issues/" _ $Translate($Justify("", 1980), " ", "a"))
    For i = 1:1:$ListLength(tShaped) {
        Set tPair = $List(tShaped, i)
        Set tText = $System.Status.GetOneStatusText(..Send(tDouble, $Piece(tPair, " ", 1), $Piece(tPair, " ", 2), "", "", .tReply))
        Do $$$AssertTrue((tText [ "two dots in a row, so '") && (tText '[ "is not one the game sends") && (tText [ "Nothing was sent"), "a path that fits a listed route is still refused by its shape: " _ $Extract(tPair, 1, 60) _ ": " _ $Extract(tText, 1, 120))
    }
    Set tText = $System.Status.GetOneStatusText(..Send(tDouble, "TRACE", ..#OBJECTS, "", "", .tReply))
    Do $$$AssertTrue((tText [ "The method 'TRACE' is not one the gateway sends.") && (tText [ "Nothing was sent"), "a method the gateway does not send is refused by the method check: " _ $Extract(tText, 1, 120))
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "no request was sent, so no call log row was written")
    Do $$$AssertEquals($System.Status.GetOneStatusText(..Send("OcuRush.Product.Gateway", "POST", "/api/SC/scdata/v1/issues", {}, "", .tReply)) [ "is not one the game sends", 1, "the gateway itself refuses a post to a list route")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "and sends nothing")
    Do $$$AssertEquals($System.Status.GetOneStatusText(..Send("OcuRush.Test.GatewayOpenDouble", "POST", "/api/SC/scdata/v1/issues", {}, "", .tReply)) [ "is not one the game sends", 0, "the test double allows it")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 1, "and sends it")
}

Method TestRestWritesNothingToTheDevice()
{
    Set tSC = ..Send("OcuRush.Product.Gateway", "GET", ..#OBJECTS, "", "", .tReply)
    Do $$$AssertStatusOK(tSC, "a successful call")
    Set tSC = ..Send("OcuRush.Test.GatewayOpenDouble", "GET", "/api/SC/scmodel/v1/nosuchroute", "", "", .tReply)
    Do $$$AssertStatusNotOK(tSC, "a failed call")
    Set tSC = ..Send("OcuRush.Test.GatewayDouble", "GET", ..#OBJECTS, "", "", .tReply)
    Do $$$AssertStatusNotOK(tSC, "a call that fails in transport")
    Set tSC = ..Send("OcuRush.Product.Gateway", "GET", "/csp/sys/x", "", "", .tReply)
    Do $$$AssertStatusNotOK(tSC, "a refused call")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 3, "three requests were sent, so three rows were written")
}

/// <method>OcuRush.Product.Gateway.Scrub</method> (AD-13, the lead's ruling U-42), shown with stand-in values that are no credential: the
/// password it is given is replaced by the words of the withheld password, wherever it occurs; the value of an <b>Authorization</b> header
/// of any scheme (Basic, Bearer, Digest, one the gateway does not know), in any case, after a colon or an equals sign, on its own line or
/// in a JSON member, is replaced and the next line is kept; the <b>user:password@</b> of a URL is removed, also when the password holds
/// an <b>@</b>; and the Basic token of the user and password is withheld wherever it stands. The assertions describe the cases and never
/// hold a text.
Method TestScrubWithholdsThePasswordAnAuthorizationHeaderAndAUrlLogin()
{
    Set tPw = "ocrStandInSecret7f3a9", tWords = "(the service password, withheld)"
    Set tClass = "OcuRush.Product.Gateway"
    Do $$$AssertEquals($ClassMethod(tClass, "Scrub", "a " _ tPw _ " b " _ tPw, tPw), "a " _ tWords _ " b " _ tWords, "every occurrence of the password is replaced")
    Do $$$AssertEquals($ClassMethod(tClass, "Scrub", "a " _ tPw _ " b", ""), "a " _ tPw _ " b", "with no password to withhold the text keeps the words it has")
    Do $$$AssertEquals($ClassMethod(tClass, "Scrub", "", tPw), "", "an empty text stays empty")
    For tScheme = "Basic b2NydXNlcjpwdw==", "Bearer abc.def.ghi", "Digest username=""u"", realm=""r""", "NTLM TlRMTVNTUAAB", "Negotiate YIIB" {
        Set tScrubbed = $ClassMethod(tClass, "Scrub", "Rejected." _ $Char(10) _ "Authorization: " _ tScheme _ $Char(10) _ "Next line.", "")
        Do $$$AssertEquals(tScrubbed, "Rejected." _ $Char(10) _ "Authorization: (withheld)" _ $Char(10) _ "Next line.", "the " _ $Piece(tScheme, " ", 1) _ " scheme's value is withheld and the next line is kept")
    }
    Do $$$AssertEquals($ClassMethod(tClass, "Scrub", "sent authorization=Bearer abc.def", ""), "sent authorization=(withheld)", "the lower-case equals-sign form is withheld")
    Do $$$AssertEquals($ClassMethod(tClass, "Scrub", "AUTHORIZATION :Basic abc", ""), "AUTHORIZATION :(withheld)", "the upper-case form with a space before the colon is withheld")
    Set tJson = $ClassMethod(tClass, "Scrub", "{""Authorization"":""Bearer abc.def""}", "")
    Do $$$AssertEquals(tJson [ "abc.def", 0, "a JSON member named Authorization is withheld")
    Do $$$AssertEquals($ClassMethod(tClass, "Scrub", "GET http://ocruser:p%40ss@127.0.0.1:52773/api/SC/x failed", ""), "GET http://127.0.0.1:52773/api/SC/x failed", "the login of a URL is removed")
    Do $$$AssertEquals($ClassMethod(tClass, "Scrub", "see https://u:pa@ss@host/x and ftp://a:b@h", ""), "see https://host/x and ftp://h", "also with an @ in the password, and in each URL of the text")
    Do $$$AssertEquals($ClassMethod(tClass, "Scrub", "http://:pw@host/x", ""), "http://host/x", "also with no user name")
    Set tToken = $System.Encryption.Base64Encode("ocrstandinuser:" _ tPw, 1)
    Do $$$AssertEquals($ClassMethod(tClass, "Scrub", "The header 'Basic " _ tToken _ "' is invalid; token " _ tToken, tPw, "ocrstandinuser"), "The header 'Basic (withheld)' is invalid; token (withheld)", "the Basic token of the user and password is withheld wherever it stands")
}

/// <method>OcuRush.Product.Gateway.Scrub</method> leaves a text with none of the three alone: words that merely mention authorization, a URL with
/// no login or only a user name, a port number, an <b>@</b> in a path, and a path that holds a colon.
Method TestScrubLeavesAPlainTextAlone()
{
    Set tClass = "OcuRush.Product.Gateway"
    For tText = "The product answered GET /api/SC/scdata/v1/issues/x with HTTP 401 and no message.", "Authorization failed for the request.", "The authorization header was missing.", "GET http://127.0.0.1:52773/api/SC/x did not answer", "ftp://user@host/x", "http://host:8080/a@b", "http://host:80/x:y@z", "key=value and token: none" {
        Do $$$AssertEquals($ClassMethod(tClass, "Scrub", tText, ""), tText, "a text with no secret shape is kept: " _ $Extract(tText, 1, 40))
    }
}

/// The gateway class defines only the REST client and its list of routes, the call log, the credential read and the output capture:
/// no other class of the <b>OcuRush.Product</b> package defines a method or a parameter of the same name, and
/// every class of the package extends the gateway.
Method TestTheGatewayKeepsOnlyItsOwnMembers()
{
    Set tGateway = "OcuRush.Product.Gateway"
    Set tKinds = $ListBuild("MethodDefinition", "ParameterDefinition")
    Set tExpected = $ListBuild("CaptureStart,CaptureStop,Contains,CredentialReadProbe,CredentialResource,ErrorText,OnRoute,ProductMessage,QueryFits,ReadReply,Refusal,Rest,Routes,Scrub,SearchControl,SecretIn,SegmentsFit,ServiceCredential", "CALLLOG,CREDENTIAL,CREDENTIALAPP,CREDENTIALRESOURCES,CREDENTIALROLE,HOST,PORT,RESTPREFIX,ROUTES,TIMEOUT")
    For k = 1:1:2 {
        Kill tOwn, tHome
        Set tTwice = "", tOwnList = ""
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT parent, Name FROM %Dictionary." _ $List(tKinds, k) _ " WHERE parent LIKE 'OcuRush.Product.%'")
        While tRS.%Next() {
            Set tClass = tRS.%Get("parent"), tName = tRS.%Get("Name")
            If $Data(tHome(tName)) Set tTwice = tTwice _ $Select(tTwice = "": "", 1: ",") _ tName
            Set tHome(tName) = tClass
            If tClass = tGateway Set tOwn(tName) = ""
        }
        Set tName = ""
        For {
            Set tName = $Order(tOwn(tName))
            If tName = "" Quit
            Set tOwnList = tOwnList _ $Select(tOwnList = "": "", 1: ",") _ tName
        }
        Do $$$AssertEquals(tOwnList, $List(tExpected, k), "the gateway defines exactly these " _ $Piece($List(tKinds, k), "Definition") _ "s")
        Do $$$AssertEquals(tTwice, "", "no " _ $Piece($List(tKinds, k), "Definition") _ " name is defined by two classes of the package")
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Name FROM %Dictionary.ClassDefinition WHERE Name LIKE 'OcuRush.Product.%'")
    Set tCount = 0
    While tRS.%Next() {
        Set tCount = tCount + 1
        Set tClass = tRS.%Get("Name")
        Do $$$AssertTrue($ClassMethod(tClass, "%IsA", tGateway), tClass _ " extends the gateway")
    }
    Do $$$AssertTrue(tCount >= 7, "the package holds the gateway and its six concern classes: " _ tCount)
}

}
