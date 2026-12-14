/// OcuRush's JSON routes, served at /ocurush/api: unauthenticated, no session, no cookie, and no body read except by the choice route.
/// Every answer is JSON with camelCase keys; an error is
/// {"error":{"code":"<kebab-code>","message":"<plain words>"}} with the matching status. A failure that answers 500 is recorded in
/// <class>OcuRush.Engine.Log</class> (<method>OcuRush.Engine.Turn.Failed</method>) when the engine call itself did not record it; the
/// answer never holds the logged text.
/// <ul>
/// <li>GET /health: the release version.</li>
/// <li>POST /seat: joins the game (<method>OcuRush.Engine.Turn.Join</method>), 200 {"token", "seat": {"status", "position"}}; no <b>token</b> for a seat or place that has not ended.</li>
/// <li>DELETE /seat: gives up the seat or leaves the queue (<method>OcuRush.Engine.Turn.Leave</method>), 200 {"seat"}.</li>
/// <li>POST /game: a new game (<method>OcuRush.Engine.Turn.Route</method>), 200 {"run", "game": {"season", "day", "date"}}.</li>
/// <li>POST /day/advance: the next day (<method>OcuRush.Engine.Turn.Route</method>), 200 {"run", "game", "events": [{"id", "kind"}]}.</li>
/// <li>GET /state: the game and the day's scenes (<method>OcuRush.Engine.Turn.Route</method>), 200 with the state
/// (<class>OcuRush.Engine.State</class>), or the queue view for a visitor who does not hold the seat.</li>
/// <li>POST /scenes/&lt;sceneId&gt;/choice: the choice of the option the JSON body <b>{"option": "&lt;option id&gt;"}</b> names
/// (<method>OcuRush.Engine.Turn.Route</method>), 202 {"run", "scene", "decision"}.</li>
/// <li>GET /lots/next/&lt;itemId&gt;?asOf=&lt;date&gt;&amp;minDays=&lt;days&gt;: the lot of the item that expires next
/// (<method>OcuRush.Engine.Turn.NextLot</method>), 200 {"itemId", "asOf", "minDays", "lot"}; public, it takes no turn.</li>
/// </ul>
/// The seat token of a request is the header <b>X-OcuRush-Seat</b> (<method>Token</method>), and a value that is not a token counts as none. The three routes that change the game need
/// the seated token and answer 423 <b>not-seated</b> with <b>position</b> (the place in the queue, or null) otherwise; a queue with 20 places answers <b>POST /seat</b> 503 <b>queue-full</b>.
/// No answer carries a cross-origin header or a cookie, and no answer holds a token but the one of <b>POST /seat</b>.
/// A body of the choice route that is not a JSON object with a non-empty string <b>option</b> answers 400 <b>bad-request</b> before any
/// engine call, and so does an item id, <b>asOf</b> or <b>minDays</b> of the lots route that <method>LotQuery</method> refuses. A refusal of the engine answers with the status <method>RefusalStatus</method> gives its code (<b>reset-in-progress</b>,
/// <b>no-game</b>, <b>season-over</b>, <b>day-in-play</b>, <b>game-moved-on</b>, <b>busy</b>, <b>not-ready</b> or <b>choice-made</b>: 409;
/// <b>not-found</b>: 404; <b>no-such-option</b>: 400; <b>not-seated</b>: 423; <b>queue-full</b>: 503) and its plain words; any other failure answers 500 with the code
/// <b>server-error</b> and no engine or product text.
Class OcuRush.Api.Game Extends %CSP.REST
{

/// No CSP session: the routes set no cookie.
Parameter UseSession = 0;

Parameter CONTENTTYPE = "application/json";

Parameter CHARSET = "utf-8";

/// The status line of the 503 answer of <b>queue-full</b>; the web framework has no parameter for it.
Parameter HTTP503SERVICEUNAVAILABLE = "503 Service Unavailable";

/// The words of every 500 answer.
Parameter SERVERTEXT = "The server could not answer.";

/// The words of the 400 answer for an item id that <method>LotQuery</method> refuses.
Parameter ITEMTEXT = "The item id must be 1 to 50 letters, digits, dots, hyphens or underscores.";

/// The words of the 400 answer for an <b>asOf</b> that <method>LotQuery</method> refuses.
Parameter ASOFTEXT = "The asOf date must be a real date written YYYY-MM-DD, from 2000-01-01 to 2099-12-31.";

/// The words of the 400 answer for a <b>minDays</b> that <method>LotQuery</method> refuses.
Parameter MINDAYSTEXT = "The minDays value must be a whole number of days from 0 to 365.";

/// The first date <method>LotQuery</method> accepts as <b>asOf</b>.
Parameter ASOFFIRST = "2000-01-01";

/// The last date <method>LotQuery</method> accepts as <b>asOf</b>.
Parameter ASOFLAST = "2099-12-31";

/// The largest <b>minDays</b> <method>LotQuery</method> accepts.
Parameter MINDAYSMOST = 365;

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
  <Route Url="/health" Method="GET" Call="Health"/>
  <Route Url="/seat" Method="POST" Call="Join"/>
  <Route Url="/seat" Method="DELETE" Call="Leave"/>
  <Route Url="/game" Method="POST" Call="NewGame"/>
  <Route Url="/day/advance" Method="POST" Call="AdvanceDay"/>
  <Route Url="/state" Method="GET" Call="State"/>
  <Route Url="/scenes/:sceneId/choice" Method="POST" Call="Choose"/>
  <Route Url="/lots/next/:itemId" Method="GET" Call="NextLot"/>
  <Route Url="/(.*)" Method="GET" Call="NotFound"/>
</Routes>
}

/// GET /health: {"status":"ok","version":"<the release version>","ready":<true once the start duty has finished for this start of the production>,"weatherMode":"live" or "recorded",
/// "seat":"free" or "taken" (<method>OcuRush.Engine.Seat.Status</method>, judged by the seat's idle rules with no write),"queue":<the places that wait>,"logFull":<true while the engine log holds its cap marker>}.
/// A read of the state only: it counts as no seat activity (AD-10).
ClassMethod Health() As %Status
{
    Set tSeat = ##class(OcuRush.Engine.Seat).Status()
    Set tHealth = {"status": "ok", "version": (##class(OcuRush.Engine.Config).Version())}
    Do tHealth.%Set("ready", ''##class(OcuRush.Engine.Restart).Ready(), "boolean")
    Set tHealth.weatherMode = ##class(OcuRush.Engine.Config).WeatherMode()
    Set tHealth.seat = tSeat.seat
    Set tHealth.queue = tSeat.queue
    Do tHealth.%Set("logFull", ''##class(OcuRush.Engine.Log).Full(), "boolean")
    Set %response.Status = ..#HTTP200OK
    Write tHealth.%ToJSON()
    Return $$$OK
}

/// The seat token of the request: the header <b>X-OcuRush-Seat</b> when it is exactly 43 characters of the token alphabet (<method>OcuRush.Engine.Seat.Valid</method>), else "".
ClassMethod Token() As %String
{
    Set tToken = %request.GetCgiEnv("HTTP_X_OCURUSH_SEAT")
    Return $Select(##class(OcuRush.Engine.Seat).Valid(tToken): tToken, 1: "")
}

/// POST /seat: joins the game. 200 with <b>seat</b> and, for a visitor with no live seat or place, the new <b>token</b>; 503 <b>queue-full</b>; 500 for any other failure.
ClassMethod Join() As %Status
{
    Try {
        Set tSC = ##class(OcuRush.Engine.Turn).Join(..Token(), .tReply)
        Set tBody = {}
        If tReply.token '= "" Do tBody.%Set("token", tReply.token)
        Do tBody.%Set("seat", tReply.seat)
        Return ..Answer(tSC, tReply, tBody)
    } Catch ex {
        Do ##class(OcuRush.Engine.Turn).Failed("POST /seat", ex.AsStatus())
    }
    Return ..Fail(..#HTTP500INTERNALSERVERERROR, "server-error", ..#SERVERTEXT)
}

/// DELETE /seat: gives up the seat or leaves the queue, and answers 200 with <b>seat</b> <b>none</b> also for a token that holds neither; 500 for a failure.
ClassMethod Leave() As %Status
{
    Try {
        Set tSC = ##class(OcuRush.Engine.Turn).Leave(..Token(), .tReply)
        Return ..Answer(tSC, tReply, {"seat": (tReply.seat)})
    } Catch ex {
        Do ##class(OcuRush.Engine.Turn).Failed("DELETE /seat", ex.AsStatus())
    }
    Return ..Fail(..#HTTP500INTERNALSERVERERROR, "server-error", ..#SERVERTEXT)
}

/// POST /game: starts a new game. 200 with <b>run</b> and <b>game</b>; 423 without the seat's token; 409 for a refusal; 500 for any other failure.
ClassMethod NewGame() As %Status
{
    Try {
        Set tSC = ##class(OcuRush.Engine.Turn).Route("newgame", ..Token(), .tReply)
        Return ..Answer(tSC, tReply, {"run": (tReply.run), "game": (tReply.game)})
    } Catch ex {
        Do ##class(OcuRush.Engine.Turn).Failed("POST /game", ex.AsStatus())
    }
    Return ..Fail(..#HTTP500INTERNALSERVERERROR, "server-error", ..#SERVERTEXT)
}

/// POST /day/advance: moves the game to the next day. 200 with <b>run</b>, <b>game</b> and <b>events</b>; 423 without the seat's token; 409 for a refusal; 500
/// for any other failure.
ClassMethod AdvanceDay() As %Status
{
    Try {
        Set tSC = ##class(OcuRush.Engine.Turn).Route("advance", ..Token(), .tReply)
        Return ..Answer(tSC, tReply, {"run": (tReply.run), "game": (tReply.game), "events": (tReply.events)})
    } Catch ex {
        Do ##class(OcuRush.Engine.Turn).Failed("POST /day/advance", ex.AsStatus())
    }
    Return ..Fail(..#HTTP500INTERNALSERVERERROR, "server-error", ..#SERVERTEXT)
}

/// GET /state: reads the game and the day's scenes for the seated token, else the queue view. 200 with the state; 409 for a refusal (<b>busy</b> or <b>no-game</b>, for the seated token only); 500 for any
/// other failure.
ClassMethod State() As %Status
{
    Try {
        Set tSC = ##class(OcuRush.Engine.Turn).Route("state", ..Token(), .tReply)
        Return ..Answer(tSC, tReply, tReply.state)
    } Catch ex {
        Do ##class(OcuRush.Engine.Turn).Failed("GET /state", ex.AsStatus())
    }
    Return ..Fail(..#HTTP500INTERNALSERVERERROR, "server-error", ..#SERVERTEXT)
}

/// POST /scenes/&lt;sceneId&gt;/choice: chooses an option of a scene. The body is read as JSON; one that does not parse to an object, or
/// has no <b>option</b> that is a non-empty string, answers 400 <b>bad-request</b> before the engine is called. Otherwise 423 without the seat's token, else 202 with
/// <b>run</b>, <b>scene</b> and <b>decision</b>; a refusal answers with its status (<method>RefusalStatus</method>); 500 for any other
/// failure. The route sets no cookie.
ClassMethod Choose(sceneId As %String) As %Status
{
    Try {
        Set tOption = ""
        Try {
            Set tBody = {}.%FromJSON(%request.Content)
            If $IsObject(tBody) && tBody.%IsA("%Library.DynamicObject") && (tBody.%GetTypeOf("option") = "string") Set tOption = tBody.option
        } Catch tEx {
            Set tOption = ""
        }
        If tOption = "" Return ..ReportHttpStatusCode(..#HTTP400BADREQUEST)
        Set tSC = ##class(OcuRush.Engine.Turn).Route("choose", ..Token(), .tReply, {"sceneId": (sceneId), "optionId": (tOption)})
        Return ..Answer(tSC, tReply, {"run": (tReply.run), "scene": (tReply.scene), "decision": (tReply.decision)}, ..#HTTP202ACCEPTED)
    } Catch ex {
        Do ##class(OcuRush.Engine.Turn).Failed("POST /scenes/:sceneId/choice", ex.AsStatus())
    }
    Return ..Fail(..#HTTP500INTERNALSERVERERROR, "server-error", ..#SERVERTEXT)
}

/// GET /lots/next/&lt;itemId&gt;: the lot of the item that expires next, by the rule of <method>OcuRush.Engine.Lots.Good</method>, for the
/// query parameters <b>asOf</b> and <b>minDays</b> (each optional; see <method>LotQuery</method>). An input that <method>LotQuery</method>
/// refuses answers 400 <b>bad-request</b> with its words before any engine call. Otherwise 200 with the answer of
/// <method>OcuRush.Engine.Lots.NextInStock</method>; 404 <b>not-found</b> when no lot is good, 409 for a refusal; 500 for any other failure.
/// It needs no seat and takes no turn.
ClassMethod NextLot(itemId As %String) As %Status
{
    Try {
        Set tAsOf = %request.Get("asOf"), tMinDays = %request.Get("minDays")
        If '..LotQuery(itemId, .tAsOf, .tMinDays, .tText) Return ..Fail(..#HTTP400BADREQUEST, "bad-request", tText)
        Set tSC = ##class(OcuRush.Engine.Turn).NextLot(itemId, tAsOf, tMinDays, .tReply)
        Return ..Answer(tSC, tReply, tReply.nextLot)
    } Catch ex {
        Do ##class(OcuRush.Engine.Turn).Failed("GET /lots/next/:itemId", ex.AsStatus())
    }
    Return ..Fail(..#HTTP500INTERNALSERVERERROR, "server-error", ..#SERVERTEXT)
}

/// Checks the input of <method>NextLot</method> in this order and stops at the first fault, with its words in <var>message</var> (the
/// <b>ITEMTEXT</b>, <b>ASOFTEXT</b> and <b>MINDAYSTEXT</b> parameters): <var>itemId</var> is 1 to 50 letters, digits, dots, hyphens or
/// underscores (ASCII only); <var>asOf</var> is "" or a real date written <b>YYYY-MM-DD</b> from <b>ASOFFIRST</b> to <b>ASOFLAST</b>; <var>minDays</var>
/// is "" or 1 to 3 ASCII digits that make a number of at most <b>MINDAYSMOST</b>. Returns 1 when all is well, and then <var>minDays</var> is
/// the number (<method>OcuRush.Engine.Lots</method>'s <b>MINDAYS</b> for ""). Pure.
ClassMethod LotQuery(itemId As %String, ByRef asOf As %String, ByRef minDays As %String, Output message As %String) As %Boolean
{
    Set message = ""
    If (itemId '? 1.50(1AN,1"-",1"_",1".")) || ($Length($ZCVT(itemId, "O", "UTF8")) '= $Length(itemId)) {
        Set message = ..#ITEMTEXT
        Return 0
    }
    If asOf '= "" {
        Set tValid = (asOf ? 4N1"-"2N1"-"2N)
        If tValid {
            Set tDays = $ZDateH(asOf, 3, , , , , , , "")
            Set tValid = (tDays '= "") && ($ZDate(tDays, 3) = asOf) && '(..#ASOFFIRST ] asOf) && '(asOf ] ..#ASOFLAST)
        }
        If 'tValid {
            Set message = ..#ASOFTEXT
            Return 0
        }
    }
    If minDays = "" {
        Set minDays = ##class(OcuRush.Engine.Lots).#MINDAYS
    } Else {
        If ($Length(minDays) > 3) || ($Translate(minDays, "0123456789") '= "") || (+minDays > ..#MINDAYSMOST) {
            Set message = ..#MINDAYSTEXT
            Return 0
        }
        Set minDays = +minDays
    }
    Return 1
}

/// The HTTP status of the refusal <var>code</var> of a route: 404 for <b>not-found</b>, 400 for <b>bad-request</b> and
/// <b>no-such-option</b>, 423 for <b>not-seated</b>, 503 for <b>queue-full</b>, and 409 for every other code. Pure.
ClassMethod RefusalStatus(code As %String) As %String
{
    Return $Case(code, "not-found": ..#HTTP404NOTFOUND, "bad-request": ..#HTTP400BADREQUEST, "no-such-option": ..#HTTP400BADREQUEST, "not-seated": ..#HTTP423LOCKED, "queue-full": ..#HTTP503SERVICEUNAVAILABLE, : ..#HTTP409CONFLICT)
}

/// Answers the status <var>status</var> of a turn: the status <method>RefusalStatus</method> gives with the refusal code and words of
/// <var>reply</var> when it holds a refusal, else 500 <b>server-error</b> with <parameter>SERVERTEXT</parameter> alone when
/// <var>status</var> is an error (no engine or product text), else <var>okStatus</var> (200 when it is "") with <var>body</var>.
ClassMethod Answer(status As %Status, reply As %DynamicObject, body As %DynamicObject, okStatus As %String = "") As %Status [ Private ]
{
    If reply.refusal '= "" Return ..Fail(..RefusalStatus(reply.refusal), reply.refusal, reply.message, $Select(reply.refusal '= "not-seated": -1, reply.%GetTypeOf("position") = "null": "", 1: reply.position))
    If $$$ISERR(status) Return ..Fail(..#HTTP500INTERNALSERVERERROR, "server-error", ..#SERVERTEXT)
    Set %response.Status = $Select(okStatus = "": ..#HTTP200OK, 1: okStatus)
    Write body.%ToJSON()
    Return $$$OK
}

/// The answer to a route that does not exist: 404, code not-found.
ClassMethod NotFound(path As %String = "") As %Status
{
    Return ..Fail(..#HTTP404NOTFOUND, "not-found", "There is no such route.")
}

/// Answers with status <var>status</var> (for example <parameter>HTTP404NOTFOUND</parameter>) and the
/// error body with <var>code</var> (kebab-case) and <var>message</var> (plain words); a <var>position</var> other than -1 adds the member
/// <b>position</b> to the error: the number, or null for "".
ClassMethod Fail(status As %String, code As %String, message As %String, position As %String = -1) As %Status
{
    Set %response.Status = status
    Set %response.ContentType = ..#CONTENTTYPE
    Set tError = {"code": (code), "message": (message)}
    If position '= -1 {
        If position = "" {
            Do tError.%Set("position", "", "null")
        } Else {
            Do tError.%Set("position", +position, "number")
        }
    }
    Write {"error": (tError)}.%ToJSON()
    Return $$$OK
}

/// Answers a status the framework reports (an unknown verb, an error) with the same error body.
ClassMethod ReportHttpStatusCode(pHttpStatus, pSC As %Status = {$$$OK}) As %Status
{
    Set tCode = $Case(+pHttpStatus, 400: "bad-request", 401: "unauthorized", 403: "forbidden", 404: "not-found", 405: "method-not-allowed", 406: "not-acceptable", 415: "unsupported-media-type", : $Select(+pHttpStatus < 500: "bad-request", 1: "server-error"))
    If +pHttpStatus >= 500 {
        Set tRoute = $Select($IsObject($Get(%request)): %request.Method _ " " _ $Piece(%request.URL, "?", 1), 1: "")
        Do ##class(OcuRush.Engine.Turn).Failed(tRoute, $Select($$$ISERR(pSC): pSC, 1: $$$ERROR($$$GeneralError, "The framework reported the HTTP status " _ +pHttpStatus _ ".")))
    }
    Set tMessage = $Case(tCode, "bad-request": "The request could not be understood.", "unauthorized": "This route needs a sign-in.", "forbidden": "This is not allowed.", "not-found": "There is no such route.", "method-not-allowed": "This route does not take that method.", "not-acceptable": "This route cannot answer in that format.", "unsupported-media-type": "This route does not take that kind of content.", : ..#SERVERTEXT)
    Return ..Fail(pHttpStatus, tCode, tMessage)
}

}
