/// Pins the game's routes (<class>OcuRush.Api.Game</class>, AD-9, AD-13) with real HTTP on an installed instance whose active
/// season is <b>fixture-3day</b>: each request goes to the instance's web server with no credentials, as a player's page sends it, to
/// <b>/ocurush/api</b>, so <class>OcuRush.Api.Game</class> consumes <class>OcuRush.Engine.Turn</class>, which consumes
/// <method>OcuRush.Engine.Reset.NewGame</method> and <method>OcuRush.Engine.Advance.Advance</method> on the real instance. The tests show a new game
/// after a day (the next run, day 0, the starting fingerprint), an advance (day 1, the day's event, its issue in the product, the call
/// log rows of its REST calls with run and day, within 2 seconds), the refusal of a day in play, the recovery of a stopped
/// reset by a new game, the answer <b>busy</b> while another process holds the turn (with the roles of a request refused busy left as
/// they were), the engine role that a request holds for
/// its one call only, the plain server error for an unexpected failure, the plain 404 and 405 answers (the choice route's among them), the
/// reading of no body and the setting of no cookie by the new-game and advance routes (the choice route is pinned by
/// <class>OcuRush.Test.Choice</class>), and the words of the other refusals of an advance, and the scene of a day brought to the workflow through the routes and cleared by a new game, and the request in a queue that a new game aborts, a retried advance that finishes the day left raising and plays no other, and the engine
/// log's row cap under a burst of failing requests. Each test starts from a reset game, stops the holder job
/// it may have started and deletes the probe application it may have made. It resets and starts games, so it runs only on a throwaway
/// stack.
Class OcuRush.Test.Routes Extends OcuRush.Test.ApiCase
{

/// The words of the refusal <b>day-in-play</b>.
Parameter DAYINPLAY = "{""error"":{""code"":""day-in-play"",""message"":""Today's scenes are not settled yet, so the day cannot advance.""}}";

/// The answer to an unexpected failure.
Parameter SERVERERROR = "{""error"":{""code"":""server-error"",""message"":""The server could not answer.""}}";

/// The number of call log rows of the run <var>run</var> and the day <var>day</var> whose path starts <var>prefix</var>.
ClassMethod CallsOf(prefix As %String, run As %Integer, day As %Integer) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Path %STARTSWITH ? AND Run = ? AND Day = ?", prefix, run, day)
    Do tRS.%Next()
    Return +tRS.%GetData(1)
}

/// <b>POST /game</b> after a day was advanced: 200 with the next run and the game at day 0 of the season on its day-zero date; the game
/// row is <b>ready</b> and the fingerprint is the starting one.
Method TestNewGameRouteStartsTheNextRun()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertEquals(..Post("/day/advance", .tDay), 200, "a day is advanced first")
    Do $$$AssertEquals(tDay.game.day, 1, "the game is at day 1")
    Set tStatus = ..Post("/game", .tBody, .tMs)
    Do $$$AssertEquals(tStatus, 200, "the new game is answered 200")
    Do $$$AssertEquals(tBody.run, tRun + 1, "with the next run")
    Do $$$AssertEquals(tBody.game.%ToJSON(), "{""season"":""" _ ..#SEASON _ """,""day"":0,""date"":""2026-12-11""}", "and the game at day 0 of the season, on its day-zero date")
    Do $$$AssertEquals(tBody.%Size(), 2, "the answer holds the run and the game only")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "the run is one higher")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Status _ "|" _ tGame.Day _ "|" _ tGame.Date, "ready|0|2026-12-11", "the game row is ready at day 0")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tFingerprint), "the fingerprint is read")
    Do $$$AssertEquals(tFingerprint.%ToJSON(), ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON(), "and it is the starting one")
    Do $$$AssertEquals(..Unclean(), "", "the start is clean")
}

/// <b>POST /day/advance</b> from a new game: 200 with day 1, its date and the day's two events; the product holds the issue of the
/// expiry event; the request wrote the call log rows of its REST calls with its run and day; and it took 2 seconds at most.
Method TestAdvanceRouteRaisesTheDaysIssue()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tStatus = ..Post("/day/advance", .tBody, .tMs)
    Do $$$AssertEquals(tStatus, 200, "the advance is answered 200")
    Do $$$AssertTrue($IsObject(tBody), "the answer is JSON that parses")
    Do $$$AssertEquals(tBody.run, tRun, "it holds the run")
    Do $$$AssertEquals(tBody.game.%ToJSON(), "{""season"":""" _ ..#SEASON _ """,""day"":1,""date"":""2026-12-14""}", "and the game at day 1")
    Set tUid = "OCR-" _ tRun _ "-D1-expiry-1"
    Do $$$AssertEquals(tBody.events.%ToJSON(), "[{""id"":""" _ tUid _ """,""kind"":""expiry""},{""id"":""OCR-" _ tRun _ "-D1-humidity-1"",""kind"":""humidity""}]", "and the day's two events, the expiry event and the humidity event")
    Do $$$AssertTrue(tMs <= 2000, "within 2 seconds: " _ tMs _ " ms")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("issues", .tIssues, 1000, , {"impactedObjectId": (tUid)}), "the issues of the event are read")
    Do $$$AssertEquals(tIssues.%Size(), 1, "the product holds one issue for the event")
    For tApi = "supplyshipments", "demandplans", "billofmaterials", "productinventories", "issues" {
        Do $$$AssertTrue(..CallsOf(..#DATAPATH _ tApi, tRun, 1) > 0, "the request wrote call log rows of " _ tApi _ " with its run and day")
    }
    Do $$$AssertTrue(..CallsOf("/api/SC/scbi/v1/kpiissues", tRun, 1) > 0, "and of kpiissues")
}

/// A second <b>POST /day/advance</b> at once: 409 with exactly the refusal <b>day-in-play</b> and its words, which is not logged.
Method TestAdvanceRouteRefusesADayInPlay()
{
    Do $$$AssertEquals(..Post("/day/advance", .tFirst), 200, "the first advance is answered 200")
    Set tState = ..State()
    Set tStatus = ..Post("/day/advance", .tBody)
    Do $$$AssertEquals(tStatus, 409, "the second advance is answered 409")
    Do $$$AssertEquals($Select($IsObject(tBody): tBody.%ToJSON(), 1: tBody), ..#DAYINPLAY, "with the refusal day-in-play and its words")
    Do $$$AssertEquals(..State(), tState, "and changes nothing")
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Turn).Advance(.tReply), "the same refusal through the engine's entry")
    Do $$$AssertEquals(tReply.refusal, "day-in-play", "is the refusal day-in-play")
    Do $$$AssertEquals(##class(OcuRush.Engine.TurnLock).Held(), 0, "and the turn is given back")
    Do $$$AssertEquals(..TurnLogRows().%Size(), 0, "a refusal the player is answered is not logged")
}

/// While a reset that stopped leaves the game <b>resetting</b>, <b>POST /day/advance</b> is refused <b>reset-in-progress</b> and
/// <b>POST /game</b> starts a new game, which leaves the game <b>ready</b> at day 0 (DW-58).
Method TestNewGameRouteRecoversAStoppedReset()
{
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.ResetDouble).Reset(), "a reset stops at the double's failing step")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 1, "the game is left resetting")
    Set tState = ..State()
    Set tStatus = ..Post("/day/advance", .tBody)
    Do $$$AssertEquals(tStatus, 409, "the advance is refused with 409")
    Do $$$AssertEquals($Select($IsObject(tBody): tBody.%ToJSON(), 1: tBody), "{""error"":{""code"":""reset-in-progress"",""message"":""The game is being reset; try again when the reset has finished.""}}", "with reset-in-progress and its words")
    Do $$$AssertEquals(..State(), tState, "and changes nothing")
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Turn).Advance(.tReply), "the same refusal through the engine's entry")
    Do $$$AssertEquals(tReply.refusal, "reset-in-progress", "is the refusal reset-in-progress")
    Do $$$AssertEquals(##class(OcuRush.Engine.TurnLock).Held(), 0, "and the turn is given back")
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tStatus = ..Post("/game", .tBody)
    Do $$$AssertEquals(tStatus, 200, "a new game is answered 200")
    Do $$$AssertEquals(tBody.run, tRun + 1, "with the next run")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 0, "the reset is no longer in progress")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Status _ "|" _ tGame.Day, "ready|0", "the game is ready at day 0")
    Do $$$AssertEquals(..Unclean(), "", "and the start is clean")
}

/// While another process holds the turn, each route that takes the turn is refused <b>busy</b> after about 5 seconds and changes nothing, the public read
/// <b>GET /lots/next/PART010</b> takes no turn and is answered 200 in under 4.5 seconds (it did not wait for the lock), and a request
/// under an application set up like <b>/ocurush/api</b> that is refused <b>busy</b> has the same roles after the call as before it and
/// cannot write the product's database (AD-13, the refusal path); no <b>busy</b> refusal is logged, and a failure recorded through
/// <method>OcuRush.Engine.Turn.Failed</method> while the turn is held takes no turn, is not refused and is the one row of the engine's
/// routes; once the holder lets go, <b>POST /game</b> is answered 200 (DW-69).
Method TestRoutesWaitTheirTurn()
{
    Do $$$AssertStatusOK(##class(OcuRush.Test.WorldLock).StartHolder("OcuRush.Engine.TurnLock"), "another process holds the turn")
    If $Get(^OcuRush.Test.WorldLock) '= "held" Return
    Set tState = ..State()
    Set tBusy = "{""error"":{""code"":""busy"",""message"":""Another change to the game is still running; try again in a moment.""}}"
    For tPath = "/day/advance", "/game" {
        Set tStatus = ..Post(tPath, .tBody, .tMs)
        Do $$$AssertEquals(tStatus, 409, "POST " _ tPath _ " is answered 409")
        Do $$$AssertEquals($Select($IsObject(tBody): tBody.%ToJSON(), 1: tBody), tBusy, "with busy and its words")
        Do $$$AssertTrue((tMs >= 4500) && (tMs < 10000), "after about 5 seconds: " _ tMs _ " ms")
        Do $$$AssertEquals(..State(), tState, "and the run and the game are unchanged")
    }
    Set tStatus = ..Get("/lots/next/PART010", .tBody, .tMs)
    Do $$$AssertEquals(tStatus, 200, "GET /lots/next/PART010 is answered 200 while the turn is held")
    Do $$$AssertTrue($IsObject(tBody) && ($Select($IsObject(tBody.%Get("lot")): tBody.lot.productId, 1: "") = "PART010"), "with the lot of the item")
    Do $$$AssertTrue(tMs < 4500, "without waiting for the turn: " _ tMs _ " ms")
    Do $$$AssertEquals(..State(), tState, "and the run and the game are unchanged")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged), "the probe application is made like /ocurush/api")
    Do $$$AssertEquals(..Request("GET", ..#PROBEAPP _ "/engine/game", .tAnswer), 200, "the probe is answered 200")
    Do $$$AssertTrue($IsObject(tAnswer) && (tAnswer.refusal = "busy"), "a new game under the request is refused busy: " _ $Select($IsObject(tAnswer): tAnswer.%ToJSON(), 1: ""))
    If $IsObject(tAnswer) {
        Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "the refused request's roles after the call are the roles before: " _ tAnswer.rolesAfter)
        Do $$$AssertEquals(tAnswer.canWriteAfter, 0, "and it cannot write the product's database after the call")
    }
    Do $$$AssertEquals(..State(), tState, "and the refused new game changed nothing")
    Do $$$AssertEquals(..TurnLogRows().%Size(), 0, "no busy refusal was logged")
    Do $$$AssertEquals(..Request("GET", ..#PROBEAPP _ "/engine/failed", .tFailed), 200, "a failure recorded while the turn is held is answered 200")
    Do $$$AssertTrue($IsObject(tFailed) && tFailed.ok && (tFailed.refusal = ""), "it takes no turn, so it is not refused busy: " _ $Select($IsObject(tFailed): tFailed.%ToJSON(), 1: ""))
    Set tRows = ..TurnLogRows()
    Do $$$AssertEquals(tRows.%Size() _ "|" _ $Select(tRows.%Size(): tRows.%Get(0).source, 1: ""), "1|OcuRush.Engine.Turn:failed", "and its failure is the one row of the engine's routes")
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Set tStatus = ..Post("/game", .tBody)
    Do $$$AssertEquals(tStatus, 200, "once the holder let go, a new game is answered 200")
}

/// A request under an application set up like <b>/ocurush/api</b> starts a game through <class>OcuRush.Engine.Turn</class>: it
/// holds the player role and not the engine role before, its roles are the same after, it can neither write the product's database
/// nor read the credential database after, and the player role still holds exactly <b>%DB_SC:R</b> (AD-13).
Method TestARouteWritesThroughTheEngineForThatCallOnly()
{
    Set tSC = ##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged)
    Do $$$AssertStatusOK(tSC, "the probe application is made like /ocurush/api")
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tStatus = ..Request("GET", ..#PROBEAPP _ "/engine/game", .tAnswer)
    Do $$$AssertEquals(tStatus, 200, "the probe is answered 200")
    Do $$$AssertTrue($IsObject(tAnswer) && tAnswer.ok, "the new game was started under the request: " _ $Select($IsObject(tAnswer): tAnswer.%ToJSON(), 1: ""))
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "the run is one higher")
    Do $$$AssertTrue((","_tAnswer.rolesBefore_",") [ ",OcuRushPlayer,", "the request held the player role: " _ tAnswer.rolesBefore)
    Do $$$AssertNotTrue((","_tAnswer.rolesBefore_",") [ (","_##class(OcuRush.Product.Security).#ENGINEROLE_","), "and not the engine role: " _ tAnswer.rolesBefore)
    Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "its roles after the call are the roles before")
    Do $$$AssertEquals(tAnswer.canWriteAfter, 0, "it cannot write the product's database after the call")
    Do $$$AssertEquals(tAnswer.credentialAfter, 0, "it cannot read the credential database after the call")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).RoleResources(##class(OcuRush.Product.Security).#PLAYERROLE), "%DB_SC:R", "the player role still holds exactly %DB_SC:R")
}

/// With no active season <b>POST /game</b> fails inside the engine: 500 with the code <b>server-error</b> and the plain words, and none of
/// the engine's text; the failure is one row of the engine log from the new game's action, and no other row of the engine's routes.
Method TestAnUnexpectedErrorIsAPlainServerError()
{
    Kill ^OcuRush.Season
    Set tStatus = ..Post("/game", .tBody)
    Do $$$AssertEquals(tStatus, 500, "the answer is 500")
    Do $$$AssertEquals($Select($IsObject(tBody): tBody.%ToJSON(), 1: tBody), ..#SERVERERROR, "with the code server-error and the plain words only")
    Set tRows = ..LogRows("OcuRush.Engine.Turn:newgame")
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log gained one row from the new game's action: " _ ..RowCodes(..LogRows()))
    Set tRow = tRows.%Get(0)
    Do $$$AssertEquals(tRow.kind _ "|" _ tRow.code, "failure|server-error", "it is a failure with the code server-error")
    Do $$$AssertTrue((tRow.text '= "") && ($Extract(tRow.text, 1, 7) '= "ERROR #"), "it holds the engine's error text without a prefix")
    Do $$$AssertEquals(tRow.run, ##class(OcuRush.Engine.Reset).Run(), "and the run")
    Do $$$AssertEquals(tRow.day, 0, "and the game row's day, 0 on a new game")
    Do $$$AssertEquals(..TurnLogRows().%Size(), 1, "and it is the one row of the engine's routes: the 500 is logged once")
    Do ..AssertLogHoldsNoPassword("the failure: ")
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Turn).NewGame(.tReply), "the same failure through the engine's entry")
    Do $$$AssertEquals(tReply.refusal, "", "is no refusal")
    Do $$$AssertEquals(##class(OcuRush.Engine.TurnLock).Held(), 0, "and the turn is given back")
    Set tRows = ..LogRows("OcuRush.Engine.Turn:newgame")
    Do $$$AssertEquals(tRows.%Size() _ "|" _ (tRows.%Get(1).text = tRow.text), "2|1", "and is logged with the same text")
}

/// Each error path that carries gateway or REST text leaves the engine log with no trace of the service password (AD-13, U-9, the lead's ruling
/// U-42), over the real product and the test probe application: a failed sign-in (the service user with a wrong password, answered 401 by the
/// product, which echoes nothing: a smoke case, as the product's 404 is), a 401 and a 403 whose bodies echo the request (a URL with its login,
/// its <b>Authorization</b> header, a <b>Cookie</b> line, a JSON <b>password</b> and a form <b>key</b>, all holding the real password), a 401
/// that echoes a wrong password the request signed in with (a stand-in, so the test may name it), the product's own 404, a transport failure,
/// and a 200 with <b>Status</b> <b>Error</b> whose message echoes the request, as the product refuses a KPI definition. Each error is
/// recorded through <method>OcuRush.Engine.Turn.Failed</method>, as a route does. The gateway's errors, and the message of the 200, hold neither
/// the password the request signed in with nor the header value nor the login (and the echo is shown to carry them when the gateway does not
/// scrub: an unscrubbed 401, 403 and 200 hold the password, the control), and the log writer, given those unscrubbed texts as <b>Text</b>
/// and as <b>Subject</b>, keeps them out of the rows. The password is read only through
/// <method>OcuRush.Product.Gateway.SecretIn</method>, in this process, and no assertion holds a text. The one failed sign-in is the only
/// one: the product counts them, and a good call after it clears the count; a wrong password sent to the unauthenticated probe application
/// is not a sign-in.
Method TestNoErrorPathPutsThePasswordInTheEngineLog()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged), "the probe application is made like /ocurush/api")
    Set tEcho = ..#PROBEAPP _ "/echo/", tDoubles = "OcuRush.Test.GatewayProbe"
    Set tGateway = "OcuRush.Product.Gateway"
    Set tMissing = "/api/SC/scdata/v1/issues/OCR-3-0-NOSUCHISSUE", tWrong = ##class(OcuRush.Test.GatewayProbeDouble).#WRONGPASSWORD
    Set tCases = $ListBuild($ListBuild(tDoubles _ "WrongDouble", "/api/SC/scmodel/v1/objects", 401, 1, "a failed sign-in"), $ListBuild(tDoubles _ "Double", tEcho _ "401", 401, 1, "a 401 that echoes the request"), $ListBuild(tDoubles _ "Double", tEcho _ "403", 403, 1, "a 403 that echoes the request"), $ListBuild(tDoubles _ "WrongDouble", tEcho _ "401", 401, 1, "a 401 that echoes a wrong password"), $ListBuild(tGateway, tMissing, 404, 1, "the product's 404"), $ListBuild(tDoubles _ "RawDouble", tEcho _ "401", 401, 0, "an unscrubbed 401"), $ListBuild(tDoubles _ "RawDouble", tEcho _ "403", 403, 0, "an unscrubbed 403"))
    Set tRecorded = 0
    For i = 1:1:$ListLength(tCases) {
        Set tCase = $List(tCases, i), tClass = $List(tCase, 1), tPath = $List(tCase, 2), tWhat = $List(tCase, 5)
        Set tSC = $ClassMethod(tClass, "Rest", "GET", tPath, "", .tReply, "", .tHttp)
        Do $$$AssertStatusNotOK(tSC, tWhat _ " is an error")
        Do $$$AssertEquals(tHttp, $List(tCase, 3), tWhat _ " is answered with its HTTP status")
        Set tText = ##class(OcuRush.Engine.Log).StatusText(tSC)
        Set tFound = $ClassMethod(tGateway, "SecretIn", tText)
        If $List(tCase, 4) {
            Do $$$AssertEquals(tFound, 0, tWhat _ ": the error the gateway returns holds no password")
            Do $$$AssertEquals(tText [ "Authorization: Basic", 0, tWhat _ ": and no Authorization header value")
            Do $$$AssertEquals(tText [ tWrong, 0, tWhat _ ": and not the wrong password a request signed in with")
        } Else {
            Do $$$AssertEquals(tFound, 1, tWhat _ ": the echo carries the password into the text the gateway did not scrub (the control)")
        }
        If tPath [ "/echo/" {
            If $List(tCase, 4) {
                Do $$$AssertTrue((tText [ "Authorization: (withheld)") && (tText [ "http://127.0.0.1/x") && (tText [ "(the service password, withheld)"), tWhat _ ": the gateway replaced the header value, the login and the password")
            } Else {
                Do $$$AssertTrue((tText [ "Authorization: Basic") && (tText [ "@127.0.0.1/x"), tWhat _ ": the unscrubbed text holds the header value and the login")
            }
        }
        Set tRoute = $Select($List(tCase, 4): "GET " _ $Piece(tPath, "?", 1), 1: tText)
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Turn).Failed(tRoute, tSC), tWhat _ " is recorded as a failed route")
        Set tRecorded = tRecorded + 1
    }
    Set tSC = ##class(OcuRush.Test.GatewaySecretDouble).Rest("GET", "/api/SC/scdata/v1/issues/" _ ##class(OcuRush.Test.GatewaySecretDouble).#PASSWORD, "", .tReply, "", .tHttp)
    Do $$$AssertEquals(tHttp, 0, "a transport failure has no HTTP status")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).StatusText(tSC) [ ##class(OcuRush.Test.GatewaySecretDouble).#PASSWORD, 0, "and its error holds the password it signed in with no more")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Turn).Failed("GET /api/SC/scdata/v1/issues", tSC), "a transport failure is recorded as a failed route")
    Set tRecorded = tRecorded + 1
    For tClass = tDoubles _ "RawDouble", tDoubles _ "Double" {
        Set tSC = $ClassMethod(tClass, "Rest", "GET", tEcho _ "200", "", .tReply, "", .tHttp)
        Do $$$AssertTrue($$$ISOK(tSC) && (tHttp = 200), "a 200 that refuses is not an error of the gateway: " _ tClass)
        Set tMessage = $Select($IsObject(tReply): tReply.%Get("Message"), 1: "")
        Do $$$AssertEquals($ClassMethod(tGateway, "SecretIn", tMessage) _ "|" _ (tMessage [ "Authorization: Basic"), $Select(tClass [ "Raw": "1|1", 1: "0|0"), "the message of the 200 holds the password and the header value only when the gateway does not scrub (the control): " _ tClass)
    }
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Turn).Failed("GET /api/SC/scbi/v1/kpi/definitions", $$$ERROR($$$GeneralError, "The product did not accept the KPI definition OcuRushProbe: " _ tMessage)), "a refusal built from the scrubbed message of the 200 is recorded as a failed route")
    Set tRecorded = tRecorded + 1
    Set tRows = ..LogRows("OcuRush.Engine.Turn:failed")
    Do $$$AssertEquals(tRows.%Size(), tRecorded, "the engine log gained one row for each of the " _ tRecorded _ " errors")
    Do ..AssertLogHoldsNoPassword("every error path: ")
    Set tIter = tRows.%GetIterator(), tClean = 1
    While tIter.%GetNext(, .tRow) {
        If (tRow.text [ "Authorization: Basic") || (tRow.subject [ "Authorization: Basic") || (tRow.text [ "@127.0.0.1") || (tRow.subject [ "@127.0.0.1") || (tRow.text [ tWrong) || (tRow.subject [ tWrong) Set tClean = 0
    }
    Do $$$AssertTrue(tClean, "no row holds an Authorization header value, a URL login or the wrong password, in its text or its subject")
}

/// A failure that a route reports outside the engine's own calls is recorded through <method>OcuRush.Engine.Turn.Failed</method>, over real
/// HTTP under an application set up like <b>/ocurush/api</b>: one <b>failure</b> row from <b>OcuRush.Engine.Turn:failed</b> with the route
/// as its subject and the status text without a prefix; the request's roles after the call are the roles before, and it cannot write the
/// product's database after it (AD-13). The call takes no turn and changes no game.
Method TestAFailedRouteIsLoggedForThatCallOnly()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged), "the probe application is made like /ocurush/api")
    Set tState = ..State()
    Set tStatus = ..Request("GET", ..#PROBEAPP _ "/engine/failed", .tAnswer)
    Do $$$AssertEquals(tStatus, 200, "the probe is answered 200")
    Do $$$AssertTrue($IsObject(tAnswer) && tAnswer.ok && (tAnswer.refusal = ""), "the failure was recorded under the request: " _ $Select($IsObject(tAnswer): tAnswer.%ToJSON(), 1: ""))
    Set tRows = ..TurnLogRows()
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log gained one row from the engine's routes: " _ ..RowCodes(tRows))
    Set tRow = tRows.%Get(0)
    Do $$$AssertEquals(tRow.kind _ "|" _ tRow.code _ "|" _ tRow.source _ "|" _ tRow.subject, "failure|server-error|OcuRush.Engine.Turn:failed|GET /engine/failed", "it is a failure from Turn:failed with the route as its subject")
    Do $$$AssertEquals(tRow.text, "The probe failed on purpose.", "with the status text and no prefix")
    Do $$$AssertEquals(tRow.run, ##class(OcuRush.Engine.Reset).Run(), "and the run")
    Do $$$AssertEquals(tRow.day, ##class(OcuRush.Store.Game).Current().Day, "and the game row's day")
    Do ..AssertLogHoldsNoPassword("the failed route: ")
    Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "the request's roles after the call are the roles before: " _ tAnswer.rolesAfter)
    Do $$$AssertEquals(tAnswer.canWriteAfter, 0, "it cannot write the product's database after the call")
    Do $$$AssertEquals(tAnswer.credentialAfter, 0, "it cannot read the credential database after the call")
    Do $$$AssertEquals(..State(), tState, "and the game is unchanged")
    Do $$$AssertEquals(..TurnFree(), 1, "and no turn is held")
}

/// The engine log rows after the mark whose source is a method of <class>OcuRush.Engine.Turn</class>, so that a host that stops late
/// and logs a refusal of its own is not counted. Same shape as <method>OcuRush.Test.GameCase.LogRows</method>.
Method TurnLogRows() As %DynamicArray
{
    Set tRows = []
    Set tIter = ..LogRows().%GetIterator()
    While tIter.%GetNext(, .tRow) {
        If $Extract(tRow.source, 1, $Length("OcuRush.Engine.Turn")) = "OcuRush.Engine.Turn" Do tRows.%Push(tRow)
    }
    Return tRows
}

/// The <b>Catch</b> block of each of <class>OcuRush.Api.Game</class>'s seven engine routes (the lots route and the two seat routes among them) records its failure, over real HTTP under an
/// application set up like <b>/ocurush/api</b> whose dispatch class (<class>OcuRush.Test.FailingGame</class>) runs the real routes but
/// throws when it answers: each answer is the plain <b>server-error</b> body, and the engine log gains one <b>failure</b> row from
/// <b>OcuRush.Engine.Turn:failed</b> whose subject is the route (method and path pattern), naming the run. Only the rows of that source
/// are counted.
Method TestAThrowingRouteIsLoggedWithItsRoute()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.FailingGame", .tChanged), "the application is made like /ocurush/api, with the failing dispatch class")
    Set tRoutes = $ListBuild("GET /state", "POST /scenes/:sceneId/choice", "POST /game", "POST /day/advance", "GET /lots/next/:itemId", "POST /seat", "DELETE /seat")
    Set tLocations = $ListBuild("/state", "/scenes/none/choice", "/game", "/day/advance", "/lots/next/PART010", "/seat", "/seat")
    Set tVerbs = $ListBuild("GET", "POST", "POST", "POST", "GET", "POST", "DELETE")
    For i = 1:1:$ListLength(tRoutes) {
        Set tRoute = $List(tRoutes, i)
        Set tEntity = $Select(tRoute [ "choice": "{""option"":""x""}", 1: "")
        Set tStatus = ..Request($List(tVerbs, i), ..#PROBEAPP _ $List(tLocations, i), .tBody, tEntity, , 60)
        Do $$$AssertEquals(tStatus, 500, tRoute _ " is answered 500")
        Do $$$AssertEquals($Select($IsObject(tBody): tBody.%ToJSON(), 1: tBody), ..#SERVERERROR, tRoute _ " answers the plain server-error body")
        Set tRows = ..LogRows("OcuRush.Engine.Turn:failed")
        Do $$$AssertEquals(tRows.%Size(), i, "the log holds " _ i _ " failed row(s) after " _ tRoute _ ": " _ ..RowCodes(tRows))
        Set tRow = tRows.%Get(i - 1)
        Do $$$AssertEquals(tRow.kind _ "|" _ tRow.code _ "|" _ tRow.subject, "failure|server-error|" _ tRoute, tRoute _ " logged a failure with its route as the subject")
        Do $$$AssertTrue(tRow.text [ "failed on purpose", "with the status text")
    }
}

/// A status of 500 the framework reports (<b>GET /boom</b> of <class>OcuRush.Test.FailingGame</class> returns an error status) is recorded
/// through <class>OcuRush.Api.Game</class>'s <method>ReportHttpStatusCode</method>: the answer is the plain <b>server-error</b> body, and
/// the engine log gains one <b>failure</b> row from <b>OcuRush.Engine.Turn:failed</b> whose subject is the method and the path.
Method TestAFrameworkReported500IsLoggedWithItsRoute()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.FailingGame", .tChanged), "the application is made like /ocurush/api, with the failing dispatch class")
    Set tStatus = ..Request("GET", ..#PROBEAPP _ "/boom", .tBody)
    Do $$$AssertEquals(tStatus, 500, "GET /boom is answered 500")
    Do $$$AssertEquals($Select($IsObject(tBody): tBody.%ToJSON(), 1: tBody), ..#SERVERERROR, "with the plain server-error body")
    Set tRows = ..LogRows("OcuRush.Engine.Turn:failed")
    Do $$$AssertEquals(tRows.%Size(), 1, "the log holds one failed row: " _ ..RowCodes(tRows))
    Set tRow = tRows.%Get(0)
    Do $$$AssertEquals(tRow.kind _ "|" _ tRow.code, "failure|server-error", "it is a failure with the code server-error")
    Do $$$AssertTrue((tRow.subject [ "GET ") && (tRow.subject [ "/boom"), "its subject is the method and the path: " _ tRow.subject)
    Do $$$AssertTrue(tRow.text [ "failed on purpose", "with the status text")
}

/// A request under an application set up like <b>/ocurush/api</b> advances a day through <class>OcuRush.Engine.Turn</class>: the advance
/// is done (day 1), the request held the player role and not the engine role before, its roles are the same after, it can neither write the
/// product's database nor read the credential database after, and the player role still holds exactly <b>%DB_SC:R</b> (AD-13).
Method TestAnAdvanceHoldsTheEngineRoleForThatCallOnly()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged), "the probe application is made like /ocurush/api")
    Set tStatus = ..Request("GET", ..#PROBEAPP _ "/engine/advance", .tAnswer, , , 60)
    Do $$$AssertEquals(tStatus, 200, "the probe is answered 200")
    Do $$$AssertTrue($IsObject(tAnswer) && tAnswer.ok && (tAnswer.refusal = ""), "the day was advanced under the request: " _ $Select($IsObject(tAnswer): tAnswer.%ToJSON(), 1: ""))
    Do $$$AssertEquals(tAnswer.day, 1, "the game is at day 1")
    Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Day, 1, "as the game row says")
    Do $$$AssertTrue((","_tAnswer.rolesBefore_",") [ ",OcuRushPlayer,", "the request held the player role: " _ tAnswer.rolesBefore)
    Do $$$AssertNotTrue((","_tAnswer.rolesBefore_",") [ (","_##class(OcuRush.Product.Security).#ENGINEROLE_","), "and not the engine role: " _ tAnswer.rolesBefore)
    Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "its roles after the call are the roles before")
    Do $$$AssertEquals(tAnswer.canWriteAfter, 0, "it cannot write the product's database after the call")
    Do $$$AssertEquals(tAnswer.credentialAfter, 0, "it cannot read the credential database after the call")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).RoleResources(##class(OcuRush.Product.Security).#PLAYERROLE), "%DB_SC:R", "the player role still holds exactly %DB_SC:R")
}

/// The service password is in no reply, log or trace of a played day and of a logged route failure (AD-13, U-8, U-9, the lead's ruling U-41),
/// over real unauthenticated HTTP: a health check, a new game, an advance, a read of the state until its scenes are there, a choice and a
/// read until it is applied, then a new game that fails (the active season removed and put back) so that the engine log holds a failure.
/// The search (<method>OcuRush.Product.Gateway.SecretIn</method>) finds nothing, and does not answer -1, in every reply, in
/// <b>messages.log</b>, in the event log rows made since the start, in <b>^ERRORS</b>, in every global of OcuRush (the engine log
/// among them) and in its rows, in the workflow tasks (subjects and messages) and in the game's messages (the choice requests), each read before the failing new game and each not empty, so that a
/// search of nothing cannot pass (<b>^ERRORS</b> is empty on a fresh stack by design and has no such check). A control comes first:
/// a text with nothing in it is not found, and the search finds the password in a text that holds it.
Method TestThePasswordIsInNoReplyLogOrTraceOfAPlayedDay()
{
    Do $$$AssertEquals(##class(OcuRush.Product.Gateway).SecretIn("a text that holds no password"), 0, "control: a text with nothing in it is not found")
    Do $$$AssertEquals(##class(OcuRush.Product.Gateway).SearchControl(), 1, "control: the search finds the password where it is, so the credential is readable")
    If (##class(OcuRush.Product.Gateway).SecretIn("a text that holds no password") '= 0) || '##class(OcuRush.Product.Gateway).SearchControl() Return
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EventLogText("", , .tMark), "the event log is marked")
    Set tReplies = ""
    Do $$$AssertEquals(..Get("/health", .tBody), 200, "GET /health is answered 200")
    Set tReplies = tReplies _ tBody.%ToJSON() _ $Char(10)
    Do $$$AssertEquals(..Post("/game", .tBody), 200, "POST /game is answered 200")
    Set tReplies = tReplies _ tBody.%ToJSON() _ $Char(10)
    Do $$$AssertEquals(..AdvanceDay(.tBody), 200, "POST /day/advance is answered 200")
    Set tReplies = tReplies _ tBody.%ToJSON() _ $Char(10)
    Do ..ReadUntilScenes(.tState)
    Set tReplies = tReplies _ tState.%ToJSON() _ $Char(10)
    Do $$$AssertEquals(tState.game.phase, "scenes", "the state reaches the phase scenes")
    Set tScene = tState.scenes.%Get(0).id
    Do $$$AssertEquals(..Choose(tScene, tState.scenes.%Get(0).options.%Get(0).id, .tBody), 202, "the choice is accepted")
    Set tReplies = tReplies _ tBody.%ToJSON() _ $Char(10)
    Do $$$AssertTrue(..ReadUntilApplied(.tState), "the decision is applied")
    Set tReplies = tReplies _ tState.%ToJSON() _ $Char(10)
    Set tTasks = "", tMessages = ""
    Set tIter = ##class(OcuRush.Product.Analysis).Tasks().%GetIterator()
    While tIter.%GetNext(, .tTask) {
        Set tTasks = tTasks _ tTask.subject _ $Char(10) _ tTask.message _ $Char(10)
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Run, Day, SceneId, IssueId, Letter FROM OcuRush_Production.ChoiceRequest")
    While tRS.%Next() {
        Set tMessages = tMessages _ tRS.%GetData(1) _ "|" _ tRS.%GetData(2) _ "|" _ tRS.%GetData(3) _ "|" _ tRS.%GetData(4) _ "|" _ tRS.%GetData(5) _ $Char(10)
    }
    Merge tSeason = ^OcuRush.Season
    Kill ^OcuRush.Season
    Set tStatus = ..Post("/game", .tBody)
    Kill ^OcuRush.Season
    Merge ^OcuRush.Season = tSeason
    Do $$$AssertEquals(tStatus, 500, "a new game with no active season fails with 500")
    Set tReplies = tReplies _ tBody.%ToJSON() _ $Char(10)
    Do $$$AssertEquals(..LogRows("OcuRush.Engine.Turn:newgame").%Size(), 1, "so that the engine log holds the failure")
    Set tLog = ""
    Set tIter = ..LogRows().%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tLog = tLog _ tRow.%ToJSON() _ $Char(10)
    }
    Do $$$AssertEquals(##class(OcuRush.Product.Gateway).SecretIn(tReplies), 0, "the password is in no reply of the day")
    Do $$$AssertEquals(##class(OcuRush.Test.ServiceUser).LogHoldsPassword(##class(%File).ManagerDirectory() _ "messages.log"), 0, "the password is not in messages.log")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EventLogText(tMark, .tEvents), "the event log rows since the start are read")
    Do $$$AssertTrue($Length(tEvents) > 0, "the event log rows of the day are not empty, so the search reads something")
    Do $$$AssertEquals(##class(OcuRush.Product.Gateway).SecretIn(tEvents), 0, "the password is in no event log row of the day")
    Do $$$AssertEquals(##class(OcuRush.Test.ServiceUser).GlobalsHoldPassword(, "^ERRORS"), 0, "the password is not in ^ERRORS")
    Do $$$AssertEquals(##class(OcuRush.Test.ServiceUser).GlobalsHoldPassword(), 0, "the password is in no global of OcuRush, the engine log's among them")
    Do $$$AssertEquals(##class(OcuRush.Product.Gateway).SecretIn(tLog), 0, "the password is in no row the engine log made")
    Do $$$AssertTrue($Length(tTasks) > 2, "the workflow tasks of the game are not empty, so the search reads something")
    Do $$$AssertTrue($Length(tMessages) > 0, "the game's messages are not empty, so the search reads something")
    Do $$$AssertEquals(##class(OcuRush.Product.Gateway).SecretIn(tTasks), 0, "the password is in no workflow task of the game")
    Do $$$AssertEquals(##class(OcuRush.Product.Gateway).SecretIn(tMessages), 0, "the password is in no message of the game")
}

/// A <b>GET</b> to a route's path (the choice route's included) is 404 <b>not-found</b> (it must not start a game, advance a day or make a choice), as is a <b>GET</b>
/// to the lots route with no item id or with a path after it, any other method on a route's
/// path (the lots route's included) or on a path that is no route is 405 <b>method-not-allowed</b>, each with its exact plain words as <b>docs/api.md</b> says, and
/// none of them changes the run or the game.
Method TestOtherMethodsAndPathsAreRefusedPlainly()
{
    Set tState = ..State()
    Set tNotFound = "{""error"":{""code"":""not-found"",""message"":""There is no such route.""}}"
    Set tNotAllowed = "{""error"":{""code"":""method-not-allowed"",""message"":""This route does not take that method.""}}"
    Set tPairs = $ListBuild("GET /game|404", "GET /day/advance|404", "GET /nosuch|404", "GET /scenes/x/choice|404", "GET /lots/next|404", "GET /lots/next/PART010/x|404", "GET /seat|404", "PUT /game|405", "PUT /seat|405", "PUT /scenes/x/choice|405", "DELETE /day/advance|405", "POST /nosuch|405", "POST /health|405", "POST /lots/next/PART010|405", "DELETE /lots/next/PART010|405")
    For i = 1:1:$ListLength(tPairs) {
        Set tPair = $List(tPairs, i), tRequest = $Piece(tPair, "|", 1), tWanted = $Piece(tPair, "|", 2)
        Set tStatus = ..Request($Piece(tRequest, " ", 1), ..#API _ $Piece(tRequest, " ", 2), .tBody)
        Do $$$AssertEquals(tStatus, tWanted, tRequest _ " is answered " _ tWanted)
        Do $$$AssertEquals($Select($IsObject(tBody): tBody.%ToJSON(), 1: tBody), $Select(tWanted = 404: tNotFound, 1: tNotAllowed), tRequest _ " has the plain error body")
    }
    Do $$$AssertEquals(..State(), tState, "and no request changed the run, the game or the scenes")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "and no request wrote a call log row")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Scene") + ..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision") + ..Count("SELECT COUNT(*) FROM OcuRush_Store.IssueCache"), 0, "or a scene, decision or issue cache row")
    Do $$$AssertEquals(..TurnLogRows().%Size(), 0, "or an engine log row of the engine's routes")
}

/// <b>POST /game</b> and <b>POST /day/advance</b> read no body and set no cookie: a <b>POST</b> that carries a JSON body that does not parse
/// is answered 200 as without one, and no answer carries a <b>Set-Cookie</b> header.
Method TestTheRoutesReadNoBodyAndSetNoCookie()
{
    Set tStatus = ..Request("POST", ..#API _ "/game", .tBody, "{not json", .tCookie)
    Do $$$AssertEquals(tStatus, 200, "a new game with a body that does not parse is answered 200")
    Do $$$AssertTrue($IsObject(tBody) && (tBody.game.day = 0), "with the game at day 0")
    Do $$$AssertEquals(tCookie, "", "and no cookie")
    Set tStatus = ..Request("POST", ..#API _ "/day/advance", .tBody, "{not json", .tCookie)
    Do $$$AssertEquals(tStatus, 200, "an advance with a body that does not parse is answered 200")
    Do $$$AssertTrue($IsObject(tBody) && (tBody.game.day = 1), "with the game at day 1")
    Do $$$AssertEquals(tCookie, "", "and no cookie")
    Set tStatus = ..Request("POST", ..#API _ "/day/advance", .tBody, "", .tCookie)
    Do $$$AssertEquals(tStatus, 409, "a refusal is answered 409")
    Do $$$AssertEquals(tCookie, "", "and sets no cookie either")
}

/// <b>POST /day/advance</b> from a new game, then again every 0.3 second for at most 3 seconds: the first is 200 and each later one is
/// 409 <b>day-in-play</b>, and each of those settles the day under the engine role, which runs the product's status task. The
/// scene is <b>ready</b> within the 3 seconds, and the product holds its issue at the workflow with the options A to C (AD-13: the engine's
/// role and its grants are what lets a player's request do this).
Method TestAdvanceRouteBringsTheSceneToTheWorkflow()
{
    Set tUid = ..ReadyThroughRoutes()
    Set tScene = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("issues", tScene.IssueId, .tIssue), "the issue is read through the product")
    Do $$$AssertEquals(tIssue.status _ "|" _ tIssue.impactedObjectId, "workflow|" _ tUid, "the issue of the scene is at the workflow")
    Set tLetters = ""
    Set tIter = tIssue.latestAnalysis.scenarios.%GetIterator()
    While tIter.%GetNext(, .tOption) {
        Set tLetters = tLetters _ tOption.optionNumber
    }
    Do $$$AssertEquals(tLetters, "ABC", "its analysis holds the options A, B and C")
    Do $$$AssertEquals(..TurnFree(), 1, "and the turn is given back")
}

/// A day advanced through the routes and settled until its scene is <b>ready</b> (see <method>TestAdvanceRouteBringsTheSceneToTheWorkflow</method>);
/// returns the scene's id.
Method ReadyThroughRoutes() As %String
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = "OCR-" _ tRun _ "-D1-expiry-1"
    Do $$$AssertEquals(..Post("/day/advance", .tBody), 200, "the advance is answered 200")
    For i = 1:1:10 {
        If ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).Status = "ready" Quit
        Hang 0.3
        Do $$$AssertEquals(..Post("/day/advance", .tBody), 409, "an advance while the day is in play is answered 409")
        Do $$$AssertEquals($Select($IsObject(tBody): tBody.error.code, 1: ""), "day-in-play", "with day-in-play")
    }
    Do $$$AssertEquals(##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).Status, "ready", "the scene is ready within 3 seconds of the requests")
    Return tUid
}

/// <b>POST /game</b> after a scene is <b>ready</b>: 200; no workflow task, waiting process, option or analysis is left and the
/// fingerprint is the starting one, with the new run.
Method TestNewGameRouteClearsTheScenesWork()
{
    Do ..ReadyThroughRoutes()
    Do $$$AssertEquals(##class(OcuRush.Product.Analysis).TaskCount() _ "|" _ ##class(OcuRush.Product.Analysis).WaitingProcessCount() _ "|" _ ##class(OcuRush.Product.Issues).OptionCount(), "1|1|3", "the scene left a task, a process and three options")
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tStatus = ..Post("/game", .tBody)
    Do $$$AssertEquals(tStatus, 200, "a new game is answered 200")
    Do $$$AssertEquals(tBody.run, tRun + 1, "with the next run")
    Do $$$AssertEquals(##class(OcuRush.Product.Analysis).TaskCount() _ "|" _ ##class(OcuRush.Product.Analysis).WaitingProcessCount() _ "|" _ ##class(OcuRush.Product.Issues).OptionCount() _ "|" _ ##class(OcuRush.Product.Issues).AnalysisCount(), "0|0|0|0", "no task, process, option or analysis is left")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tFingerprint), "the fingerprint is read")
    Do $$$AssertEquals(tFingerprint.%ToJSON(), ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON(), "and it is the starting one")
    Do $$$AssertEquals(..Unclean(), "", "the start is clean")
}

/// <b>POST /game</b> while a request waits in the queue of the scene item (the item has no job, so the advance's analysis leaves its
/// request there): 200, and the request is aborted, which the engine's role does for that call (AD-13: the queue's write resource); the
/// advance's second analysis, which the product delivers while the reset waits for its analyses, is aborted too.
Method TestNewGameRoutePurgesAQueueThatHoldsAMessage()
{
    Set tQueued = ##class(OcuRush.Test.Scene).Requests(##class(OcuRush.Test.Scene).#QUEUED), tAborted = ##class(OcuRush.Test.Scene).Requests(##class(OcuRush.Test.Scene).#ABORTED)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftSceneItem("", "", 0, 1), "the scene item is disabled in the running production")
    Do $$$AssertEquals(..Post("/day/advance", .tBody), 200, "the advance is answered 200")
    For i = 1:1:60 {
        If ##class(OcuRush.Test.Scene).Requests(##class(OcuRush.Test.Scene).#QUEUED) > tQueued Quit
        Hang 0.1
    }
    Do $$$AssertEquals(##class(OcuRush.Test.Scene).Requests(##class(OcuRush.Test.Scene).#QUEUED), tQueued + 1, "the product's request waits in the queue of the scene item")
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertEquals(..Post("/game", .tBody), 200, "a new game is answered 200")
    Do $$$AssertEquals(tBody.run, tRun + 1, "with the next run")
    Do $$$AssertEquals(##class(OcuRush.Test.Scene).Requests(##class(OcuRush.Test.Scene).#QUEUED), tQueued, "no request waits in the queue after it")
    Do $$$AssertTrue(##class(OcuRush.Test.Scene).Requests(##class(OcuRush.Test.Scene).#ABORTED) >= (tAborted + 1), "the request was aborted, and so is a request of the second analysis that the product delivers while the reset waits for its analyses")
    Do $$$AssertEquals(..Unclean(), "", "the start is clean")
}

/// The refusals of <b>POST /day/advance</b> that <b>docs/api.md</b> lists besides <b>day-in-play</b> and <b>reset-in-progress</b> keep their
/// words: with no game row it is 409 <b>no-game</b>, with the game past the season's last day it is 409 <b>season-over</b> (each over
/// real HTTP, changing nothing), and a plan of another day is refused <b>game-moved-on</b> with the words the page gives (no single
/// request can make it, so the engine's phase 1 is asked directly); no refusal the player was answered is a row of the engine's routes.
Method TestTheOtherRefusalsOfAnAdvanceKeepTheirWords()
{
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Set tGame.Day = 3
    Do $$$AssertStatusOK(tGame.%Save(), "the game is put at the season's last day")
    Set tState = ..State()
    Set tStatus = ..Post("/day/advance", .tBody)
    Do $$$AssertEquals(tStatus, 409, "an advance after the last day is answered 409")
    Do $$$AssertEquals($Select($IsObject(tBody): tBody.%ToJSON(), 1: tBody), "{""error"":{""code"":""season-over"",""message"":""The season is over: its last day has been played.""}}", "with season-over and its words")
    Do $$$AssertEquals(..State(), tState, "and changes nothing")
    Do $$$AssertStatusOK(##class(OcuRush.Store.Game).%DeleteId(##class(OcuRush.Store.Game).Current().%Id()), "the game row is removed")
    Set tState = ..State()
    Set tStatus = ..Post("/day/advance", .tBody)
    Do $$$AssertEquals(tStatus, 409, "an advance with no game is answered 409")
    Do $$$AssertEquals($Select($IsObject(tBody): tBody.%ToJSON(), 1: tBody), "{""error"":{""code"":""no-game"",""message"":""There is no game yet, so there is no day to advance.""}}", "with no-game and its words")
    Do $$$AssertEquals(..State(), tState, "and changes nothing")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the game is reset")
    Set tSC = ##class(OcuRush.Engine.Advance).Commit({"run": (##class(OcuRush.Engine.Reset).Run()), "day": 9}, [], .tRefusal)
    Do $$$AssertEquals(tRefusal, "game-moved-on", "a plan of another day is refused game-moved-on")
    Do $$$AssertEquals($System.Status.GetOneStatusText(tSC), "The game moved on while the day was being prepared, so the day was not advanced.", "with the words the page gives")
    Do $$$AssertEquals(..TurnLogRows().%Size(), 0, "no refusal the player was answered is logged")
}

/// A day whose phase 1 committed with no scene and whose phase 2 never ran (the game is <b>raising</b>), as a retried advance finds it: the first
/// <b>POST /day/advance</b> finishes that day and stops there, answering 200 for day 1 with no event, and the game stays on day 1 and opens; the second
/// plays the next day and answers 200 for day 2. The refusal check passes for the first because no live scene is left.
Method TestARetriedAdvanceFinishesTheRaisingDayAndPlaysNoOther()
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.World).Plan(1, .tPlan, .tStock), "day 1 is planned")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Commit(tPlan, [], .tRefusal), "phase 1 commits day 1 with no event")
    Do $$$AssertEquals(..GameNow(), "1|raising", "the game is on day 1 and raising")
    Do $$$AssertEquals(..Post("/day/advance", .tFirst), 200, "the first advance is answered 200")
    Do $$$AssertTrue($IsObject(tFirst), "the first answer is a JSON object")
    If $IsObject(tFirst) Do $$$AssertEquals(tFirst.game.day _ "|" _ tFirst.game.date _ "|" _ tFirst.events.%ToJSON(), "1|2026-12-14|[]", "for day 1, with no event")
    Do $$$AssertEquals(..GameNow(), "1|open", "the game stays on day 1 and is open")
    Do $$$AssertEquals(..Post("/day/advance", .tSecond), 200, "the second advance is answered 200")
    Do $$$AssertTrue($IsObject(tSecond), "the second answer is a JSON object")
    If $IsObject(tSecond) Do $$$AssertEquals(tSecond.game.day _ "|" _ tSecond.game.date, "2|2026-12-15", "for day 2")
    Do $$$AssertEquals(..GameNow(), "2|open", "and the game is on day 2")
}

/// <b>GET /health</b> answers 200 with exactly the keys <b>status</b>, <b>version</b>, <b>ready</b>, <b>weatherMode</b>, <b>seat</b>, <b>queue</b> and <b>logFull</b>, in that order, each of its kind: the version is the release's, <b>ready</b> is true once the start duty
/// has finished, the weather mode is the stored one, <b>seat</b> is <b>free</b> or <b>taken</b> and <b>queue</b> a number. With a visitor in the seat and one waiting it reads <b>taken</b> and 1; with nobody it reads <b>free</b> and 0; and the reads do
/// not count as activity: the seat's stored times are the same after them. The base class's seat is ended first and put back.
Method TestHealthAnswersItsKeysAndTheSeatAndQueueWithoutCountingAsActivity()
{
    Do ##class(OcuRush.Engine.Seat).Clear()
    Do $$$AssertEquals(..Request("GET", ..#API _ "/health", .tFree), 200, "GET /health is answered 200")
    Set tKeys = ""
    If $IsObject(tFree) {
        Set tIter = tFree.%GetIterator()
        While tIter.%GetNext(.tKey) {
            Set tKeys = tKeys _ "," _ tKey
        }
    }
    Do $$$AssertEquals(tKeys, ",status,version,ready,weatherMode,seat,queue,logFull", "the keys")
    Do $$$AssertEquals(tFree.status _ "|" _ tFree.version _ "|" _ tFree.%GetTypeOf("ready") _ "|" _ tFree.ready _ "|" _ tFree.weatherMode _ "|" _ tFree.seat _ "|" _ tFree.queue _ "|" _ tFree.%GetTypeOf("logFull") _ "|" _ tFree.logFull, "ok|" _ ##class(OcuRush.Engine.Config).Version() _ "|boolean|1|" _ ##class(OcuRush.Engine.Config).WeatherMode() _ "|free|0|boolean|0", "the values with the seat free")
    Do ##class(OcuRush.Engine.Seat).Clear()
    Set tA = ##class(OcuRush.Engine.Seat).NewToken(), tB = ##class(OcuRush.Engine.Seat).NewToken()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Join(tA), "a visitor joins")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.WorldLock).Take(), "the world lock is taken")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Admit(), 1, "and is seated")
    Do ##class(OcuRush.Engine.WorldLock).Release()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Join(tB), "another visitor joins")
    Set tBefore = ^OcuRush.Seat("seat") _ "|" _ ^OcuRush.Seat("queue", $Order(^OcuRush.Seat("queue", "")))
    Do $$$AssertEquals(..Request("GET", ..#API _ "/health", .tTaken), 200, "GET /health is answered 200 again")
    Do $$$AssertEquals($Select($IsObject(tTaken): tTaken.seat _ "|" _ tTaken.queue, 1: ""), "taken|1", "it says the seat is taken and one place waits")
    Do $$$AssertEquals(^OcuRush.Seat("seat") _ "|" _ ^OcuRush.Seat("queue", $Order(^OcuRush.Seat("queue", ""))), tBefore, "and changed no stored time")
    Do ##class(OcuRush.Engine.Seat).Clear()
}

/// Every answer of <b>/ocurush</b> carries the header <b>Content-Security-Policy</b> with the value <b>default-src 'self'</b>: the page, a script of the page, and the plain 404 of a path
/// that is no file.
Method TestEveryAnswerOfThePageCarriesTheContentSecurityPolicy()
{
    Set tWant = "default-src 'self'"
    Do $$$AssertEquals(##class(OcuRush.Api.Page).#CSP, tWant, "the page class holds the policy")
    For tPath = "/ocurush/", "/ocurush/js/main.js", "/ocurush/missing.js" {
        Do $$$AssertStatusOK(..Exchange("GET", tPath, .tResponse), "GET " _ tPath _ " is answered")
        If $IsObject(tResponse) {
            Do $$$AssertEquals(tResponse.GetHeader("CONTENT-SECURITY-POLICY"), tWant, "GET " _ tPath _ " (" _ tResponse.StatusCode _ ") carries the policy")
        }
    }
}

/// <b>GET /ocurush/favicon.svg</b> is answered 200 with the content type <b>image/svg+xml</b> and the page's <b>Content-Security-Policy</b> header, and its body is an SVG document.
Method TestTheFaviconIsServedAsSvg()
{
    Do $$$AssertStatusOK(..Exchange("GET", "/ocurush/favicon.svg", .tResponse), "GET /ocurush/favicon.svg is answered")
    If '$IsObject(tResponse) Return
    Do $$$AssertEquals(tResponse.StatusCode, 200, "it is answered 200")
    Do $$$AssertEquals($Piece(tResponse.ContentType, ";", 1), "image/svg+xml", "as image/svg+xml")
    Do $$$AssertEquals(tResponse.GetHeader("CONTENT-SECURITY-POLICY"), ##class(OcuRush.Api.Page).#CSP, "with the page's policy")
    Set tBody = tResponse.Data.Read(200)
    Do $$$AssertTrue($Extract(tBody, 1, 4) = "<svg", "the body is an SVG document")
}

/// The engine log's row cap (<parameter>OcuRush.Engine.Log.ROWMAX</parameter>) under a burst of failing public requests, over real HTTP under an
/// application set up like <b>/ocurush/api</b>. The test fills the log by SQL with rows of the source <b>OcuRush.Test.Routes:filler</b> up to 3 rows
/// short of the cap (and fails at once when the log holds that many already), then sends 20 requests to the probe route that records a failure: each
/// is answered 200. The log gains 3 rows from <b>OcuRush.Engine.Turn:failed</b> and one <b>log-full</b> marker row whose text names the cap, the code
/// and the source of the first entry kept out, and nothing more. A direct <method>OcuRush.Engine.Log.Refusal</method> then writes no row and returns OK,
/// and the log's rows, counted as the engine counts them, are the cap and one. The base class removes the rows after the mark and gives the
/// log's ids back.
Method TestABurstOfFailingRequestsStopsAtTheLogsRowCap()
{
    Set tMax = ##class(OcuRush.Engine.Log).#ROWMAX, tSource = "OcuRush.Test.Routes:filler"
    Set tSpan = ..LogSpan()
    Do $$$AssertTrue(tSpan < (tMax - 3), "the log holds fewer than " _ (tMax - 3) _ " rows to begin with: " _ tSpan)
    If tSpan >= (tMax - 3) Return
    Set tInsert = ##class(%SQL.Statement).%New()
    Do $$$AssertStatusOK(tInsert.%Prepare("INSERT INTO OcuRush_Engine.Log (LoggedAt, Kind, Code, Source, Run, Day, Subject, Text) VALUES ('2000-01-01T00:00:00.000Z', 'refusal', 'filler', ?, 0, 0, '', 'a row that fills the log')"), "the filler row is prepared")
    For i = 1:1:(tMax - 3 - tSpan) {
        Set tRS = tInsert.%Execute(tSource)
        If tRS.%SQLCODE '= 0 Quit
    }
    Do $$$AssertEquals(..LogSpan(), tMax - 3, "the log holds the cap less 3 rows")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged), "the probe application is made like /ocurush/api")
    Set tAnswered = 0
    For i = 1:1:20 {
        Set tStatus = ..Request("GET", ..#PROBEAPP _ "/engine/failed", .tAnswer)
        If (tStatus = 200) && $IsObject(tAnswer) && tAnswer.ok Set tAnswered = tAnswered + 1
    }
    Do $$$AssertEquals(tAnswered, 20, "each of the 20 failing requests is answered 200 and recorded as before")
    Do $$$AssertEquals(..TurnLogRows().%Size(), 3, "the log gained 3 rows from the engine's routes")
    Set tFull = ..LogRows(##class(OcuRush.Engine.Log).#CAPSOURCE, "log-full")
    Do $$$AssertEquals(tFull.%Size(), 1, "and one log-full marker row")
    If tFull.%Size() = 1 {
        Set tRow = tFull.%Get(0)
        Do $$$AssertEquals(tRow.kind _ "|" _ tRow.subject, "failure|", "it is a failure with no subject")
        Set tFirst = ..TurnLogRows().%Get(0)
        Do $$$AssertEquals(tRow.run _ "|" _ tRow.day, tFirst.run _ "|" _ tFirst.day, "it carries the run and the day of the entry kept out")
        Do $$$AssertEquals(tRow.run, ##class(OcuRush.Engine.Reset).Run(), "which is the game's run")
        Set tNew = tFull.%ToJSON() _ ..TurnLogRows().%ToJSON()
        Do $$$AssertEquals(##class(OcuRush.Product.Gateway).SecretIn(tNew), 0, "no row of the burst's own holds the service password")
        Do $$$AssertTrue((tRow.text [ tMax) && (tRow.text [ "server-error") && (tRow.text [ "OcuRush.Engine.Turn:failed") && (tRow.text [ "until older ones are removed"), "its text names the cap, the code and the source of the entry kept out, and says no more rows are written")
    }
    Do $$$AssertEquals(..LogSpan(), tMax + 1, "the log holds the cap and the marker row")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Refusal("OcuRush.Test.Routes:direct", "after-the-cap", "A refusal after the cap."), "a later writer is returned OK")
    Do $$$AssertEquals(..LogRows("OcuRush.Test.Routes:direct").%Size(), 0, "and writes no row")
    Do $$$AssertEquals(..LogSpan(), tMax + 1, "so the log still holds the cap and the marker row")
}

/// The game row's day and status as <b>day|status</b>, read by SQL, since an object this process holds does not see what a request over HTTP wrote.
ClassMethod GameNow() As %String
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Day, Status FROM OcuRush_Store.Game")
    Do tRS.%Next()
    Return tRS.%GetData(1) _ "|" _ tRS.%GetData(2)
}

/// The log's rows counted as <method>OcuRush.Engine.Log.Save</method> counts them: the greatest id minus the least plus 1, 0 for an empty log.
ClassMethod LogSpan() As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT MIN(ID), MAX(ID) FROM OcuRush_Engine.Log")
    Do tRS.%Next()
    Return $Select(tRS.%GetData(1) = "": 0, 1: tRS.%GetData(2) - tRS.%GetData(1) + 1)
}

}
