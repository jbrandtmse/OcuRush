/// The state of the game as the page reads it (AD-8, AD-9): <method>Read</method> builds
/// <b>{seat, game: {season, day, date, phase}, scenes, board, result, weather, overnight, dashboard}</b> from the store and, for each scene, its <b>real</b> block
/// from the product through the gateway. <b>seat</b> is the visitor's seat view <b>{status, position}</b> that the gate gave (<var>seat</var> of <method>Read</method>), and <b>null</b> for an in-process read that gives none. <b>board</b> is the kept board of the game day (<class>OcuRush.Store.Board</class>, made by <method>OcuRush.Engine.Board.Close</method>
/// when every scene of the day was settled) and <b>result</b> the kept result of the season's last day; each is <b>null</b> at day 0, while the game is <b>resetting</b> and until it is made, and for good when
/// the board of the day could not be made (<method>OcuRush.Engine.Board.Close</method> counts the failure and tries a limited number of times; the phase of a settled day is still <b>outcome</b> or <b>seasonEnd</b>). <b>weather</b> is the game day's weather as
/// <method>OcuRush.Engine.Humidity.Day</method> makes it from the day's reading (read through the gateway with the run alone as the context): <b>{date, peakHumidity, threshold, damp,
/// mode, source, fetchedAt, peakAt, fallback, text}</b>, and <b>null</b> at day 0, when the day has no reading, while the game is <b>resetting</b>. <b>overnight</b> is
/// <b>null</b> at day 0 and while the game is <b>resetting</b>, else <b>{day, date, consequences}</b> (Story 3.4): the game day and date and the overnight entries of the
/// consequences that earlier choices set for the day and phase 1 applied (<method>OcuRush.Store.Consequence.Overnight</method>), <b>[]</b> when none came back. <b>dashboard</b> is the
/// install profile's dashboard link (<method>OcuRush.Engine.Config.DashboardLink</method>), a path on the instance's web port, and <b>null</b> when the profile stores none. A scene is
/// <b>{id, kind, status, message, art, mood, text: {situation, stakes, recommendation}, options: [{id, letter, label}], decision:
/// {status, productStatus, outcome, option}, real: {issue, kpi, figures, rules, calls, dayCalls, weather}}</b>. <b>art</b>, <b>mood</b>, <b>text</b> and
/// <b>options</b> are <b>null</b> until the scene process wrote the view. <b>decision</b> comes from the scene's
/// <class>OcuRush.Store.Decision</class> row (<method>DecisionView</method>): all four members are <b>null</b> while no choice exists,
/// and <b>outcome</b> is <b>null</b> until the choice is applied, then the chosen option's outcome text from the scene's stored view. <b>real.issue</b> is <b>{uid, status, kpi}</b> (<b>null</b> while the
/// scene has no issue; <b>status</b> and <b>kpi</b> <b>null</b> when the product holds no such issue). While the scene's decision has a
/// product status that is neither <b>confirmed</b> nor <b>repaired</b>, the issue is the copy in <class>OcuRush.Store.IssueCache</class>
/// (<b>status</b> and <b>kpi</b> <b>null</b> when there is no row), which follows the status of the issue as <b>OcuRush Choice</b> read it
/// from the product, or as the scene process or the advance's repair noted it closed, and is not read from the product here. <b>real.kpi</b> is <b>{name, value, watchingThreshold,
/// warningThreshold}</b> of the issue's raising KPI (and <b>asOf</b>, the real date, when <class>OcuRush.Install.KpiDefinitions</class> marks the KPI <b>realClock</b>), <b>real.figures</b> are the view's figures as stored
/// (each with its <b>label</b>, and <b>asOf</b> where the composer set it), <b>real.rules</b> the game rules of the scene's kind as <method>OcuRush.Engine.Composer.Rules</method> fills them from the season's rules, <b>{id, text}</b> each, for every scene (also one whose view is not written yet), <b>real.weather</b> the view's weather block (<method>OcuRush.Engine.Humidity.Weather</method>; <b>null</b> for a scene that has none), <b>real.calls</b> the call
/// log rows of the scene's own calls and <b>real.dayCalls</b> those of the day whose event uid is empty or is not a scene of that day (the product reads of a later effect, which carry the uid of the scene that set it, count on the day they run), each <b>{method, path, status,
/// ms}</b> in the order they were written. The class settles nothing, takes no lock, writes nothing of its own and reads the elapsed-time
/// counter once per read (<parameter>COUNTER</parameter>), for AD-3's 15 second rule: a decision still <b>pending</b> that long after it was
/// recorded shows <b>failed</b> (<method>OcuRush.Engine.Choice.DecisionStatus</method>). The turn that calls it (<class>OcuRush.Engine.Turn</class>) holds the turn and has settled the day. Its product reads go through the
/// gateway, which times each one and writes its call log row; they carry the run only (no day, no event uid), so they appear in neither
/// call list.
Class OcuRush.Engine.State Extends %RegisteredObject
{

/// The words of the refusal <b>no-game</b> for a read of the state.
Parameter NOGAMETEXT = "There is no game yet.";

/// The class whose <b>Now</b> is the elapsed-time counter (AD-19), read once per <method>Read</method>.
Parameter COUNTER = "OcuRush.Engine.Advance";

/// The state in <var>state</var> (a dynamic object, whose <b>seat</b> is <var>seat</var> when that is an object; "" when there is no game row). When there is no game row, <var>code</var> is
/// <b>no-game</b> and <var>message</var> <parameter>NOGAMETEXT</parameter>, and the status is OK. The game row and the scenes are read
/// by SQL, never through an object this process may hold. While the game is <b>resetting</b>, the scenes are <b>[]</b>, the board and the result are <b>null</b> and no product
/// call is made. The kept board and result are read from the store, with no product call. Any other failure, including a game status that <method>Phase</method> does not know, is returned as an error.
ClassMethod Read(Output state As %DynamicObject, Output code As %String, Output message As %String, seat As %DynamicObject = "") As %Status
{
    Set state = "", code = "", message = ""
    Try {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT TOP 1 Season, Day, ""Date"", Status FROM OcuRush_Store.Game ORDER BY ID")
        If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the game row failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        If 'tRS.%Next() {
            If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the game row failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
            Set code = "no-game", message = ..#NOGAMETEXT
            Return $$$OK
        }
        Set tSeason = tRS.%GetData(1), tDay = +tRS.%GetData(2), tDate = tRS.%GetData(3), tStatus = tRS.%GetData(4)
        Set tRun = ##class(OcuRush.Engine.Reset).Run()
        Set tScenes = []
        Set tStatuses = ""
        Set tWeather = "", tOvernight = "", tBoard = "", tResult = ""
        If tStatus '= "resetting" {
            $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tActive))
            Set tDayCount = tActive.days.Count()
            Do ..Rows(tRun, tDay, .tRows, .tStatuses)
            Do ..Scenes(tRun, tDay, .tRows, tScenes, $ClassMethod(..#COUNTER, "Now"), tActive.rules)
            $$$ThrowOnError(..Weather(tRun, tDay, tActive.rules.humidity, .tWeather))
            If tDay >= 1 {
                Set tOvernight = {"day": (tDay), "date": (tDate), "consequences": (##class(OcuRush.Store.Consequence).Overnight(tRun, tDay))}
                Do ##class(OcuRush.Store.Board).Read(tRun, tDay, .tBoard, .tResult)
            }
        }
        Set tPhase = ..Phase(tStatus, tDay, +$Get(tDayCount), tStatuses)
        Set tLink = ##class(OcuRush.Engine.Config).DashboardLink()
        Set state = {"seat": null, "game": {"season": (tSeason), "day": (tDay), "date": (tDate), "phase": (tPhase)}, "scenes": (tScenes), "board": null, "result": null, "weather": null, "overnight": null, "dashboard": null}
        If tLink '= "" Set state.dashboard = tLink
        If $IsObject(seat) Set state.seat = seat
        If $IsObject(tWeather) Set state.weather = tWeather
        If $IsObject(tOvernight) Set state.overnight = tOvernight
        If $IsObject(tBoard) Set state.board = tBoard
        If $IsObject(tResult) Set state.result = tResult
    } Catch ex {
        Set state = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The day's weather in <var>weather</var>: <method>OcuRush.Engine.Humidity.Day</method> of the reading of day <var>day</var> of run <var>run</var> (<b>humidityreadings</b>, read with the
/// run alone as the context, so the read is in neither call list) under <var>rule</var>, the season's <b>rules.humidity</b> ("" for none). "" for day 0 and when the product holds no
/// reading for the day (HTTP 404). Any other failure of the read is returned as an error.
ClassMethod Weather(run As %Integer, day As %Integer, rule, Output weather As %DynamicObject) As %Status [ Private ]
{
    Set weather = ""
    If day < 1 Return $$$OK
    Set tSC = ##class(OcuRush.Product.Dataset).GetRecord(##class(OcuRush.Engine.Weather).#READINGS, ##class(OcuRush.Engine.Weather).Uid(run, day), .tReading, {"run": (run)}, .tHttp)
    If $$$ISERR(tSC) {
        If tHttp = 404 Return $$$OK
        Return tSC
    }
    If '$IsObject(tReading) Return $$$OK
    Return ##class(OcuRush.Engine.Humidity).Day(tReading, rule, .weather)
}

/// The decision of a scene as the state shows it: <b>{status, productStatus, outcome, option: {id, letter}}</b> for the decision row
/// that <var>status</var>, <var>productStatus</var>, <var>optionId</var> and <var>letter</var> describe; <b>outcome</b> is
/// <var>outcome</var> (the chosen option's outcome text, a string) only while <var>status</var> is <b>applied</b>, and <b>null</b>
/// otherwise; for an empty <var>optionId</var> (no decision) the four members are <b>null</b>. Pure.
ClassMethod DecisionView(status As %String, productStatus As %String, optionId As %String, letter As %String, outcome As %String = "") As %DynamicObject
{
    If optionId = "" Return {"status": null, "productStatus": null, "outcome": null, "option": null}
    Set tView = {"status": (status), "productStatus": (productStatus), "outcome": null, "option": {"id": (optionId), "letter": (letter)}}
    If status = "applied" Do tView.%Set("outcome", outcome, "string")
    Return tView
}

/// The phase of the game, one of <b>resetting</b>, <b>dayStart</b>, <b>scenes</b>, <b>outcome</b> or <b>seasonEnd</b>, from the game's
/// status <var>gameStatus</var>, its day <var>day</var>, the season's number of days <var>dayCount</var> and the statuses of the day's scenes
/// <var>sceneStatuses</var> (a <b>$List</b>). <b>resetting</b> is <b>resetting</b>; <b>ready</b> (day 0) and <b>raising</b> are
/// <b>dayStart</b>; <b>open</b> is <b>dayStart</b> while a scene is <b>raising</b> or <b>raised</b>, else <b>scenes</b> while a scene is
/// <b>ready</b>, else (every scene <b>failed</b> or <b>applied</b>, or none) <b>seasonEnd</b> from the season's last day on and
/// <b>outcome</b> before it: an <b>applied</b> scene counts like a <b>failed</b> one.
/// Throws a status that names <var>gameStatus</var> when it is none of these. Pure: it reads nothing.
ClassMethod Phase(gameStatus As %String, day As %Integer, dayCount As %Integer, sceneStatuses As %List) As %String
{
    If gameStatus = "resetting" Return "resetting"
    If (gameStatus = "ready") || (gameStatus = "raising") Return "dayStart"
    If gameStatus '= "open" {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "The game status '" _ gameStatus _ "' has no phase."))
    }
    Set tReady = 0
    For i = 1:1:$ListLength(sceneStatuses) {
        Set tStatus = $List(sceneStatuses, i)
        If (tStatus = "raising") || (tStatus = "raised") Return "dayStart"
        If tStatus = "ready" Set tReady = 1
    }
    If tReady Return "scenes"
    Return $Select(day >= dayCount: "seasonEnd", 1: "outcome")
}

/// The scene rows of day <var>day</var> of run <var>run</var> in <var>rows</var>, by number, each a <b>$List</b> of the scene id, the
/// kind, the status, the message, the issue uid, the view text and the scene's decision (the option id, its letter, the decision's
/// status, its product status and the counter when it was recorded, all "" when the scene has none), in <b>SceneId</b> order, and their statuses in
/// <var>statuses</var> (a <b>$List</b>). Read by SQL.
ClassMethod Rows(run As %Integer, day As %Integer, Output rows, Output statuses As %List) [ Private ]
{
    Kill rows
    Set statuses = ""
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT s.SceneId, s.Kind, s.Status, s.Message, s.IssueId, s.""View"", d.OptionId, d.Letter, d.Status, d.ProductStatus, d.ChosenAt FROM OcuRush_Store.Scene s LEFT JOIN OcuRush_Store.Decision d ON d.SceneId = s.SceneId AND d.Run = s.Run WHERE s.Run = ? AND s.Day = ? ORDER BY s.SceneId", run, day)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the scenes of day " _ day _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Set tN = 0
    While tRS.%Next() {
        Set tN = tN + 1
        Set rows(tN) = $ListBuild(tRS.%GetData(1), tRS.%GetData(2), tRS.%GetData(3), tRS.%GetData(4), tRS.%GetData(5), tRS.%GetData(6), tRS.%GetData(7), tRS.%GetData(8), tRS.%GetData(9), tRS.%GetData(10), tRS.%GetData(11))
        Set statuses = statuses _ $ListBuild(tRS.%GetData(3))
    }
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the scenes of day " _ day _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
}

/// Adds the scene of each of <var>rows</var> (see <method>Rows</method>) to <var>scenes</var>, in order, with the counter's reading
/// <var>now</var> and the season's rules <var>rules</var> (<class>OcuRush.Content.Rules</class>), whose game rules each scene states. A KPI is read from the product at most once for all of them, and the
/// day's calls (<method>DayCalls</method>) are read once.
ClassMethod Scenes(run As %Integer, day As %Integer, ByRef rows, scenes As %DynamicArray, now As %Numeric, rules) [ Private ]
{
    Kill tKpis
    Set tDayCalls = ..DayCalls(run, day).%ToJSON()
    Set tN = ""
    For {
        Set tN = $Order(rows(tN), 1, tRow)
        Quit:tN=""
        Do scenes.%Push(..Scene(run, day, tRow, now, .tKpis, rules, tDayCalls))
    }
}

/// The scene of <var>row</var> (a <b>$List</b> as <method>Rows</method> makes it) of day <var>day</var> of run <var>run</var>.
/// <var>now</var> is the counter's reading, which turns a decision still <b>pending</b> 15 seconds after its record into <b>failed</b>.
/// <var>kpis</var> holds the KPIs read so far, by name; <var>rules</var> is the season's rules and <var>dayCalls</var> the JSON text of the day's calls (<method>DayCalls</method>).
ClassMethod Scene(run As %Integer, day As %Integer, row As %List, now As %Numeric, ByRef kpis, rules, dayCalls As %String) As %DynamicObject [ Private ]
{
    Set tId = $List(row, 1), tView = $List(row, 6)
    Set tScene = {"id": (tId), "kind": ($List(row, 2)), "status": ($List(row, 3)), "message": ($List(row, 4)), "art": null, "mood": null, "text": null, "options": null, "decision": null, "real": {}}
    Set tFigures = [], tOutcome = "", tWeatherBlock = ""
    If tView '= "" {
        Set tViewObject = {}.%FromJSON(tView)
        Do tScene.%Set("art", tViewObject.%Get("art"))
        Do tScene.%Set("mood", tViewObject.%Get("mood"))
        Do tScene.%Set("text", {"situation": (tViewObject.%Get("situation")), "stakes": (tViewObject.%Get("stakes")), "recommendation": (tViewObject.%Get("recommendation"))})
        Set tOptions = []
        Set tIter = tViewObject.options.%GetIterator()
        While tIter.%GetNext(, .tOption) {
            Do tOptions.%Push({"id": (tOption.%Get("id")), "letter": (tOption.%Get("letter")), "label": (tOption.%Get("label"))})
            If tOption.%Get("id") = $List(row, 7) Set tOutcome = tOption.%Get("outcome")
        }
        Do tScene.%Set("options", tOptions)
        If $IsObject(tViewObject.%Get("figures")) Set tFigures = tViewObject.figures
        If $IsObject(tViewObject.%Get("weather")) Set tWeatherBlock = tViewObject.weather
    }
    Do tScene.%Set("decision", ..DecisionView(##class(OcuRush.Engine.Choice).DecisionStatus($List(row, 9), $List(row, 11), now), $List(row, 10), $List(row, 7), $List(row, 8), tOutcome))
    Set tContext = {"run": (run)}
    Set tUnconfirmed = ($List(row, 7) '= "") && ($List(row, 10) '= "confirmed") && ($List(row, 10) '= "repaired")
    Set tIssue = $Select(tUnconfirmed: ..CachedIssue($List(row, 5), run), 1: ..Issue($List(row, 5), tContext))
    Set tScene.real = {"issue": null, "kpi": null, "figures": (tFigures), "rules": (##class(OcuRush.Engine.Composer).Rules($List(row, 2), rules)), "calls": (..Calls(run, day, tId)), "dayCalls": ({}.%FromJSON(dayCalls)), "weather": null}
    If $IsObject(tWeatherBlock) Do tScene.real.%Set("weather", tWeatherBlock)
    If $IsObject(tIssue) {
        Do tScene.real.%Set("issue", tIssue)
        If tIssue.%Get("kpi") '= "" Do tScene.real.%Set("kpi", ..Kpi(tIssue.kpi, tContext, .kpis))
    }
    Return tScene
}

/// The issue <var>uid</var> as <b>{uid, status, kpi}</b> from the product's list of issues (a search on its uid), read with
/// <var>context</var>; "" (the scene shows <b>null</b>) for a <var>uid</var> of "". <b>status</b> and <b>kpi</b> are <b>null</b> when the product holds no such issue.
ClassMethod Issue(uid As %String, context As %DynamicObject) As %DynamicObject [ Private ]
{
    If uid = "" Return ""
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("issues", .tFound, 1000, context, {"uid": (uid)}))
    Set tIssue = {"uid": (uid), "status": null, "kpi": null}
    If tFound.%Size() > 0 {
        Do tIssue.%Set("status", tFound.%Get(0).%Get("status"))
        Do tIssue.%Set("kpi", tFound.%Get(0).%Get("triggerObjectId"))
    }
    Return tIssue
}

/// The issue <var>uid</var> as <b>{uid, status, kpi}</b> from the <class>OcuRush.Store.IssueCache</class> row of run <var>run</var>,
/// read by SQL with no product call; the row follows the status of the issue as <b>OcuRush Choice</b> read it from the product, or as the scene process or the advance's repair noted it closed; "" for a <var>uid</var> of "". <b>status</b> and <b>kpi</b> are <b>null</b> when the cache holds no row.
ClassMethod CachedIssue(uid As %String, run As %Integer) As %DynamicObject [ Private ]
{
    If uid = "" Return ""
    Set tIssue = {"uid": (uid), "status": null, "kpi": null}
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Status, Kpi FROM OcuRush_Store.IssueCache WHERE IssueId = ? AND Run = ?", uid, run)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the issue cache failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    If tRS.%Next() {
        Do tIssue.%Set("status", tRS.%GetData(1))
        Do tIssue.%Set("kpi", tRS.%GetData(2))
    }
    Return tIssue
}

/// The KPI <var>name</var> as <b>{name, value, watchingThreshold, warningThreshold}</b> (and <b>asOf</b>, the real date, when the KPI's entry in <class>OcuRush.Install.KpiDefinitions</class> is marked <b>realClock</b>, <method>OcuRush.Engine.Composer.ClockMarked</method>), the value from
/// <method>OcuRush.Product.Issues.KpiValue</method> (<b>null</b> when the product has no entry for it) and the thresholds from
/// <method>OcuRush.Product.Issues.KpiDefinition</method>, read with <var>context</var> the first time and kept in <var>kpis</var> after.
ClassMethod Kpi(name As %String, context As %DynamicObject, ByRef kpis) As %DynamicObject [ Private ]
{
    If '$Data(kpis(name)) {
        $$$ThrowOnError(##class(OcuRush.Product.Issues).KpiValue(name, .tValue, context))
        $$$ThrowOnError(##class(OcuRush.Product.Issues).KpiDefinition(name, .tDefinition, context))
        Set kpis(name) = $ListBuild(tValue, +tDefinition.%Get("watchingThreshold"), +tDefinition.%Get("warningThreshold"))
    }
    Set tKpi = {"name": (name), "value": null, "watchingThreshold": ($List(kpis(name), 2)), "warningThreshold": ($List(kpis(name), 3))}
    If $List(kpis(name), 1) '= "" Do tKpi.%Set("value", $List(kpis(name), 1), "number")
    If ##class(OcuRush.Engine.Composer).ClockMarked(##class(OcuRush.Product.Issues).KpiValuesPath(name)) Set tKpi.asOf = ##class(OcuRush.Engine.Composer).RealDate()
    Return tKpi
}

/// The call log rows of run <var>run</var> and day <var>day</var> that belong to no scene of that day: whose event uid is empty or is not the id of a scene of that day (<class>OcuRush.Store.Scene</class>), as an
/// array of <b>{method, path, status, ms}</b> in the order they were written. The product reads of a later effect carry the uid of the scene that set it and the day it is due, so they count here on that day.
ClassMethod DayCalls(run As %Integer, day As %Integer) As %DynamicArray [ Private ]
{
    Set tCalls = []
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Method, Path, Status, Ms FROM OcuRush_Store.CallLog WHERE Run = ? AND Day = ? AND (EventUid IS NULL OR EventUid = '' OR EventUid NOT IN (SELECT SceneId FROM OcuRush_Store.Scene WHERE Run = ? AND Day = ?)) ORDER BY ID", run, day, run, day)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the call log failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    While tRS.%Next() {
        Do tCalls.%Push({"method": (tRS.%GetData(1)), "path": (tRS.%GetData(2)), "status": (+tRS.%GetData(3)), "ms": (+tRS.%GetData(4))})
    }
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the call log failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Return tCalls
}

/// The call log rows of run <var>run</var> and day <var>day</var> whose event uid is <var>eventUid</var>, the scene's own calls, as an array of <b>{method, path, status, ms}</b> in the order they were written.
ClassMethod Calls(run As %Integer, day As %Integer, eventUid As %String) As %DynamicArray [ Private ]
{
    Set tCalls = []
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Method, Path, Status, Ms FROM OcuRush_Store.CallLog WHERE Run = ? AND Day = ? AND EventUid = ? ORDER BY ID", run, day, eventUid)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the call log failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    While tRS.%Next() {
        Do tCalls.%Push({"method": (tRS.%GetData(1)), "path": (tRS.%GetData(2)), "status": (+tRS.%GetData(3)), "ms": (+tRS.%GetData(4))})
    }
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the call log failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Return tCalls
}

}
