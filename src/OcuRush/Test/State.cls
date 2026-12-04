/// Pins <b>GET /ocurush/api/state</b> (<class>OcuRush.Api.Game</class>, AD-8, AD-9, AD-13, AD-16, AD-17) with real HTTP on an installed
/// instance whose active season is <b>fixture-3day</b>, sent with no credentials to the instance's web server, so that
/// <class>OcuRush.Api.Game</class> consumes <class>OcuRush.Engine.Turn</class>, which consumes <method>OcuRush.Engine.Advance.Settle</method>,
/// <class>OcuRush.Engine.State</class> and the product gateway. The tests show a ready scene whose reply fits
/// <b>tests/contract/state-shape.json</b> and holds the product's issue, KPI value and thresholds, the figures and the call log rows (and
/// that further reads add none to the scene's calls or the day's), every scene ready through the state alone within 2 seconds of an
/// advance, day 0 and a stopped reset (no product call), a scene not composed yet, a failed scene and the last day, an issue the
/// product no longer holds, the refusal <b>no-game</b>, and the turn the route waits for and the engine role it holds for that call
/// only. Each test starts from a reset game. It resets and starts games, so it runs only on a throwaway stack.
Class OcuRush.Test.State Extends OcuRush.Test.ApiCase
{

/// The words of the refusal <b>busy</b> as the route answers it.
Parameter BUSY = "{""error"":{""code"":""busy"",""message"":""Another change to the game is still running; try again in a moment.""}}";

/// The shape file's schema, read from the install's root.
ClassMethod Schema() As %DynamicObject
{
    $$$ThrowOnError(##class(OcuRush.Test.Shape).Load(##class(OcuRush.Engine.Config).Root() _ "tests/contract/state-shape.json", .tSchema))
    Return tSchema
}

/// <b>GET /state</b> as <method>Get</method> sends it, with the answer checked to be 200 and to fit the shape file; <var>body</var> returns
/// the parsed answer. Returns the HTTP status.
Method Read(Output body, Output ms As %Numeric) As %Integer
{
    Set tStatus = ..Get("/state", .body, .ms)
    Do $$$AssertEquals(tStatus, 200, "GET /state is answered 200")
    If tStatus = 200 {
        Set tFaults = ##class(OcuRush.Test.Shape).Check(body, ..Schema(), .tList)
        Do $$$AssertEquals(tFaults, 0, "the state fits the shape file: " _ tList.%ToJSON())
    }
    Return tStatus
}

/// Reads the state every 0.25 second until its phase is <b>scenes</b> (at most 40 times); <var>body</var> returns the last answer.
Method ReadUntilScenes(Output body)
{
    For i = 1:1:40 {
        Do ..Read(.body)
        If $IsObject(body) && (body.game.phase = "scenes") Quit
        Hang 0.25
    }
}

/// A day advanced through the route and read until its scene is ready; returns the scene's id and, in <var>body</var>, the last state.
Method ReadyScene(Output body) As %String
{
    Set tUid = "OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-D1-expiry-1"
    Do $$$AssertEquals(..Post("/day/advance", .tAdvance), 200, "the advance is answered 200")
    Do ..ReadUntilScenes(.body)
    Do $$$AssertEquals(body.game.phase, "scenes", "the state reaches the phase scenes")
    Return tUid
}

/// The call log rows of run <var>run</var> and day <var>day</var> whose event uid is <var>eventUid</var> ("" for none), as the JSON text of
/// an array of <b>{method, path, status, ms}</b> in the order they were written.
ClassMethod CallRows(run As %Integer, day As %Integer, eventUid As %String) As %String
{
    Set tRows = []
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Method, Path, Status, Ms, EventUid FROM OcuRush_Store.CallLog WHERE Run = ? AND Day = ? ORDER BY ID", run, day)
    While tRS.%Next() {
        If tRS.%GetData(5) = eventUid Do tRows.%Push({"method": (tRS.%GetData(1)), "path": (tRS.%GetData(2)), "status": (+tRS.%GetData(3)), "ms": (+tRS.%GetData(4))})
    }
    Return tRows.%ToJSON()
}

/// The largest id of the call log.
ClassMethod LastCall() As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT MAX(ID) FROM OcuRush_Store.CallLog")
    Do tRS.%Next()
    Return +tRS.%GetData(1)
}

/// The number of call log rows after <var>id</var>, and how many of those carry the run <var>run</var>, no day and no event uid, as
/// <b>total|those</b>.
ClassMethod CallsAfter(id As %Integer, run As %Integer) As %String
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*), SUM(CASE WHEN Run = ? AND Day IS NULL AND (EventUid IS NULL OR EventUid = '') THEN 1 ELSE 0 END) FROM OcuRush_Store.CallLog WHERE ID > ?", run, id)
    Do tRS.%Next()
    Return +tRS.%GetData(1) _ "|" _ +tRS.%GetData(2)
}

/// The text of the view and the issue uid of the scene <var>sceneId</var>, read by SQL, as <b>view|issue</b> with the view parsed into
/// <var>view</var>.
ClassMethod StoredView(sceneId As %String, Output view As %DynamicObject) As %String
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ""View"", IssueId FROM OcuRush_Store.Scene WHERE SceneId = ?", sceneId)
    Do tRS.%Next()
    Set view = $Select(tRS.%GetData(1) = "": "", 1: {}.%FromJSON(tRS.%GetData(1)))
    Return tRS.%GetData(2)
}

/// A game with a scene brought to ready through the route: the reply is 200 and fits the shape file, holds the game (season, day 1, date,
/// phase scenes) and the scene as the store and the product have it (the view's art, mood, texts and options in order, no outcome, the
/// decision's members null; the issue and its status; the raising KPI with the value and the thresholds the product answers; the view's
/// figures as stored; the scene's own call log rows, with the part's read and the analysis start, and the day's rows with no scene, with the
/// KPI raise), and <b>seat</b>, <b>board</b> and <b>result</b> are null. Two more reads leave both call lists as they were and add call log rows
/// that carry the run alone.
Method TestTheStateOfAReadySceneMatchesTheContract()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tBody)
    Set tIssue = ..StoredView(tUid, .tView)
    Do $$$AssertEquals(tBody.game.%ToJSON(), "{""season"":""" _ ..#SEASON _ """,""day"":1,""date"":""2026-12-14"",""phase"":""scenes""}", "the game is at day 1 in the phase scenes")
    Do $$$AssertEquals(tBody.%GetTypeOf("seat") _ "|" _ tBody.%GetTypeOf("board") _ "|" _ tBody.%GetTypeOf("result"), "null|null|null", "seat, board and result are null")
    Do $$$AssertEquals(tBody.scenes.%Size(), 1, "the day has one scene")
    Set tScene = tBody.scenes.%Get(0)
    Do $$$AssertEquals(tScene.id _ "|" _ tScene.kind _ "|" _ tScene.status _ "|" _ tScene.message, tUid _ "|expiry|ready|", "the scene is the day's expiry scene, ready, with no message")
    Do $$$AssertEquals(tScene.art _ "|" _ tScene.mood, "short-dated-shelf|urgent", "its art and mood are the content's")
    Do $$$AssertEquals(tScene.text.%ToJSON(), {"situation": (tView.situation), "stakes": (tView.stakes), "recommendation": (tView.recommendation)}.%ToJSON(), "its texts are the view's filled texts")
    Do $$$AssertTrue(tView.situation '= "", "and the situation is filled")
    Set tLetters = "", tOutcomes = 0
    Set tIter = tScene.options.%GetIterator()
    While tIter.%GetNext(.tIndex, .tOption) {
        Set tLetters = tLetters _ tOption.letter
        If tOption.%IsDefined("outcome") Set tOutcomes = tOutcomes + 1
        Do $$$AssertEquals(tOption.id _ "|" _ tOption.label, tView.options.%Get(tIndex).id _ "|" _ tView.options.%Get(tIndex).label, "option " _ tOption.letter _ " is the view's option, in its order")
    }
    Do $$$AssertEquals(tLetters, "ABC", "the options are A to C")
    Do $$$AssertEquals(tOutcomes, 0, "and none carries its outcome")
    Do $$$AssertEquals(tScene.decision.%ToJSON(), "{""status"":null,""productStatus"":null,""outcome"":null}", "the decision's members are null")
    Set tReal = tScene.real
    Do $$$AssertEquals(tReal.issue.%ToJSON(), "{""uid"":""" _ tIssue _ """,""status"":""workflow"",""kpi"":""OcuRushExpiry""}", "the issue is the scene's, at the workflow, raised by the expiry KPI")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("issues", .tFound, 1000, , {"uid": (tIssue)}), "the product is asked for the issue")
    Do $$$AssertEquals(tFound.%Get(0).status _ "|" _ tFound.%Get(0).triggerObjectId, "workflow|OcuRushExpiry", "and holds what the state shows")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).KpiValue("OcuRushExpiry", .tValue), "the product is asked for the KPI value")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).KpiDefinition("OcuRushExpiry", .tDefinition), "and for the KPI definition")
    Do $$$AssertEquals(tReal.kpi.%ToJSON(), {"name": "OcuRushExpiry", "value": (+tValue), "watchingThreshold": (+tDefinition.watchingThreshold), "warningThreshold": (+tDefinition.warningThreshold)}.%ToJSON(), "the KPI is the product's, with its value and thresholds")
    Do $$$AssertEquals(tReal.kpi.value _ "|" _ tReal.kpi.watchingThreshold _ "|" _ tReal.kpi.warningThreshold, "1|0|1", "which are 1, 0 and 1 on day 1 of the fixture")
    Do $$$AssertEquals(tReal.figures.%ToJSON(), tView.figures.%ToJSON(), "the figures are the view's as stored")
    Do $$$AssertTrue(tReal.figures.%Size() > 0, "and there are some")
    Do $$$AssertEquals(tReal.calls.%ToJSON(), ..CallRows(tRun, 1, tUid), "the scene's calls are the scene's call log rows")
    Do $$$AssertEquals(tReal.dayCalls.%ToJSON(), ..CallRows(tRun, 1, ""), "the day's calls are the day's rows with no scene")
    Set tCalls = tReal.calls.%ToJSON(), tDayCalls = tReal.dayCalls.%ToJSON()
    Do $$$AssertTrue(tCalls [ "products/PART010", "the scene's calls hold the read of the part")
    Do $$$AssertTrue(tCalls [ "runissueanalysis", "and the start of the analysis: " _ tCalls)
    Do $$$AssertTrue(tCalls '[ "kpiissues", "and not the KPI raise")
    Do $$$AssertTrue(tDayCalls [ "kpiissues", "the day's calls hold the KPI raise")
    Do $$$AssertTrue(tDayCalls '[ tUid, "and no call of the scene")
    Set tLast = ..LastCall()
    Do ..Read(.tAgain)
    Do ..Read(.tAgain)
    Do $$$AssertEquals(tAgain.scenes.%Get(0).real.calls.%ToJSON(), tCalls, "two more reads leave the scene's calls as they were")
    Do $$$AssertEquals(tAgain.scenes.%Get(0).real.dayCalls.%ToJSON(), tDayCalls, "and the day's calls")
    Set tAfter = ..CallsAfter(tLast, tRun)
    Do $$$AssertTrue($Piece(tAfter, "|", 1) > 0, "the reads wrote call log rows: " _ tAfter)
    Do $$$AssertEquals($Piece(tAfter, "|", 2), $Piece(tAfter, "|", 1), "and each carries the run and no day and no event uid")
}

/// A day advanced through the route and then only <b>GET /state</b> every 0.25 second, with the elapsed-time counter read from just before the
/// advance: every scene of the day is ready, and the state says so, at most 2 seconds after the advance started (AD-17). Nothing but the state
/// route settles the day, and the store holds the scene ready.
Method TestEverySceneIsReadyThroughTheStateWithinTwoSeconds()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tStart = ##class(OcuRush.Test.Scene).Seconds()
    Do $$$AssertEquals(..Post("/day/advance", .tAdvance), 200, "the advance is answered 200")
    Set tReady = 0
    For i = 1:1:40 {
        Do ..Read(.tBody)
        Set tReady = 0
        If $IsObject(tBody) && (tBody.scenes.%Size() > 0) {
            Set tReady = 1, tIter = tBody.scenes.%GetIterator()
            While tIter.%GetNext(, .tScene) {
                If tScene.status '= "ready" Set tReady = 0
            }
        }
        If tReady Quit
        Hang 0.25
    }
    Set tSeconds = ##class(OcuRush.Test.Scene).Seconds() - tStart
    Do $$$AssertTrue(tReady, "every scene is ready through the state")
    Do $$$AssertTrue(tSeconds <= 2, "at most 2 seconds after the advance started: " _ tSeconds)
    Do $$$AssertEquals(tBody.game.phase, "scenes", "the phase is scenes")
    Do $$$AssertEquals(##class(OcuRush.Store.Scene).SceneIdIdxOpen("OCR-" _ tRun _ "-D1-expiry-1").Status, "ready", "and the store holds the scene ready")
}

/// A new game's state is day 0 (<b>dayStart</b>, the season's day-zero date, no scenes) and fits the shape file. While the game is
/// <b>resetting</b>, with a scene row of the day still held or after a reset that stopped, the state is 200 with the phase <b>resetting</b>
/// and no scenes, and no call log row is written (no product call is made).
Method TestTheStateAtDayZeroAndDuringAStoppedReset()
{
    Do ..Read(.tBody)
    Do $$$AssertEquals(tBody.game.%ToJSON(), "{""season"":""" _ ..#SEASON _ """,""day"":0,""date"":""2026-12-11"",""phase"":""dayStart""}", "the new game is at day 0 in the phase dayStart")
    Do $$$AssertEquals(tBody.scenes.%ToJSON(), "[]", "with no scenes")
    Do $$$AssertEquals(tBody.%GetTypeOf("seat") _ "|" _ tBody.%GetTypeOf("board") _ "|" _ tBody.%GetTypeOf("result"), "null|null|null", "and seat, board and result are null")
    Do ..ReadyScene(.tReady)
    Do $$$AssertEquals(tReady.scenes.%Size(), 1, "an advanced day holds its scene")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is marked resetting while the day's scene row is still held")
    Set tLast = ..LastCall()
    Do ..Read(.tBody)
    Do $$$AssertEquals(tBody.game.phase, "resetting", "the phase is resetting")
    Do $$$AssertEquals(tBody.scenes.%ToJSON(), "[]", "with no scenes though the scene row is held")
    Do $$$AssertEquals(..LastCall(), tLast, "and no call log row was written")
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.ResetDouble).Reset(), "a reset stops at the double's failing step")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 1, "the game is left resetting")
    Set tLast = ..LastCall()
    Do ..Read(.tBody)
    Do $$$AssertEquals(tBody.game.phase, "resetting", "the phase is resetting")
    Do $$$AssertEquals(tBody.scenes.%ToJSON(), "[]", "with no scenes")
    Do $$$AssertEquals(..LastCall(), tLast, "and no call log row was written")
    Do $$$AssertEquals(##class(OcuRush.Engine.TurnLock).Held(), 0, "the turn is given back")
}

/// With the scene item disabled in the running production, the day's scene is not composed: the state is <b>dayStart</b>, the scene is
/// <b>raised</b> with <b>null</b> art, mood, text and options, its issue is <b>open</b> in the product, and its figures are <b>[]</b>.
Method TestASceneNotYetComposedShowsItsStatusAndNoView()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftSceneItem("", "", 0, 1), "the scene item is disabled in the running production")
    Do $$$AssertEquals(..Post("/day/advance", .tAdvance), 200, "the advance is answered 200")
    Do ..Read(.tBody)
    Do $$$AssertEquals(tBody.game.phase, "dayStart", "the phase is dayStart")
    Set tScene = tBody.scenes.%Get(0)
    Do $$$AssertEquals(tScene.status, "raised", "the scene is raised")
    Do $$$AssertEquals(tScene.%GetTypeOf("art") _ "|" _ tScene.%GetTypeOf("mood") _ "|" _ tScene.%GetTypeOf("text") _ "|" _ tScene.%GetTypeOf("options"), "null|null|null|null", "its art, mood, text and options are null")
    Do $$$AssertEquals(tScene.real.issue.status, "open", "its issue is open in the product")
    Do $$$AssertEquals(tScene.real.figures.%ToJSON(), "[]", "and it has no figures")
    Do $$$AssertEquals(tScene.decision.%ToJSON(), "{""status"":null,""productStatus"":null,""outcome"":null}", "the decision's members are null")
}

/// A day whose one scene was set <b>failed</b> with the words of <parameter>OcuRush.Engine.Advance.FAILEDTEXT</parameter> is the phase
/// <b>outcome</b> and shows the scene <b>failed</b> with those words; with the game row put at the season's last day, the phase is
/// <b>seasonEnd</b> and there are no scenes.
Method TestAFailedSceneMakesTheDayAnOutcomeAndTheLastDayTheSeasonEnd()
{
    Do $$$AssertEquals(..Post("/day/advance", .tAdvance), 200, "the advance is answered 200")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'failed', Message = ?", ##class(OcuRush.Engine.Advance).#FAILEDTEXT)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the day's one scene is set failed")
    Do ..Read(.tBody)
    Do $$$AssertEquals(tBody.game.phase, "outcome", "the phase is outcome")
    Do $$$AssertEquals(tBody.scenes.%Size(), 1, "the failed scene is listed")
    Do $$$AssertEquals(tBody.scenes.%Get(0).status _ "|" _ tBody.scenes.%Get(0).message, "failed|" _ ##class(OcuRush.Engine.Advance).#FAILEDTEXT, "with its status and the words")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Day = 3")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game row is put at the season's last day")
    Do ..Read(.tBody)
    Do $$$AssertEquals(tBody.game.phase _ "|" _ tBody.game.day, "seasonEnd|3", "the phase is seasonEnd")
    Do $$$AssertEquals(tBody.scenes.%ToJSON(), "[]", "and the last day has no scenes")
}

/// When the product no longer holds the ready scene's issue (deleted over the data API), the state keeps the issue's uid with a
/// <b>null</b> status and KPI, and <b>real.kpi</b> is <b>null</b>.
Method TestAGoneIssueShowsNoStatusAndNoKpi()
{
    Set tUid = ..ReadyScene(.tBody)
    Set tIssue = ..StoredView(tUid)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("issues", tIssue), "the issue is deleted in the product")
    Do ..Read(.tBody)
    Set tReal = tBody.scenes.%Get(0).real
    Do $$$AssertEquals(tReal.issue.%ToJSON(), "{""uid"":""" _ tIssue _ """,""status"":null,""kpi"":null}", "the issue keeps its uid and has no status and no KPI")
    Do $$$AssertEquals(tReal.%GetTypeOf("kpi"), "null", "and the scene has no KPI")
}

/// With no game row, <b>GET /state</b> is 409 <b>no-game</b> with its words, changes nothing and gives the turn back.
Method TestTheStateWithNoGameIsRefusedNoGame()
{
    Do ##class(OcuRush.Store.Game).%KillExtent()
    Set tState = ..State()
    Set tStatus = ..Get("/state", .tBody)
    Do $$$AssertEquals(tStatus, 409, "the state is answered 409")
    Do $$$AssertEquals($Select($IsObject(tBody): tBody.%ToJSON(), 1: tBody), "{""error"":{""code"":""no-game"",""message"":""There is no game yet.""}}", "with no-game and its words")
    Do $$$AssertEquals(..State(), tState, "and changes nothing")
    Do $$$AssertEquals(##class(OcuRush.Engine.TurnLock).Held(), 0, "and the turn is given back")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the game is reset")
}

/// While another process holds the turn, <b>GET /state</b> is 409 <b>busy</b> after about 5 seconds and changes nothing, and a request under an
/// application set up like <b>/ocurush/api</b> that reads the state through <class>OcuRush.Engine.Turn</class> is refused <b>busy</b> with
/// the roles it had before; once the holder lets go, that request reads the state (phase <b>dayStart</b>), its roles after the call are the
/// roles before, it did not hold the engine role before, and it cannot write the product's database nor read the credential database
/// afterwards (AD-13).
Method TestTheStateWaitsItsTurnAndHoldsTheEngineRoleForThatCallOnly()
{
    Do $$$AssertStatusOK(##class(OcuRush.Test.WorldLock).StartHolder("OcuRush.Engine.TurnLock"), "another process holds the turn")
    If $Get(^OcuRush.Test.WorldLock) '= "held" Return
    Set tState = ..State()
    Set tStatus = ..Get("/state", .tBody, .tMs)
    Do $$$AssertEquals(tStatus, 409, "the state is answered 409")
    Do $$$AssertEquals($Select($IsObject(tBody): tBody.%ToJSON(), 1: tBody), ..#BUSY, "with busy and its words")
    Do $$$AssertTrue((tMs >= 4500) && (tMs < 10000), "after about 5 seconds: " _ tMs _ " ms")
    Do $$$AssertEquals(..State(), tState, "and the run and the game are unchanged")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged), "the probe application is made like /ocurush/api")
    Do $$$AssertEquals(..Request("GET", ..#PROBEAPP _ "/engine/state", .tAnswer), 200, "the probe is answered 200")
    Do $$$AssertTrue($IsObject(tAnswer) && (tAnswer.refusal = "busy"), "a state read under the request is refused busy: " _ $Select($IsObject(tAnswer): tAnswer.%ToJSON(), 1: ""))
    If $IsObject(tAnswer) {
        Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "the refused request's roles after the call are the roles before: " _ tAnswer.rolesAfter)
        Do $$$AssertEquals(tAnswer.canWriteAfter, 0, "and it cannot write the product's database after the call")
    }
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Do $$$AssertEquals(..Request("GET", ..#PROBEAPP _ "/engine/state", .tAnswer), 200, "once the holder let go, the probe is answered 200")
    Do $$$AssertTrue($IsObject(tAnswer) && tAnswer.ok && (tAnswer.refusal = ""), "the state was read under the request: " _ $Select($IsObject(tAnswer): tAnswer.%ToJSON(), 1: ""))
    If $IsObject(tAnswer) {
        Do $$$AssertEquals(tAnswer.phase, "dayStart", "and it is the state of the new game")
        Do $$$AssertTrue((","_tAnswer.rolesBefore_",") [ ",OcuRushPlayer,", "the request held the player role: " _ tAnswer.rolesBefore)
        Do $$$AssertNotTrue((","_tAnswer.rolesBefore_",") [ (","_##class(OcuRush.Product.Security).#ENGINEROLE_","), "and not the engine role: " _ tAnswer.rolesBefore)
        Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "its roles after the call are the roles before")
        Do $$$AssertEquals(tAnswer.canWriteAfter, 0, "it cannot write the product's database after the call")
        Do $$$AssertEquals(tAnswer.credentialAfter, 0, "it cannot read the credential database after the call")
    }
    Do $$$AssertEquals(##class(OcuRush.Product.Security).RoleResources(##class(OcuRush.Product.Security).#PLAYERROLE), "%DB_SC:R", "the player role still holds exactly %DB_SC:R")
}

}
