/// Pins <b>GET /ocurush/api/state</b> (<class>OcuRush.Api.Game</class>, AD-8, AD-9, AD-13, AD-16, AD-17) with real HTTP on an installed
/// instance whose active season is <b>fixture-3day</b>, sent with no credentials to the instance's web server, so that
/// <class>OcuRush.Api.Game</class> consumes <class>OcuRush.Engine.Turn</class>, which consumes <method>OcuRush.Engine.Advance.Settle</method>,
/// <class>OcuRush.Engine.State</class> and the product gateway. The tests show a ready scene whose reply fits
/// <b>tests/contract/state-shape.json</b> and holds the product's issue, KPI value and thresholds, the figures and the call log rows (and
/// that further reads add none to the scene's calls or the day's), every scene ready through the state alone within 2 seconds of an
/// advance, day 0 and a stopped reset (no product call), a scene not composed yet, a failed scene and the last day, an issue the
/// product no longer holds, the refusal <b>no-game</b>, and the turn the route waits for and the engine role it holds for that call
/// only; the day settled by the state alone (a scene the product never takes up fails after 10 seconds); the scenes of a day in the order of their
/// ids with each KPI read once; and the route's one method and no cookie (QA); a day still raising, read without a product call or a rerun
/// of phase 2 (review). Each test starts from a reset game. It resets and starts games, so it runs only on a throwaway stack.
Class OcuRush.Test.State Extends OcuRush.Test.ApiCase
{

/// The words of the refusal <b>busy</b> as the route answers it.
Parameter BUSY = "{""error"":{""code"":""busy"",""message"":""Another change to the game is still running; try again in a moment.""}}";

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
/// KPI raise), <b>seat</b>, <b>board</b> and <b>result</b> are null, and the day has the humidity scene beside it, with the state's <b>weather</b>. Two more reads leave both call lists as they were and add call log rows
/// that carry the run alone.
Method TestTheStateOfAReadySceneMatchesTheContract()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tBody)
    Set tIssue = ..StoredView(tUid, .tView)
    Do $$$AssertEquals(tBody.game.%ToJSON(), "{""season"":""" _ ..#SEASON _ """,""day"":1,""date"":""2026-12-14"",""phase"":""scenes""}", "the game is at day 1 in the phase scenes")
    Do $$$AssertEquals(tBody.%GetTypeOf("seat") _ "|" _ tBody.seat.status _ "|" _ tBody.%GetTypeOf("board") _ "|" _ tBody.%GetTypeOf("result"), "object|seated|null|null", "the seat is the seated visitor's, and board and result are null")
    Do $$$AssertEquals(tBody.scenes.%Size(), 2, "the day has two scenes, the expiry scene and the humidity scene")
    Do $$$AssertEquals(tBody.scenes.%Get(1).kind _ "|" _ tBody.scenes.%Get(1).status, "humidity|ready", "the second is the humidity scene, ready")
    Do $$$AssertEquals(tBody.weather.%GetTypeOf("damp") _ "|" _ tBody.weather.peakHumidity _ "|" _ tBody.weather.date, "boolean|93|2026-12-14", "the state's weather is the day's reading under the season's line")
    Set tScene = tBody.scenes.%Get(0)
    Do $$$AssertEquals(tScene.id _ "|" _ tScene.kind _ "|" _ tScene.status _ "|" _ tScene.message, tUid _ "|expiry|ready|", "the first scene is the day's expiry scene, ready, with no message")
    Do $$$AssertEquals(tScene.real.%GetTypeOf("weather"), "null", "it has no weather block")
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
    Do $$$AssertEquals(tScene.decision.%ToJSON(), "{""status"":null,""productStatus"":null,""outcome"":null,""option"":null}", "the decision's members are null")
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
    Set tLabels = 0, tIter = tReal.figures.%GetIterator()
    While tIter.%GetNext(, .tFigure) {
        If tFigure.label = ##class(OcuRush.Engine.Composer).Label("expiry", tFigure.slot) Set tLabels = tLabels + 1
    }
    Do $$$AssertEquals(tLabels, tReal.figures.%Size(), "each figure carries the server's label of its slot")
    $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
    Do $$$AssertEquals(tReal.rules.%ToJSON(), ##class(OcuRush.Engine.Composer).Rules("expiry", tSeason.rules).%ToJSON(), "the game rules are the composer's for the kind and the season's rules")
    Do $$$AssertEquals(tReal.rules.%Get(0).id _ "|" _ tReal.rules.%Get(1).id, "good-stock|expiring-lot", "the expiry scene states its two rules")
    Do $$$AssertTrue(tReal.rules.%Get(0).text [ ##class(OcuRush.Engine.Lots).#MINDAYS, "and the good-stock rule holds the engine's days: " _ tReal.rules.%Get(0).text)
    Do $$$AssertEquals(tBody.scenes.%Get(1).real.rules.%Get(1).id _ "|" _ tBody.scenes.%Get(1).real.rules.%Get(1).text, "damp-day|A day is damp when its peak humidity is " _ tSeason.rules.humidity.threshold _ "% or more.", "the humidity scene states the season's damp-air line")
    Do $$$AssertTrue('tReal.kpi.%IsDefined("asOf"), "no figure or KPI of the game is marked, so the KPI has no asOf")
    Do $$$AssertEquals(tReal.calls.%ToJSON(), ..CallRows(tRun, 1, tUid), "the scene's calls are the scene's call log rows")
    Do $$$AssertEquals(tReal.dayCalls.%ToJSON(), ..CallRows(tRun, 1, "", 1), "the day's calls are the day's rows that belong to no scene of the day")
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
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord(##class(OcuRush.Engine.Weather).#READINGS, ##class(OcuRush.Engine.Weather).Uid(tRun, 1), {"run": (tRun)}), "the day's weather reading is deleted through the gateway")
    Do ..Read(.tGone)
    Do $$$AssertEquals(tGone.%GetTypeOf("weather") _ "|" _ tGone.game.phase _ "|" _ tGone.scenes.%Size(), "null|scenes|2", "with no reading for the day the state is still answered, with weather null and the scenes as they were")
}

/// A day advanced through the route and then only <b>GET /state</b> every 0.25 second, with the elapsed-time counter read from just before the
/// advance: every scene of the day is ready, and the state says so, at most 4 seconds (AD-17's gate limit) after the advance started: the product starts one
/// analysis for each poll of its queue, so the day's second scene is ready a second after its first. Nothing but the state
/// route settles the day, and the store holds the scenes ready.
Method TestEverySceneIsReadyThroughTheStateWithinTwoSeconds()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tStart = ##class(OcuRush.Test.Scene).Seconds()
    Do ..AdvanceDay(.tAdvance)
    Set tReady = 0
    For i = 1:1:40 {
        Do ..Read(.tBody)
        Set tReady = 0
        If $IsObject(tBody) && $IsObject(tBody.%Get("scenes")) && (tBody.scenes.%Size() > 0) {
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
    Do $$$AssertTrue(tSeconds <= 4, "at most 4 seconds after the advance started: " _ tSeconds)
    Do $$$AssertEquals(tBody.game.phase, "scenes", "the phase is scenes")
    Do $$$AssertEquals(##class(OcuRush.Store.Scene).SceneIdIdxOpen("OCR-" _ tRun _ "-D1-expiry-1").Status _ "|" _ ##class(OcuRush.Store.Scene).SceneIdIdxOpen("OCR-" _ tRun _ "-D1-humidity-1").Status, "ready|ready", "and the store holds the two scenes ready")
}

/// A new game's state is day 0 (<b>dayStart</b>, the season's day-zero date, no scenes) and fits the shape file. While the game is
/// <b>resetting</b>, with a scene row of the day still held or after a reset that stopped, the state is 200 with the phase <b>resetting</b>
/// and no scenes, no board and no result (though the store holds a board of the day), and no call log row is written (no product call is made).
Method TestTheStateAtDayZeroAndDuringAStoppedReset()
{
    Do ..Read(.tBody)
    Do $$$AssertEquals(tBody.game.%ToJSON(), "{""season"":""" _ ..#SEASON _ """,""day"":0,""date"":""2026-12-11"",""phase"":""dayStart""}", "the new game is at day 0 in the phase dayStart")
    Do $$$AssertEquals(tBody.scenes.%ToJSON(), "[]", "with no scenes")
    Do $$$AssertEquals(tBody.%GetTypeOf("seat") _ "|" _ tBody.seat.status _ "|" _ tBody.%GetTypeOf("board") _ "|" _ tBody.%GetTypeOf("result") _ "|" _ tBody.%GetTypeOf("weather") _ "|" _ tBody.%GetTypeOf("overnight"), "object|seated|null|null|null|null", "and the seat is the seated visitor's, and board, result, weather and overnight are null")
    Do ..ReadyScene(.tReady)
    Do $$$AssertEquals(tReady.scenes.%Size(), 2, "an advanced day holds its two scenes")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is marked resetting while the day's scene row is still held")
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ##class(OcuRush.Store.Board).Keep(tRun, 1, {"day": 1, "date": "2026-12-14", "figures": []}, {"season": (..#SEASON), "lines": [], "figures": []})
    Do $$$AssertEquals(##class(OcuRush.Store.Board).Has(tRun, 1), 1, "a board and a result of the day are kept")
    Set tLast = ..LastCall()
    Do ..Read(.tBody)
    Do $$$AssertEquals(tBody.game.phase, "resetting", "the phase is resetting")
    Do $$$AssertEquals(tBody.scenes.%ToJSON(), "[]", "with no scenes though the scene row is held")
    Do $$$AssertEquals(tBody.%GetTypeOf("weather") _ "|" _ tBody.%GetTypeOf("overnight"), "null|null", "and no weather and no overnight")
    Do $$$AssertEquals(tBody.%GetTypeOf("board") _ "|" _ tBody.%GetTypeOf("result"), "null|null", "and no board and no result though the store holds them")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.Board WHERE Run = ?", tRun)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the kept board is removed")
    Do $$$AssertEquals(..LastCall(), tLast, "and no call log row was written")
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.ResetDouble).Reset(), "a reset stops at the double's failing step")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 1, "the game is left resetting")
    Set tLast = ..LastCall()
    Do ..Read(.tBody)
    Do $$$AssertEquals(tBody.game.phase, "resetting", "the phase is resetting")
    Do $$$AssertEquals(tBody.scenes.%ToJSON(), "[]", "with no scenes")
    Do $$$AssertEquals(..LastCall(), tLast, "and no call log row was written")
    Do $$$AssertEquals(..TurnFree(), 1, "the turn is given back")
}

/// The state carries the install profile's dashboard link as the config stores it (AD-18): <b>dashboard</b> is the link, a path, for the <b>local</b> profile and <b>null</b> for the
/// <b>demo</b> and <b>test</b> profiles, over HTTP (<method>Read</method> checks that the state fits the shape file). The link the install stored is put back after the test.
Method TestTheStateCarriesTheProfilesDashboardLink()
{
    Set tKept = ##class(OcuRush.Engine.Config).DashboardLink(), tFault = ""
    Try {
        For tProfile = "local", "demo", "test" {
            Do ##class(OcuRush.Engine.Config).StoreDashboard(tProfile, ##class(OcuRush.BI.Dashboard).#LINK)
            Do ..Read(.tBody)
            If tProfile = "local" {
                Do $$$AssertEquals(tBody.%GetTypeOf("dashboard") _ "|" _ tBody.dashboard, "string|" _ ##class(OcuRush.BI.Dashboard).#LINK, "the local profile's state carries the dashboard's link")
            } Else {
                Do $$$AssertEquals(tBody.%GetTypeOf("dashboard"), "null", "the " _ tProfile _ " profile's state carries no link")
            }
        }
    } Catch ex {
        Set tFault = ex.DisplayString()
    }
    Do ##class(OcuRush.Engine.Config).Put("dashboardLink", tKept)
    Do $$$AssertEquals(tFault, "", "the test ran to its end")
}

/// A day that phase 2 left <b>raising</b>, with its scene <b>raising</b> and no issue yet (set by SQL on a day whose scene was ready): the
/// state is <b>dayStart</b> and shows the scene <b>raising</b> with a <b>null</b> issue and KPI, the read asks the product nothing, and the
/// game is still <b>raising</b> after it (a read of the state does not rerun phase 2, AD-2).
Method TestADayStillRaisingIsDayStartAndTheReadRaisesNothing()
{
    Do ..ReadyScene(.tReady)
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'raising'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is put back to raising")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'raising', IssueId = NULL")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 2, "and the day's two scenes to raising with no issue")
    Set tLast = ..LastCall()
    Do ..Read(.tBody)
    Do $$$AssertEquals(tBody.game.phase, "dayStart", "the phase is dayStart")
    Set tScene = tBody.scenes.%Get(0)
    Do $$$AssertEquals(tScene.status _ "|" _ tScene.real.%GetTypeOf("issue") _ "|" _ tScene.real.%GetTypeOf("kpi"), "raising|null|null", "the scene is raising with no issue and no KPI")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*), SUM(CASE WHEN Path LIKE '%humidityreadings/%' THEN 1 ELSE 0 END) FROM OcuRush_Store.CallLog WHERE ID > ?", tLast)
    Do tRS.%Next()
    Do $$$AssertEquals(+tRS.%GetData(1) _ "|" _ +tRS.%GetData(2), "1|1", "the read asked the product only for the day's weather reading")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Status FROM OcuRush_Store.Game")
    Do tRS.%Next()
    Do $$$AssertEquals(tRS.%GetData(1), "raising", "and the game is still raising")
}

/// With the scene item disabled in the running production, the day's scene is not composed: the state is <b>dayStart</b>, the scene is
/// <b>raised</b> with <b>null</b> art, mood, text and options, its issue is <b>open</b> in the product, and its figures are <b>[]</b>.
Method TestASceneNotYetComposedShowsItsStatusAndNoView()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftSceneItem("", "", 0, 1), "the scene item is disabled in the running production")
    Do ..AdvanceDay(.tAdvance)
    Do ..Read(.tBody)
    Do $$$AssertEquals(tBody.game.phase, "dayStart", "the phase is dayStart")
    Set tScene = tBody.scenes.%Get(0)
    Do $$$AssertEquals(tScene.status, "raised", "the scene is raised")
    Do $$$AssertEquals(tScene.%GetTypeOf("art") _ "|" _ tScene.%GetTypeOf("mood") _ "|" _ tScene.%GetTypeOf("text") _ "|" _ tScene.%GetTypeOf("options"), "null|null|null|null", "its art, mood, text and options are null")
    Do $$$AssertEquals(tScene.real.issue.status, "open", "its issue is open in the product")
    Do $$$AssertEquals(tScene.real.figures.%ToJSON(), "[]", "and it has no figures")
    $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
    Do $$$AssertEquals(tScene.real.rules.%ToJSON(), ##class(OcuRush.Engine.Composer).Rules(tScene.kind, tSeason.rules).%ToJSON(), "its game rules are there before its view is written")
    Do $$$AssertTrue(tScene.real.rules.%Size() > 0, "and there are some")
    Do $$$AssertEquals(tScene.decision.%ToJSON(), "{""status"":null,""productStatus"":null,""outcome"":null,""option"":null}", "the decision's members are null")
}

/// A day whose scenes were set <b>failed</b> with the words of <parameter>OcuRush.Engine.Advance.FAILEDTEXT</parameter> is the phase
/// <b>outcome</b> and shows the scene <b>failed</b> with those words; with the game row put at the season's last day, the phase is
/// <b>seasonEnd</b> and there are no scenes; and when a ledger line of an account the board has no label for makes the board of that last day fail, the state
/// and a close are still answered (200, OK) in the phase <b>seasonEnd</b> with <b>board</b> and <b>result</b> null, and the failures are counted.
Method TestAFailedSceneMakesTheDayAnOutcomeAndTheLastDayTheSeasonEnd()
{
    Do ..AdvanceDay(.tAdvance)
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'failed', Message = ?", ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#FAILEDTEXT))
    Do $$$AssertEquals(tRS.%ROWCOUNT, 2, "the day's two scenes are set failed")
    Do ..Read(.tBody)
    Do $$$AssertEquals(tBody.game.phase, "outcome", "the phase is outcome")
    Do $$$AssertEquals(tBody.scenes.%Size(), 2, "the failed scenes are listed")
    Do $$$AssertEquals(tBody.scenes.%Get(0).status _ "|" _ tBody.scenes.%Get(0).message, "failed|" _ ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#FAILEDTEXT), "with its status and the words")
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tUid = "OCR-" _ tRun _ "-D1-unlabeled-L1"
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).InsertLedger(tUid, tRun, 1, tBody.game.date, tBody.scenes.%Get(0).id, "unlabeled", "unlabeled", "unlabeled", 1, "", "{}"), "a ledger line of an account the board has no label for is written")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Day = 3")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game row is put at the season's last day")
    Do ..Read(.tBody)
    Do $$$AssertEquals(tBody.game.phase _ "|" _ tBody.game.day, "seasonEnd|3", "the phase is seasonEnd")
    Do $$$AssertEquals(tBody.scenes.%ToJSON(), "[]", "and the last day has no scenes")
    Do $$$AssertEquals(tBody.%GetTypeOf("board") _ "|" _ tBody.%GetTypeOf("result"), "null|null", "the board and the result of a last day whose board cannot be made are null")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Board).Close(), "a close of that day is OK")
    Do ..Read(.tBody)
    Do $$$AssertEquals(tBody.game.phase _ "|" _ tBody.%GetTypeOf("board") _ "|" _ tBody.%GetTypeOf("result"), "seasonEnd|null|null", "and the state is still the season end with no board and no result")
    Do $$$AssertEquals(##class(OcuRush.Store.BoardFailure).Count(tRun, 3), 3, "three failures are counted for day 3")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("rushledgers", tUid, {"run": (tRun)}), "the line is deleted")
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
    Do $$$AssertEquals(..TurnFree(), 1, "and the turn is given back")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the game is reset")
}

/// While another process holds the turn, <b>GET /state</b> is 409 <b>busy</b> after about 5 seconds and changes nothing, and a request under an
/// application set up like <b>/ocurush/api</b> that reads the state through <class>OcuRush.Engine.Turn</class> is refused <b>busy</b> with
/// the roles it had before; once the holder lets go and a day is advanced, that request reads the state of day 1, which settles the day and
/// asks the product through the gateway (its call log rows carry the run alone), its roles after the call are the roles before, it did not
/// hold the engine role before, and it cannot write the product's database nor read the credential database afterwards (AD-13).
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
    Do ..AdvanceDay(.tAdvance)
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tLast = ..LastCall()
    Do $$$AssertEquals(..Request("GET", ..#PROBEAPP _ "/engine/state", .tAnswer), 200, "once the holder let go and a day was advanced, the probe is answered 200")
    Do $$$AssertTrue($IsObject(tAnswer) && tAnswer.ok && (tAnswer.refusal = ""), "the state was read under the request: " _ $Select($IsObject(tAnswer): tAnswer.%ToJSON(), 1: ""))
    Set tAfter = ..CallsAfter(tLast, tRun)
    Do $$$AssertTrue($Piece(tAfter, "|", 2) > 0, "and the read asked the product through the gateway: " _ tAfter)
    If $IsObject(tAnswer) {
        Do $$$AssertTrue((tAnswer.phase = "dayStart") || (tAnswer.phase = "scenes"), "and it is the state of day 1: " _ tAnswer.phase)
        Do $$$AssertTrue((","_tAnswer.rolesBefore_",") [ ",OcuRushPlayer,", "the request held the player role: " _ tAnswer.rolesBefore)
        Do $$$AssertNotTrue((","_tAnswer.rolesBefore_",") [ (","_##class(OcuRush.Product.Security).#ENGINEROLE_","), "and not the engine role: " _ tAnswer.rolesBefore)
        Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "its roles after the call are the roles before")
        Do $$$AssertEquals(tAnswer.canWriteAfter, 0, "it cannot write the product's database after the call")
        Do $$$AssertEquals(tAnswer.credentialAfter, 0, "it cannot read the credential database after the call")
    }
    Do $$$AssertEquals(##class(OcuRush.Product.Security).RoleResources(##class(OcuRush.Product.Security).#PLAYERROLE), "%DB_SC:R", "the player role still holds exactly %DB_SC:R")
}

/// With the scene item disabled the product never takes the day's issue up, and nothing but <b>GET /state</b> settles the day: the first
/// read finds the scene <b>raised</b>, and reads every second after it find the scene <b>failed</b> once the 10 seconds of the advance
/// are over (timed from just before the advance), with the plain words of <parameter>OcuRush.Engine.Advance.FAILEDTEXT</parameter>, the phase <b>outcome</b> (docs/api.md: "one
/// whose issue did not get there within 10 seconds becomes failed"). The scene's calls hold the settling reads of the issue, and its issue
/// is still <b>open</b> in the product.
Method TestASceneTheProductNeverTakesUpFailsThroughTheStateAfterTenSeconds()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftSceneItem("", "", 0, 1), "the scene item is disabled in the running production")
    Set tStart = ##class(OcuRush.Test.Scene).Seconds()
    Do ..AdvanceDay(.tAdvance)
    Do ..Read(.tBody)
    Do $$$AssertEquals(tBody.scenes.%Get(0).status, "raised", "the first read finds the scene raised")
    Do $$$AssertEquals(tBody.game.phase, "dayStart", "in the phase dayStart")
    Set tPolls = 0
    For i = 1:1:20 {
        Hang 1
        Do ..Read(.tBody)
        Set tPolls = i
        If $IsObject(tBody) && $IsObject(tBody.%Get("scenes")) && $IsObject(tBody.scenes.%Get(0)) && (tBody.scenes.%Get(0).status = "failed") Quit
    }
    Set tSeconds = ##class(OcuRush.Test.Scene).Seconds() - tStart
    Set tScene = tBody.scenes.%Get(0)
    Do $$$AssertEquals(tScene.status, "failed", "the scene is failed through the state after " _ tPolls _ " more reads")
    Do $$$AssertTrue(tSeconds >= 10, "and not before 10 seconds had passed since the advance started: " _ tSeconds)
    Do $$$AssertEquals(tScene.message, ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#FAILEDTEXT), "with the plain words")
    Do $$$AssertEquals(tBody.game.phase, "outcome", "and the day is the phase outcome")
    Do $$$AssertEquals(tScene.real.issue.status, "open", "the issue is still open in the product")
    Do $$$AssertTrue(tScene.real.calls.%ToJSON() [ "uid=", "the scene's calls hold the settling reads of its issue: " _ tScene.real.calls.%ToJSON())
}

/// Every scene of the day is listed in the order of its id, whatever order the rows were written in, and a KPI that several scenes name is read
/// from the product once for the request: with the ready scene and two more rows of the day (ids that sort before and after it, written in the
/// other order, each naming the same issue), the state lists <b>-0</b>, <b>-1</b>, <b>-2</b> in that order, the phase is <b>scenes</b>, and the
/// call log holds one read of the KPI's value, one of its definition and one read of the issue list for each of the three scenes for the request, and one more
/// for the day's humidity scene, which names another KPI and is listed last.
Method TestEachSceneOfTheDayIsListedInIdOrderAndEachKpiIsReadOnce()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tBody)
    Set tIssue = ..StoredView(tUid)
    Set tPrefix = $Piece(tUid, "-", 1, 4) _ "-"
    For tN = 2, 0 {
        Set tRow = ##class(OcuRush.Store.Scene).%New()
        Set tRow.SceneId = tPrefix _ tN, tRow.ContentId = "scratch", tRow.Kind = "expiry", tRow.Run = tRun, tRow.Day = 1, tRow.IssueId = tIssue, tRow.Status = "failed", tRow.Message = "scratch " _ tN
        Do $$$AssertStatusOK(tRow.%Save(), "the scene row " _ tN _ " is written")
        Kill tRow
    }
    Set tLast = ..LastCall()
    Do ..Read(.tBody)
    Set tIds = ""
    Set tIter = tBody.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        Set tIds = tIds _ $Select(tIds = "": "", 1: ",") _ $Piece(tScene.id, "-", 5) _ ":" _ tScene.status
        Do $$$AssertEquals(tScene.real.kpi.name _ "|" _ tScene.real.kpi.value, $Select(tScene.kind = "humidity": "OcuRushHumidity|1", 1: "OcuRushExpiry|1"), "scene " _ tScene.id _ " shows the KPI and its value")
    }
    Do $$$AssertEquals(tIds, "0:failed,1:ready,2:failed,1:ready", "the scenes are listed in the order of their ids with their statuses, the humidity scene last")
    Do $$$AssertEquals(tBody.game.phase, "scenes", "and the phase is scenes")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT SUM(CASE WHEN Path LIKE '%kpi/values/OcuRushExpiry' THEN 1 ELSE 0 END), SUM(CASE WHEN Path LIKE '%kpi/definitions/OcuRushExpiry' THEN 1 ELSE 0 END), SUM(CASE WHEN Path LIKE '%scdata/v1/issues?%uid=%' THEN 1 ELSE 0 END) FROM OcuRush_Store.CallLog WHERE ID > ? AND Run = ?", tLast, tRun)
    Do tRS.%Next()
    Set tCounts = +tRS.%GetData(1) _ "|" _ +tRS.%GetData(2) _ "|" _ +tRS.%GetData(3)
    Do $$$AssertEquals(tCounts, "1|1|4", "the request read the expiry KPI's value once and its definition once, and the issue of each of the four scenes: " _ tCounts)
}

/// <b>GET /state</b> is the only method the route takes: <b>POST</b>, <b>PUT</b>, <b>PATCH</b> and <b>DELETE</b> to it are 405
/// <b>method-not-allowed</b> with the plain words of docs/api.md, a path under it is 404 <b>not-found</b>, and the answer to the <b>GET</b> sets no
/// cookie (the routes "hold no session and set no cookie") and is the same when the request carries a body that is not JSON (no route reads one).
Method TestTheStateRouteTakesOnlyGetAndSetsNoCookie()
{
    Set tRefused = "{""error"":{""code"":""method-not-allowed"",""message"":""This route does not take that method.""}}"
    For tVerb = "POST", "PUT", "PATCH", "DELETE" {
        Set tStatus = ..Request(tVerb, ..#API _ "/state", .tBody)
        Do $$$AssertEquals(tStatus, 405, tVerb _ " /state is answered 405")
        Do $$$AssertEquals($Select($IsObject(tBody): tBody.%ToJSON(), 1: tBody), tRefused, "with the plain words")
    }
    Set tStatus = ..Request("GET", ..#API _ "/state/extra", .tBody)
    Do $$$AssertEquals(tStatus, 404, "GET /state/extra is answered 404")
    Do $$$AssertEquals($Select($IsObject(tBody): tBody.%ToJSON(), 1: tBody), "{""error"":{""code"":""not-found"",""message"":""There is no such route.""}}", "with the plain words")
    Set tStatus = ..Request("GET", ..#API _ "/state", .tBody, , .tCookie)
    Do $$$AssertEquals(tStatus, 200, "GET /state is answered 200")
    If tStatus = 200 Do ..AssertFits(tBody)
    Do $$$AssertEquals(tCookie, "", "and sets no cookie")
    Set tPlain = tBody.%ToJSON()
    Set tStatus = ..Request("GET", ..#API _ "/state", .tBody, "{not json", .tCookie)
    Do $$$AssertEquals(tStatus, 200, "GET /state with a body that is not JSON is answered 200")
    If tStatus = 200 Do ..AssertFits(tBody)
    Do $$$AssertEquals(tCookie, "", "with no cookie")
    Do $$$AssertEquals(tBody.%ToJSON(), tPlain, "and the same state")
}

}
