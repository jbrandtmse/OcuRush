/// OcuRush's JSON routes, served at /ocurush/api: unauthenticated, no session, no cookie, and no body read except by the choice route.
/// Every answer is JSON with camelCase keys; an error is
/// {"error":{"code":"<kebab-code>","message":"<plain words>"}} with the matching status. A failure that answers 500 is recorded in
/// <class>OcuRush.Engine.Log</class> (<method>OcuRush.Engine.Turn.Failed</method>) when the engine call itself did not record it; the
/// answer never holds the logged text.
/// <ul>
/// <li>GET /health: the release version.</li>
/// <li>POST /game: a new game (<method>OcuRush.Engine.Turn.NewGame</method>), 200 {"run", "game": {"season", "day", "date"}}.</li>
/// <li>POST /day/advance: the next day (<method>OcuRush.Engine.Turn.Advance</method>), 200 {"run", "game", "events": [{"id", "kind"}]}.</li>
/// <li>GET /state: the game and the day's scenes (<method>OcuRush.Engine.Turn.State</method>), 200 with the state
/// (<class>OcuRush.Engine.State</class>).</li>
/// <li>POST /scenes/&lt;sceneId&gt;/choice: the choice of the option the JSON body <b>{"option": "&lt;option id&gt;"}</b> names
/// (<method>OcuRush.Engine.Turn.Choose</method>), 202 {"run", "scene", "decision"}.</li>
/// </ul>
/// A body of the choice route that is not a JSON object with a non-empty string <b>option</b> answers 400 <b>bad-request</b> before any
/// engine call. A refusal of the engine answers with the status <method>RefusalStatus</method> gives its code (<b>reset-in-progress</b>,
/// <b>no-game</b>, <b>season-over</b>, <b>day-in-play</b>, <b>game-moved-on</b>, <b>busy</b>, <b>not-ready</b> or <b>choice-made</b>: 409;
/// <b>not-found</b>: 404; <b>no-such-option</b>: 400) and its plain words; any other failure answers 500 with the code
/// <b>server-error</b> and no engine or product text.
Class OcuRush.Api.Game Extends %CSP.REST
{

/// No CSP session: the routes set no cookie.
Parameter UseSession = 0;

Parameter CONTENTTYPE = "application/json";

Parameter CHARSET = "utf-8";

/// The words of every 500 answer.
Parameter SERVERTEXT = "The server could not answer.";

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
  <Route Url="/health" Method="GET" Call="Health"/>
  <Route Url="/game" Method="POST" Call="NewGame"/>
  <Route Url="/day/advance" Method="POST" Call="AdvanceDay"/>
  <Route Url="/state" Method="GET" Call="State"/>
  <Route Url="/scenes/:sceneId/choice" Method="POST" Call="Choose"/>
  <Route Url="/(.*)" Method="GET" Call="NotFound"/>
</Routes>
}

/// GET /health: {"status":"ok","version":"<the release version>"}.
ClassMethod Health() As %Status
{
    Set %response.Status = ..#HTTP200OK
    Write {"status": "ok", "version": (##class(OcuRush.Engine.Config).Version())}.%ToJSON()
    Return $$$OK
}

/// POST /game: starts a new game. 200 with <b>run</b> and <b>game</b>; 409 for a refusal; 500 for any other failure.
ClassMethod NewGame() As %Status
{
    Try {
        Set tSC = ##class(OcuRush.Engine.Turn).NewGame(.tReply)
        Return ..Answer(tSC, tReply, {"run": (tReply.run), "game": (tReply.game)})
    } Catch ex {
        Do ##class(OcuRush.Engine.Turn).Failed("POST /game", ex.AsStatus())
    }
    Return ..Fail(..#HTTP500INTERNALSERVERERROR, "server-error", ..#SERVERTEXT)
}

/// POST /day/advance: moves the game to the next day. 200 with <b>run</b>, <b>game</b> and <b>events</b>; 409 for a refusal; 500
/// for any other failure.
ClassMethod AdvanceDay() As %Status
{
    Try {
        Set tSC = ##class(OcuRush.Engine.Turn).Advance(.tReply)
        Return ..Answer(tSC, tReply, {"run": (tReply.run), "game": (tReply.game), "events": (tReply.events)})
    } Catch ex {
        Do ##class(OcuRush.Engine.Turn).Failed("POST /day/advance", ex.AsStatus())
    }
    Return ..Fail(..#HTTP500INTERNALSERVERERROR, "server-error", ..#SERVERTEXT)
}

/// GET /state: reads the game and the day's scenes. 200 with the state; 409 for a refusal (<b>busy</b> or <b>no-game</b>); 500 for any
/// other failure.
ClassMethod State() As %Status
{
    Try {
        Set tSC = ##class(OcuRush.Engine.Turn).State(.tReply)
        Return ..Answer(tSC, tReply, tReply.state)
    } Catch ex {
        Do ##class(OcuRush.Engine.Turn).Failed("GET /state", ex.AsStatus())
    }
    Return ..Fail(..#HTTP500INTERNALSERVERERROR, "server-error", ..#SERVERTEXT)
}

/// POST /scenes/&lt;sceneId&gt;/choice: chooses an option of a scene. The body is read as JSON; one that does not parse to an object, or
/// has no <b>option</b> that is a non-empty string, answers 400 <b>bad-request</b> before the engine is called. Otherwise 202 with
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
        Set tSC = ##class(OcuRush.Engine.Turn).Choose(sceneId, tOption, .tReply)
        Return ..Answer(tSC, tReply, {"run": (tReply.run), "scene": (tReply.scene), "decision": (tReply.decision)}, ..#HTTP202ACCEPTED)
    } Catch ex {
        Do ##class(OcuRush.Engine.Turn).Failed("POST /scenes/:sceneId/choice", ex.AsStatus())
    }
    Return ..Fail(..#HTTP500INTERNALSERVERERROR, "server-error", ..#SERVERTEXT)
}

/// The HTTP status of the refusal <var>code</var> of a route: 404 for <b>not-found</b>, 400 for <b>bad-request</b> and
/// <b>no-such-option</b>, and 409 for every other code. Pure.
ClassMethod RefusalStatus(code As %String) As %String
{
    Return $Case(code, "not-found": ..#HTTP404NOTFOUND, "bad-request": ..#HTTP400BADREQUEST, "no-such-option": ..#HTTP400BADREQUEST, : ..#HTTP409CONFLICT)
}

/// Answers the status <var>status</var> of a turn: the status <method>RefusalStatus</method> gives with the refusal code and words of
/// <var>reply</var> when it holds a refusal, else 500 <b>server-error</b> with <parameter>SERVERTEXT</parameter> alone when
/// <var>status</var> is an error (no engine or product text), else <var>okStatus</var> (200 when it is "") with <var>body</var>.
ClassMethod Answer(status As %Status, reply As %DynamicObject, body As %DynamicObject, okStatus As %String = "") As %Status [ Private ]
{
    If reply.refusal '= "" Return ..Fail(..RefusalStatus(reply.refusal), reply.refusal, reply.message)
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
/// error body with <var>code</var> (kebab-case) and <var>message</var> (plain words).
ClassMethod Fail(status As %String, code As %String, message As %String) As %Status
{
    Set %response.Status = status
    Set %response.ContentType = ..#CONTENTTYPE
    Write {"error": {"code": (code), "message": (message)}}.%ToJSON()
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
