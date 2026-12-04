/// Pins the game's routes (<class>OcuRush.Api.Game</class>, AD-9, AD-13) with real HTTP on an installed instance whose active
/// season is <b>fixture-3day</b>: each request goes to the instance's web server with no credentials, as a player's page sends it, to
/// <b>/ocurush/api</b>, so <class>OcuRush.Api.Game</class> consumes <class>OcuRush.Engine.Turn</class>, which consumes
/// <method>OcuRush.Engine.Reset.NewGame</method> and <method>OcuRush.Engine.Advance.Advance</method> on the real instance. The tests show a new game
/// after a day (the next run, day 0, the starting fingerprint), an advance (day 1, the day's event, its issue in the product, the call
/// log rows of its REST calls with run and day, within 2 seconds), the refusal of a day in play, the recovery of a stopped
/// reset by a new game, the answer <b>busy</b> while another process holds the turn, the engine role that a request holds for
/// its one call only, and the plain server error for an unexpected failure. Each test starts from a reset game, stops the holder job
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

/// Stops the holder job a test may have started and deletes the probe application, then the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Set tSC = ##class(OcuRush.Product.Security).DeleteTestApplication(..#PROBEAPP)
    Return $$$ADDSC(tSC, ##super(testname))
}

/// Sends the request <var>verb</var> <var>location</var> to the instance's web server with no credentials; <var>body</var>
/// returns the parsed JSON answer ("" when it is not JSON). Returns the HTTP status, 0 when no answer came.
Method Request(verb As %String, location As %String, Output body) As %Integer
{
    Set body = ""
    Set tRequest = ##class(%Net.HttpRequest).%New()
    Set tRequest.Server = ##class(OcuRush.Product.Gateway).#HOST
    Set tRequest.Port = ##class(OcuRush.Product.Gateway).#PORT
    Set tRequest.Timeout = 30
    Set tSC = tRequest.Send(verb, location)
    Do $$$AssertStatusOK(tSC, verb _ " " _ location _ " is answered")
    If $$$ISERR(tSC) Return 0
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

/// While another process holds the turn, each route is refused <b>busy</b> after about 5 seconds and changes nothing; once the
/// holder lets go, <b>POST /game</b> is answered 200 (DW-69).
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

}
