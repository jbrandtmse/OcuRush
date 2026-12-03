/// OcuRush's JSON routes, served at /ocurush/api: unauthenticated, no session, no cookie.
/// Every answer is JSON with camelCase keys; an error is
/// {"error":{"code":"<kebab-code>","message":"<plain words>"}} with the matching status.
Class OcuRush.Api.Game Extends %CSP.REST
{

/// No CSP session: the routes set no cookie.
Parameter UseSession = 0;

Parameter CONTENTTYPE = "application/json";

Parameter CHARSET = "utf-8";

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
  <Route Url="/health" Method="GET" Call="Health"/>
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
    Set tMessage = $Case(tCode, "bad-request": "The request could not be understood.", "unauthorized": "This route needs a sign-in.", "forbidden": "This is not allowed.", "not-found": "There is no such route.", "method-not-allowed": "This route does not take that method.", "not-acceptable": "This route cannot answer in that format.", "unsupported-media-type": "This route does not take that kind of content.", : "The server could not answer.")
    Return ..Fail(pHttpStatus, tCode, tMessage)
}

}
