/// Tests of <method>OcuRush.Product.Gateway.Rest</method> on an installed instance: it signs in from the
/// service credential, parses the answer, writes one call log row per request it sends, turns a non-2xx answer
/// and a transport failure into a plain error status, refuses a path outside /api/SC/ before it sends, and
/// writes nothing to the current device. Each test gives its calls its own event uid, and the call log rows a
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
    If '##class(OcuRush.Product.Gateway).ServiceUserState().credentialExists {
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
/// answer.
Method Send(class As %String, method As %String, path As %String, body, context, Output reply) As %Status
{
    Set tSC = ..CallText(class, "Rest", .tText, method, path, body, .reply, context)
    Do $$$AssertEquals(tText, "", method _ " " _ path _ " wrote nothing to the device")
    Return tSC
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
    Set tSC = ..Send("OcuRush.Product.Gateway", "GET", ..#OBJECTS, "", {"run": 7, "day": 2, "eventUid": (tUid)}, .tReply)
    Do $$$AssertStatusOK(tSC, "the call succeeds")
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
    Set tSC = ..Send("OcuRush.Product.Gateway", "GET", tPath, "", {"eventUid": (tUid)}, .tReply)
    Do $$$AssertStatusNotOK(tSC, "a missing issue is an error")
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
    Set tSC = ..Send("OcuRush.Product.Gateway", "GET", tPath, "", "", .tReply)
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
    Set tSC = ..Send("OcuRush.Test.GatewayDouble", "GET", ..#OBJECTS, "", {"eventUid": (tUid)}, .tReply)
    Do $$$AssertStatusNotOK(tSC, "nothing listens on port 1, so the call fails")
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

Method TestRestRefusesPathsOutsideTheProductApi()
{
    Set tPaths = $ListBuild("/csp/sys/x", "/api/SC", "/api/SCx/y", "api/SC/scmodel/v1/objects", "/api/SC/a b", "", "/api/SC/../../csp/sys/x", "/api/SC/a/..", "/api/SC/a/%2E%2e/b", "/api/SC/a#b", "/api/SC/a" _ $Char(9) _ "b", "/api/SC/a" _ $Char(13, 10) _ "b", "/api/SC/a\b", "/api/SC/" _ $Justify("", 2000))
    For i = 1:1:$ListLength(tPaths) {
        Set tPath = $List(tPaths, i)
        Set tSC = ..Send("OcuRush.Product.Gateway", "GET", tPath, "", "", .tReply)
        Do $$$AssertStatusNotOK(tSC, "refused: '" _ $Extract(tPath, 1, 40) _ "'")
        Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "Nothing was sent", "the refusal says nothing was sent: " _ $Extract($System.Status.GetOneStatusText(tSC), 1, 120))
    }
    Set tSC = ..Send("OcuRush.Product.Gateway", "TRACE", ..#OBJECTS, "", "", .tReply)
    Do $$$AssertStatusNotOK(tSC, "a method the gateway does not send is refused")
    Set tSC = ..Send("OcuRush.Product.Gateway", "POST", ..#OBJECTS, "a text", "", .tReply)
    Do $$$AssertStatusNotOK(tSC, "a body that is not a dynamic object or array is refused")
    Set tSC = ..Send("OcuRush.Product.Gateway", "GET", ..#OBJECTS, "", [], .tReply)
    Do $$$AssertStatusNotOK(tSC, "a context that is not a dynamic object is refused")
    Set tSC = ..Send("OcuRush.Product.Gateway", "GET", ..#OBJECTS, "", {"run": "seven"}, .tReply)
    Do $$$AssertStatusNotOK(tSC, "a run that is not a whole number is refused")
    Set tSC = ..Send("OcuRush.Product.Gateway", "GET", ..#OBJECTS, "", {"day": 2.5}, .tReply)
    Do $$$AssertStatusNotOK(tSC, "a day that is not a whole number is refused")
    Set tSC = ..Send("OcuRush.Product.Gateway", "GET", ..#OBJECTS, "", {"eventUid": ($Justify("", 201))}, .tReply)
    Do $$$AssertStatusNotOK(tSC, "an event uid longer than the call log keeps is refused")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "no request was sent, so no row was written")
}

/// A request with a body sends it as JSON: the product reads it and answers from its content, where an
/// empty request gets a media type error.
Method TestRestSendsTheBodyAsJson()
{
    Set tPath = "/api/SC/scdata/v1/issues"
    Set tSC = ..Send("OcuRush.Product.Gateway", "POST", tPath, {}, {"eventUid": (..NewUid())}, .tReply)
    Do $$$AssertStatusNotOK(tSC, "the product rejects an empty issue")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "POST", "the text names the method: " _ tText)
    Do $$$AssertTrue(tText [ "404", "the product read the JSON body and answered from it: " _ tText)
    Do $$$AssertTrue(tText [ "Unable to find", "the text holds the product's message: " _ tText)
    Do $$$AssertEquals(tText [ "415", 0, "it was not refused for a missing content type: " _ tText)
    Set tSC = ..Send("OcuRush.Product.Gateway", "POST", tPath, "", "", .tReply)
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

Method TestRestWritesNothingToTheDevice()
{
    Set tSC = ..Send("OcuRush.Product.Gateway", "GET", ..#OBJECTS, "", "", .tReply)
    Do $$$AssertStatusOK(tSC, "a successful call")
    Set tSC = ..Send("OcuRush.Product.Gateway", "GET", "/api/SC/scmodel/v1/nosuchroute", "", "", .tReply)
    Do $$$AssertStatusNotOK(tSC, "a failed call")
    Set tSC = ..Send("OcuRush.Test.GatewayDouble", "GET", ..#OBJECTS, "", "", .tReply)
    Do $$$AssertStatusNotOK(tSC, "a call that fails in transport")
    Set tSC = ..Send("OcuRush.Product.Gateway", "GET", "/csp/sys/x", "", "", .tReply)
    Do $$$AssertStatusNotOK(tSC, "a refused call")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 3, "three requests were sent, so three rows were written")
}

}
