/// The dispatch class of the test web application that is set up exactly like OcuRush's own
/// (unauthenticated, MatchRoles the player role), so a test can run the gateway's credential read as an
/// unauthenticated request does. Its routes answer as JSON, which never holds the password (but for the echo route, which holds the one that the request signed in with):
/// GET /credential answers <method>OcuRush.Product.Gateway.CredentialReadProbe</method>, and
/// GET /credential/datamodel answers the same probe called through <class>OcuRush.Product.DataModel</class>, a
/// concern class that extends the gateway, GET /rest/datamodel the roles around a <b>Rest</b> call made through it, and GET /engine/game
/// the roles around a new game started through <class>OcuRush.Engine.Turn</class>, which starts a game on the instance, GET /engine/state the
/// roles around a read of the state through the same class, POST /engine/choice/:sceneId/:optionId the roles around a choice made through it,
/// GET /engine/advance the roles around an advance, GET /engine/lots/:itemId the roles around a read of the next lot of an item through the same class, and GET /engine/failed the roles around a failure recorded through
/// <method>OcuRush.Engine.Turn.Failed</method>, and GET /credential/unprivileged
/// <method>OcuRush.Product.Security.UnprivilegedCredentialRead</method>, a read of the credential with no privileged routine, and GET /echo/401,
/// GET /echo/403 and GET /echo/200 an answer with that status whose message echoes the request's credentials (see <method>Echo</method>); only a
/// test of what the gateway does with such a message uses it. This class has no tests of its own.
Class OcuRush.Test.PlayerProbe Extends %CSP.REST
{

/// No CSP session: the route sets no cookie.
Parameter UseSession = 0;

Parameter CONTENTTYPE = "application/json";

Parameter CHARSET = "utf-8";

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
  <Route Url="/credential" Method="GET" Call="Credential"/>
  <Route Url="/credential/datamodel" Method="GET" Call="CredentialViaDataModel"/>
  <Route Url="/rest/datamodel" Method="GET" Call="RestViaDataModel"/>
  <Route Url="/credential/unprivileged" Method="GET" Call="CredentialUnprivileged"/>
  <Route Url="/engine/game" Method="GET" Call="EngineGame"/>
  <Route Url="/engine/advance" Method="GET" Call="EngineAdvance"/>
  <Route Url="/engine/failed" Method="GET" Call="EngineFailed"/>
  <Route Url="/engine/state" Method="GET" Call="EngineState"/>
  <Route Url="/engine/lots/:itemId" Method="GET" Call="EngineLots"/>
  <Route Url="/engine/choice/:sceneId/:optionId" Method="POST" Call="EngineChoice"/>
  <Route Url="/echo/:code" Method="GET" Call="Echo"/>
</Routes>
}

/// GET /echo/:code: answers 403 for the code 403, 200 for the code 200 (with <b>Status</b> <b>Error</b>, as the product refuses a KPI
/// definition) and 401 for any other, with a JSON <b>Message</b> that echoes the request the way a product that reported a failed sign-in
/// badly might: a URL with the login the request signed in with, its <b>Authorization</b> header and a <b>Cookie</b> line, each on its own
/// line, a JSON field <b>password</b> and a form field <b>key</b>, each holding the password. It makes a test show that nothing of the sort
/// reaches an error, a reply's message or the engine log (U-42). The answer goes only to the test that asked; nothing here writes or prints it.
ClassMethod Echo(code As %String) As %Status
{
    Set tAuth = %request.GetCgiEnv("HTTP_AUTHORIZATION"), tUser = "", tPassword = ""
    If $ZConvert($Piece(tAuth, " ", 1), "L") = "basic" {
        Set tPair = $System.Encryption.Base64Decode($Piece(tAuth, " ", 2))
        Set tUser = $Piece(tPair, ":", 1), tPassword = $Piece(tPair, ":", 2, *)
    }
    Set %response.Status = $Select(code = 403: ..#HTTP403FORBIDDEN, code = 200: ..#HTTP200OK, 1: ..#HTTP401UNAUTHORIZED)
    Set tLF = $Char(10)
    Set tMessage = "Refused. Retry at http://" _ tUser _ ":" _ tPassword _ "@127.0.0.1/x" _ tLF _ "Authorization: " _ tAuth _ tLF _ "Cookie: sid=" _ tPassword _ tLF _ "Body {""password"":""" _ tPassword _ """} and key=" _ tPassword _ " end."
    Write {"Status": "Error", "Message": (tMessage)}.%ToJSON()
    Return $$$OK
}

/// GET /credential: the gateway's credential-read probe as JSON.
ClassMethod Credential() As %Status
{
    Set %response.Status = ..#HTTP200OK
    Write ##class(OcuRush.Product.Gateway).CredentialReadProbe().%ToJSON()
    Return $$$OK
}

/// GET /credential/datamodel: the credential-read probe reached through a concern class that extends the gateway.
ClassMethod CredentialViaDataModel() As %Status
{
    Set %response.Status = ..#HTTP200OK
    Write ##class(OcuRush.Product.DataModel).CredentialReadProbe().%ToJSON()
    Return $$$OK
}

/// GET /credential/unprivileged: a read of the credential with no role added, as JSON with <b>read</b>, <b>error</b>, <b>rolesBefore</b>
/// and <b>rolesAfter</b> (the request's roles around the read). Never holds the password.
ClassMethod CredentialUnprivileged() As %Status
{
    Set %response.Status = ..#HTTP200OK
    Set tBefore = $ROLES
    Set tAnswer = ##class(OcuRush.Product.Security).UnprivilegedCredentialRead()
    Do tAnswer.%Set("rolesBefore", tBefore)
    Do tAnswer.%Set("rolesAfter", $ROLES)
    Write tAnswer.%ToJSON()
    Return $$$OK
}

/// GET /engine/game: starts a new game through <method>OcuRush.Engine.Turn.NewGame</method> as JSON with <b>ok</b>, <b>refusal</b>
/// (the reply's), <b>rolesBefore</b> and <b>rolesAfter</b> (the request's roles around the call), <b>canWriteAfter</b> (1 when the request can
/// write the product's database after the call) and <b>credentialAfter</b> (1 when it can read the credential database after the call).
ClassMethod EngineGame() As %Status
{
    Set %response.Status = ..#HTTP200OK
    Write ..EngineCall("NewGame").%ToJSON()
    Return $$$OK
}

/// GET /engine/advance: moves the game to the next day through <method>OcuRush.Engine.Turn.Advance</method> as the JSON of
/// <method>EngineGame</method> and <b>day</b>, the game's day after the call ("" when there is no game row).
ClassMethod EngineAdvance() As %Status
{
    Set %response.Status = ..#HTTP200OK
    Set tAnswer = ..EngineCall("Advance", .tReply)
    Do tAnswer.%Set("day", $Select($IsObject(tReply.game): tReply.game.day, 1: ""))
    Write tAnswer.%ToJSON()
    Return $$$OK
}

/// GET /engine/failed: records a failure of the route <b>GET /engine/failed</b> through <method>OcuRush.Engine.Turn.Failed</method> as the
/// JSON of <method>EngineGame</method>.
ClassMethod EngineFailed() As %Status
{
    Set %response.Status = ..#HTTP200OK
    Write ..EngineCall("Failed", .tReply, "GET /engine/failed", $$$ERROR($$$GeneralError, "The probe failed on purpose.")).%ToJSON()
    Return $$$OK
}

/// GET /engine/state: reads the state through <method>OcuRush.Engine.Turn.State</method> as the JSON of <method>EngineGame</method> and
/// <b>phase</b>, the state's phase ("" when the call gave no state).
ClassMethod EngineState() As %Status
{
    Set %response.Status = ..#HTTP200OK
    Set tAnswer = ..EngineCall("State", .tReply)
    Do tAnswer.%Set("phase", $Select($IsObject(tReply.state): tReply.state.game.phase, 1: ""))
    Write tAnswer.%ToJSON()
    Return $$$OK
}

/// GET /engine/lots/:itemId: reads the next lot of the part <var>itemId</var> through <method>OcuRush.Engine.Turn.NextLot</method> (default
/// <b>asOf</b> and <b>minDays</b>) as the JSON of <method>EngineGame</method> and <b>uid</b>, the uid of the lot the answer names ("" when the call gave no lot).
ClassMethod EngineLots(itemId As %String) As %Status
{
    Set %response.Status = ..#HTTP200OK
    Set tAnswer = ..EngineCall("NextLot", .tReply, itemId, "", "")
    Do tAnswer.%Set("uid", $Select($IsObject(tReply.nextLot): tReply.nextLot.lot.uid, 1: ""))
    Write tAnswer.%ToJSON()
    Return $$$OK
}

/// POST /engine/choice/:sceneId/:optionId: chooses the option <var>optionId</var> of the scene <var>sceneId</var> through
/// <method>OcuRush.Engine.Turn.Choose</method> as the JSON of <method>EngineGame</method> and <b>decision</b> (the reply's, "" for a
/// refusal).
ClassMethod EngineChoice(sceneId As %String, optionId As %String) As %Status
{
    Set %response.Status = ..#HTTP200OK
    Set tAnswer = ..EngineCall("Choose", .tReply, sceneId, optionId)
    Do tAnswer.%Set("decision", $Select($IsObject(tReply.decision): tReply.decision, 1: ""))
    Write tAnswer.%ToJSON()
    Return $$$OK
}

/// Calls the method <var>method</var> of <class>OcuRush.Engine.Turn</class> with <var>args</var> (the method's arguments before its reply,
/// each given as is) and returns the JSON of <method>EngineGame</method>; <var>reply</var> returns the call's reply.
ClassMethod EngineCall(method As %String, Output reply As %DynamicObject, args... As %String) As %DynamicObject [ Private ]
{
    Set tBefore = $ROLES
    Set tSC = $Case($Get(args, 0), 3: $ClassMethod("OcuRush.Engine.Turn", method, args(1), args(2), args(3), .reply), 2: $ClassMethod("OcuRush.Engine.Turn", method, args(1), args(2), .reply), : $ClassMethod("OcuRush.Engine.Turn", method, .reply))
    Return {"ok": ($$$ISOK(tSC)), "refusal": (reply.refusal), "rolesBefore": (tBefore), "rolesAfter": ($ROLES), "canWriteAfter": (''$System.Security.Check($Piece(##class(OcuRush.Product.Security).#ENGINERESOURCES, ":", 1), "WRITE")), "credentialAfter": (''$System.Security.Check($Piece(##class(OcuRush.Product.Gateway).#CREDENTIALRESOURCES, ":", 1), "READ"))}
}

/// GET /rest/datamodel: a <b>Rest</b> call to the product's list of objects made through a concern class that
/// extends the gateway, as JSON with <b>ok</b>, <b>status</b> (the status text, "" when OK), <b>rolesBefore</b> and
/// <b>rolesAfter</b>.
ClassMethod RestViaDataModel() As %Status
{
    Set %response.Status = ..#HTTP200OK
    Set tBefore = $ROLES
    Set tSC = ##class(OcuRush.Product.DataModel).Rest("GET", ##class(OcuRush.Product.DataModel).#MODELPATH _ "objects", , .tReply)
    Write {"ok": ($$$ISOK(tSC)), "status": ($Select($$$ISOK(tSC): "", 1: $System.Status.GetOneStatusText(tSC))), "rolesBefore": (tBefore), "rolesAfter": ($ROLES)}.%ToJSON()
    Return $$$OK
}

}
