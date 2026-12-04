/// Pins the game's routes (<class>OcuRush.Api.Game</class>, AD-9, AD-13) with real HTTP on an installed instance whose active
/// season is <b>fixture-3day</b>: each request goes to the instance's web server with no credentials, as a player's page sends it, to
/// <b>/ocurush/api</b>, so <class>OcuRush.Api.Game</class> consumes <class>OcuRush.Engine.Turn</class>, which consumes
/// <method>OcuRush.Engine.Reset.NewGame</method> and <method>OcuRush.Engine.Advance.Advance</method> on the real instance. The tests show a new game
/// after a day (the next run, day 0, the starting fingerprint), an advance (day 1, the day's event, its issue in the product, the call
/// log rows of its REST calls with run and day, within 2 seconds), the refusal of a day in play, the recovery of a stopped
/// reset by a new game, the answer <b>busy</b> while another process holds the turn (with the roles of a request refused busy left as
/// they were), the engine role that a request holds for
/// its one call only, the plain server error for an unexpected failure, the plain 404 and 405 answers, the routes' reading of no body
/// and setting of no cookie, and the words of the other refusals of an advance, and the scene of a day brought to the workflow through the routes and cleared by a new game, and the request in a queue that a new game aborts. Each test starts from a reset game, stops the holder job
/// it may have started and deletes the probe application it may have made. It resets and starts games, so it runs only on a throwaway
/// stack.
Class OcuRush.Test.Routes Extends OcuRush.Test.GameCase
{

/// The name of the probe web application, set up exactly like <b>/ocurush/api</b>.
Parameter PROBEAPP = "/ocurush-test-probe";

/// The path of the game's routes on the instance's web server.
Parameter API = "/ocurush/api";

/// The words of the refusal <b>day-in-play</b>.
Parameter DAYINPLAY = "{""error"":{""code"":""day-in-play"",""message"":""Today's scenes are not settled yet, so the day cannot advance.""}}";

/// The answer to an unexpected failure.
Parameter SERVERERROR = "{""error"":{""code"":""server-error"",""message"":""The server could not answer.""}}";

/// Stops the holder job a test may have started, deletes the probe application and puts the production's items back as the list gives
/// them for the active season (a test may have disabled the scene item), then the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Set tSC = ##class(OcuRush.Product.Security).DeleteTestApplication(..#PROBEAPP)
    Set tSC = $$$ADDSC(tSC, ##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), .tChanges))
    Return $$$ADDSC(tSC, ##super(testname))
}

/// Sends the request <var>verb</var> <var>location</var> to the instance's web server with no credentials, with the text
/// <var>entity</var> as its JSON body when that is not ""; <var>body</var> returns the parsed JSON answer ("" when it is not JSON)
/// and <var>cookie</var> the answer's <b>Set-Cookie</b> header ("" when it has none). Returns the HTTP status, 0 when no answer came.
Method Request(verb As %String, location As %String, Output body, entity As %String = "", Output cookie As %String) As %Integer
{
    Set body = "", cookie = ""
    Set tRequest = ##class(%Net.HttpRequest).%New()
    Set tRequest.Server = ##class(OcuRush.Product.Gateway).#HOST
    Set tRequest.Port = ##class(OcuRush.Product.Gateway).#PORT
    Set tRequest.Timeout = 30
    If entity '= "" {
        Do tRequest.EntityBody.Write(entity)
        Set tRequest.ContentType = "application/json"
    }
    Set tSC = tRequest.Send(verb, location)
    Do $$$AssertStatusOK(tSC, verb _ " " _ location _ " is answered")
    If $$$ISERR(tSC) Return 0
    Set cookie = tRequest.HttpResponse.GetHeader("SET-COOKIE")
    Try {
        Set body = {}.%FromJSON(tRequest.HttpResponse.Data)
    } Catch ex {
        Set body = ""
    }
    Return tRequest.HttpResponse.StatusCode
}

/// <b>POST</b> <var>path</var> under <b>/ocurush/api</b> with no body and no credentials; <var>body</var> returns the parsed
/// answer and <var>ms</var> the milliseconds the request took (a call timing). Returns the HTTP status.
Method Post(path As %String, Output body, Output ms As %Numeric) As %Integer
{
    Set tStart = $ZHorolog
    Set tStatus = ..Request("POST", ..#API _ path, .body)
    Set ms = ($ZHorolog - tStart) * 1000
    Return tStatus
}

/// The game's state as one string: the run, the game row and the number of scene rows.
ClassMethod State() As %String
{
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.Scene")
    Do tRS.%Next()
    Return ##class(OcuRush.Engine.Reset).Run() _ "|" _ $Select($IsObject(tGame): tGame.Season _ "|" _ tGame.Day _ "|" _ tGame.Date _ "|" _ tGame.Status, 1: "none") _ "|" _ tRS.%GetData(1)
}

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

/// <b>POST /day/advance</b> from a new game: 200 with day 1, its date and the day's one event; the product holds the issue of the
/// event; the request wrote the call log rows of its REST calls with its run and day; and it took 2 seconds at most.
Method TestAdvanceRouteRaisesTheDaysIssue()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tStatus = ..Post("/day/advance", .tBody, .tMs)
    Do $$$AssertEquals(tStatus, 200, "the advance is answered 200")
    Do $$$AssertTrue($IsObject(tBody), "the answer is JSON that parses")
    Do $$$AssertEquals(tBody.run, tRun, "it holds the run")
    Do $$$AssertEquals(tBody.game.%ToJSON(), "{""season"":""" _ ..#SEASON _ """,""day"":1,""date"":""2026-12-14""}", "and the game at day 1")
    Set tUid = "OCR-" _ tRun _ "-D1-expiry-1"
    Do $$$AssertEquals(tBody.events.%ToJSON(), "[{""id"":""" _ tUid _ """,""kind"":""expiry""}]", "and the day's one event")
    Do $$$AssertTrue(tMs <= 2000, "within 2 seconds: " _ tMs _ " ms")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("issues", .tIssues, 1000, , {"impactedObjectId": (tUid)}), "the issues of the event are read")
    Do $$$AssertEquals(tIssues.%Size(), 1, "the product holds one issue for the event")
    For tApi = "supplyshipments", "demandplans", "billofmaterials", "productinventories", "issues" {
        Do $$$AssertTrue(..CallsOf(..#DATAPATH _ tApi, tRun, 1) > 0, "the request wrote call log rows of " _ tApi _ " with its run and day")
    }
    Do $$$AssertTrue(..CallsOf("/api/SC/scbi/v1/kpiissues", tRun, 1) > 0, "and of kpiissues")
}

/// A second <b>POST /day/advance</b> at once: 409 with exactly the refusal <b>day-in-play</b> and its words.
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

/// While another process holds the turn, each route is refused <b>busy</b> after about 5 seconds and changes nothing, and a request
/// under an application set up like <b>/ocurush/api</b> that is refused <b>busy</b> has the same roles after the call as before it and
/// cannot write the product's database (AD-13, the refusal path); once the holder lets go, <b>POST /game</b> is answered 200 (DW-69).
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
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged), "the probe application is made like /ocurush/api")
    Do $$$AssertEquals(..Request("GET", ..#PROBEAPP _ "/engine/game", .tAnswer), 200, "the probe is answered 200")
    Do $$$AssertTrue($IsObject(tAnswer) && (tAnswer.refusal = "busy"), "a new game under the request is refused busy: " _ $Select($IsObject(tAnswer): tAnswer.%ToJSON(), 1: ""))
    If $IsObject(tAnswer) {
        Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "the refused request's roles after the call are the roles before: " _ tAnswer.rolesAfter)
        Do $$$AssertEquals(tAnswer.canWriteAfter, 0, "and it cannot write the product's database after the call")
    }
    Do $$$AssertEquals(..State(), tState, "and the refused new game changed nothing")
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
/// the engine's text.
Method TestAnUnexpectedErrorIsAPlainServerError()
{
    Kill ^OcuRush.Season
    Set tStatus = ..Post("/game", .tBody)
    Do $$$AssertEquals(tStatus, 500, "the answer is 500")
    Do $$$AssertEquals($Select($IsObject(tBody): tBody.%ToJSON(), 1: tBody), ..#SERVERERROR, "with the code server-error and the plain words only")
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Turn).NewGame(.tReply), "the same failure through the engine's entry")
    Do $$$AssertEquals(tReply.refusal, "", "is no refusal")
    Do $$$AssertEquals(##class(OcuRush.Engine.TurnLock).Held(), 0, "and the turn is given back")
}

/// A <b>GET</b> to either route's path is 404 <b>not-found</b> (it must not start a game or advance a day), any other method on a route's
/// path or on a path that is no route is 405 <b>method-not-allowed</b>, each with its exact plain words as <b>docs/api.md</b> says, and
/// none of them changes the run or the game.
Method TestOtherMethodsAndPathsAreRefusedPlainly()
{
    Set tState = ..State()
    Set tNotFound = "{""error"":{""code"":""not-found"",""message"":""There is no such route.""}}"
    Set tNotAllowed = "{""error"":{""code"":""method-not-allowed"",""message"":""This route does not take that method.""}}"
    Set tPairs = $ListBuild("GET /game|404", "GET /day/advance|404", "GET /nosuch|404", "PUT /game|405", "DELETE /day/advance|405", "POST /nosuch|405", "POST /health|405")
    For i = 1:1:$ListLength(tPairs) {
        Set tPair = $List(tPairs, i), tRequest = $Piece(tPair, "|", 1), tWanted = $Piece(tPair, "|", 2)
        Set tStatus = ..Request($Piece(tRequest, " ", 1), ..#API _ $Piece(tRequest, " ", 2), .tBody)
        Do $$$AssertEquals(tStatus, tWanted, tRequest _ " is answered " _ tWanted)
        Do $$$AssertEquals($Select($IsObject(tBody): tBody.%ToJSON(), 1: tBody), $Select(tWanted = 404: tNotFound, 1: tNotAllowed), tRequest _ " has the plain error body")
    }
    Do $$$AssertEquals(..State(), tState, "and no request changed the run, the game or the scenes")
}

/// Both routes read no body and set no cookie: a <b>POST</b> that carries a JSON body that does not parse is answered 200 as without one,
/// and no answer carries a <b>Set-Cookie</b> header.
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
    Do $$$AssertEquals(##class(OcuRush.Engine.TurnLock).Held(), 0, "and the turn is given back")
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
/// request there): 200, and the request is aborted, which the engine's role does for that call (AD-13: the queue's write resource).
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
    Do $$$AssertEquals(##class(OcuRush.Test.Scene).Requests(##class(OcuRush.Test.Scene).#ABORTED), tAborted + 1, "the request was aborted")
    Do $$$AssertEquals(..Unclean(), "", "the start is clean")
}

/// The refusals of <b>POST /day/advance</b> that <b>docs/api.md</b> lists besides <b>day-in-play</b> and <b>reset-in-progress</b> keep their
/// words: with no game row it is 409 <b>no-game</b>, with the game past the season's last day it is 409 <b>season-over</b> (each over
/// real HTTP, changing nothing), and a plan of another day is refused <b>game-moved-on</b> with the words the page gives (no single
/// request can make it, so the engine's phase 1 is asked directly).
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
}

}
