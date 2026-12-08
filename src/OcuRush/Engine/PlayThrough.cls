/// The play-through, the content gate (AD-7). <method>Run</method> plays whole games of the active season through
/// <class>OcuRush.Engine.Turn</class>, the one engine entry of the routes, at machine speed (<method>Game</method>), choosing in each
/// scene the option taken least so far (<method>Pick</method>), until every option of every scene that occurred has been taken
/// (at most <parameter>MAXGAMES</parameter> games), and returns one report: the coverage, the scenes no played event became with the
/// reason from <class>OcuRush.Engine.Scenes</class> (<method>Unreachable</method>, AD-16), the faults, the literal text fields, the
/// timings of AD-17 (<method>Timing</method>), the most rows a registry table held at a game's end, and the fingerprint after every
/// reset. A run with no fault writes <b>playthrough.json</b> into the season folder with the folder's SHA-256
/// (<method>OcuRush.Content.Loader.Hash</method>) and the SHA-256 of the engine's source (<b>engineHash</b>: <parameter>SOURCEDIR</parameter> without its
/// <parameter>SOURCESKIP</parameter> folder, <method>OcuRush.Content.Loader.TreeHash</method>), and writes nothing otherwise. After each day's scenes it reads the state once more: the day must hold its board, and on the season's
/// last day the phase must be <b>seasonEnd</b> and the state must hold the season's result (Story 3.4b).
/// <p>The report is a dynamic object <b>{season, hash, engineHash, result, games, scenes: [{id, kind, played, options: [{id, taken}]}], later: [{option, verb,
/// applied}], unreachable: [{id, reason}], literal: [{file, path}], faults, timings, rows, scores, fingerprint}</b>; <b>scores</b> (Story 3.4b) holds the score of each game's result, one number per game, in the
/// order they were played; <b>later</b> (Story 3.4) lists each later effect of the
/// season's options in content order (<method>LaterReport</method>) with the number of games that applied it, read from the store before each game's reset: information,
/// not a fault; <b>result</b> is <b>pass</b>, <b>fail</b> or
/// <b>refused</b> (a refused report holds <b>season</b>, <b>result</b> and <b>faults</b> only). <b>timings</b> holds
/// <b>advanceToReady</b>, <b>clickToApplied</b> and <b>reset</b>, each <b>{target, limit, max, samples}</b>, and <b>elsewhere</b>, which names the
/// script that gates activation and install, because the play-through runs neither. <b>fingerprint</b> is <b>starting</b>, or the keys
/// in which a fingerprint after a reset differed.</p>
/// <p>The play-through plays in recorded weather mode (AD-7): <method>Run</method> sets this process's override
/// (<method>OcuRush.Engine.Weather.Recorded</method>) before the first game and removes it after the final new game, so that no game of the run, the last included, arms a forecast fetch.</p>
/// <p>The class takes no lock and opens no transaction (<class>OcuRush.Engine.Turn</class> holds the turn of each call), writes
/// nothing but the report file, calls the product only through <b>OcuRush.Product.*</b>, reads the clock only through
/// <method>OcuRush.Engine.Advance.Now</method> by name (<parameter>COUNTER</parameter>), and reads the season's content only through
/// <method>OcuRush.Season.Active.Copy</method> (and, for the refusal, the active season's id and dataset through
/// <class>OcuRush.Season.Active</class>): it holds no day count, date or season fact.</p>
Class OcuRush.Engine.PlayThrough Extends %RegisteredObject
{

/// The class whose <b>Now</b> is the elapsed-time counter (AD-19: a call timing).
Parameter COUNTER = "OcuRush.Engine.Advance";

/// The seconds between two reads of the state while a day starts.
Parameter POLLSECONDS = 0.05;

/// The most seconds a day may take to leave <b>dayStart</b>.
Parameter READYSECONDS = 15;

/// The seconds between two reads of the state while a choice is carried out.
Parameter CHOICEPOLL = 0.02;

/// The most seconds a decision may take to read <b>applied</b>.
Parameter APPLIEDSECONDS = 16;

/// The most seconds the end of a game waits for the product to confirm its decisions and for its processes to end.
Parameter QUIETSECONDS = 40;

/// The most games a run plays.
Parameter MAXGAMES = 10;

/// The target of the advance to every scene ready, in seconds (AD-17).
Parameter ADVANCETARGET = 2;

/// The target of a click to its outcome, in seconds (AD-17).
Parameter CLICKTARGET = 0.5;

/// The target of a reset, in seconds (AD-17).
Parameter RESETTARGET = 1;

/// A timing is over its limit when it passes this many times its target (AD-17).
Parameter LIMITFACTOR = 2;

/// The folder of the engine's source, relative to the installed root, that <b>engineHash</b> covers (AD-7).
Parameter SOURCEDIR = "src/OcuRush";

/// The folder of <parameter>SOURCEDIR</parameter> that <b>engineHash</b> leaves out: the tests.
Parameter SOURCESKIP = "Test";

/// The script that gates the two timings the play-through does not run.
Parameter ELSEWHERE = "ci/install-test.sh";

/// Plays the season <var>seasonId</var> and returns the report in <var>report</var> (described in the class description). Returns OK
/// for a pass; otherwise an error that names the first fault, and nothing is written. It refuses, plays nothing and writes
/// nothing when <var>seasonId</var> is not the active season or the starting snapshot does not match the active season's dataset.
/// <var>contentDir</var> is the content folder that holds the season folder and receives the report; "" means the installed
/// <b>content/</b> folder. Whatever the run found, it ends with a new game, so that the instance is left at day 0.
ClassMethod Run(seasonId As %String, Output report As %DynamicObject, contentDir As %String = "") As %Status
{
    Set report = {"season": (seasonId), "result": "refused", "faults": []}
    Set tProblem = ..Refusal(seasonId)
    If tProblem '= "" {
        Do report.faults.%Push(tProblem)
        Return $$$ERROR($$$GeneralError, tProblem)
    }
    If contentDir = "" Set contentDir = ##class(OcuRush.Engine.Config).Root() _ "content/"
    Set tFaults = [], tCoverage = {}, tGames = 0, tFingerprint = "starting"
    Set tAdvance = [], tClick = [], tResets = [], tRows = {}, tEvents = [], tLater = {}, tScores = []
    Do ##class(OcuRush.Engine.Weather).Recorded(1)
    Set tSC = ##class(OcuRush.Season.Active).Copy(.tSeason)
    If $$$ISERR(tSC) {
        Do tFaults.%Push("The active season could not be read: " _ $System.Status.GetOneStatusText(tSC))
    } Else {
        Try {
            For {
                Set tGames = tGames + 1
                Do ..Game(.tCoverage, .tRecord)
                Do ..Gather(tRecord, tAdvance, tClick, tRows, tEvents, tLater, tScores)
                If tGames > 1 Do tResets.%Push(tRecord.resetSeconds)
                If (tFingerprint = "starting") && (tRecord.differences '= "") Set tFingerprint = tRecord.differences
                If tRecord.fault '= "" {
                    Do tFaults.%Push(tRecord.fault)
                    Quit
                }
                If ..Covered(tCoverage) || (tGames >= ..#MAXGAMES) Quit
            }
        } Catch tEx {
            Do tFaults.%Push("The play-through stopped on a runtime error: " _ tEx.DisplayString())
        }
    }
    Try {
        Set tFinal = {"resetSeconds": "", "differences": ""}
        Set tFault = ..Reset(tFinal)
        If tGames > 0 Do tResets.%Push(tFinal.resetSeconds)
        If (tFingerprint = "starting") && (tFinal.differences '= "") Set tFingerprint = tFinal.differences
        If tFault '= "" Do tFaults.%Push(tFault)
    } Catch tEx {
        Do tFaults.%Push("The final new game stopped on a runtime error: " _ tEx.DisplayString())
    }
    Do ##class(OcuRush.Engine.Weather).Recorded(0)
    If '$IsObject(tSeason) {
        Set report = {"season": (seasonId), "result": "fail", "faults": (tFaults)}
        Return ..Finish(report, tFaults)
    }
    Set tClean = 'tFaults.%Size()
    If tClean && '..Covered(tCoverage) Do ..UncoveredFaults(tCoverage, tFaults)
    Set tUnreachable = ..Unreachable(tSeason.sceneObjects, tEvents)
    If tClean {
        Set tIter = tUnreachable.%GetIterator()
        While tIter.%GetNext(, .tEntry) {
            Do tFaults.%Push("The scene " _ tEntry.id _ " is unreachable: " _ tEntry.reason _ ".")
        }
    }
    Set tTimings = {"advanceToReady": (..Timing(tAdvance, ..#ADVANCETARGET)), "clickToApplied": (..Timing(tClick, ..#CLICKTARGET)), "reset": (..Timing(tResets, ..#RESETTARGET)), "elsewhere": {"activation": (..#ELSEWHERE), "install": (..#ELSEWHERE)}}
    For tName = "advanceToReady", "clickToApplied", "reset" {
        Set tTiming = tTimings.%Get(tName)
        If ..Over(tTiming) Do tFaults.%Push("The timing " _ tName _ " reached " _ tTiming.max _ " s, past its limit of " _ tTiming.limit _ " s.")
    }
    Set tSC = ##class(OcuRush.Content.Loader).Hash(contentDir, seasonId, .tHash)
    If $$$ISERR(tSC) Do tFaults.%Push("The season folder could not be hashed: " _ $System.Status.GetOneStatusText(tSC))
    Set tSC = ##class(OcuRush.Content.Loader).TreeHash(##class(OcuRush.Engine.Config).Root() _ ..#SOURCEDIR, ..#SOURCESKIP, .tEngineHash)
    If $$$ISERR(tSC) Do tFaults.%Push("The engine source could not be hashed: " _ $System.Status.GetOneStatusText(tSC))
    Set report = {"season": (seasonId), "hash": (tHash), "engineHash": (tEngineHash), "result": "fail", "games": (tGames), "scenes": (..SceneReport(tSeason, tCoverage)), "later": (..LaterReport(tSeason, tLater)), "unreachable": (tUnreachable), "literal": (..Literal(tSeason)), "faults": (tFaults), "timings": (tTimings), "rows": (tRows), "scores": (tScores), "fingerprint": (tFingerprint)}
    If tFaults.%Size() Return ..Finish(report, tFaults)
    Set report.result = "pass"
    Set tSC = ##class(OcuRush.Content.Loader).WriteReport(contentDir, seasonId, report)
    If $$$ISERR(tSC) {
        Do tFaults.%Push("The report could not be written: " _ $System.Status.GetOneStatusText(tSC))
        Set report.result = "fail"
    }
    Return ..Finish(report, tFaults)
}

/// The status of a run: OK with no fault, else an error that names the first fault of <var>faults</var>, and a report whose result is
/// <b>pass</b> becomes <b>fail</b>.
ClassMethod Finish(report As %DynamicObject, faults As %DynamicArray) As %Status [ Private ]
{
    If 'faults.%Size() Return $$$OK
    If report.result = "pass" Set report.result = "fail"
    Return $$$ERROR($$$GeneralError, "The play-through found " _ faults.%Size() _ $Select(faults.%Size() = 1: " fault", 1: " faults") _ "; the first: " _ faults.%Get(0))
}

/// Why the play-through may not run for <var>seasonId</var>, in plain words, or "" when it may: the season is not the active one, or the
/// starting snapshot is not the one for the active season's dataset (<method>OcuRush.Engine.Snapshot.Problem</method>).
ClassMethod Refusal(seasonId As %String) As %String [ Private ]
{
    Set tActive = ##class(OcuRush.Season.Active).Id()
    If seasonId '= tActive {
        Return "The play-through plays the active season only: it was asked to play '" _ seasonId _ "' and the active season is '" _ tActive _ "'. Nothing was played or written."
    }
    Set tProblem = ##class(OcuRush.Engine.Snapshot).Problem(##class(OcuRush.Season.Active).Dataset())
    If tProblem '= "" Return tProblem _ ", so the play-through refused to run. Nothing was played or written."
    Return ""
}

/// Plays one game through <class>OcuRush.Engine.Turn</class>: a new game, then, for each day of the active season, an advance, reads of
/// the state until the day leaves <b>dayStart</b> (at most <parameter>READYSECONDS</parameter>), and, for each scene, the choice of the
/// option <method>Pick</method> gives and reads of the state until its decision reads <b>applied</b> (at most
/// <parameter>APPLIEDSECONDS</parameter>); the next advance follows at once. At the end it waits (at most
/// <parameter>QUIETSECONDS</parameter>) until no decision of the run awaits the product and no OcuRush process waits, so that the next
/// reset does not wait on a completion, and reads the rows of every registry table. <var>coverage</var> is <b>{&lt;content scene id&gt;:
/// {&lt;option id&gt;: times taken}}</b>, updated in place. <var>record</var> is <b>{run, days: [{day, readySeconds, scenes: [{sceneId,
/// contentId, kind, facts, issue: {triggerObjectId, impactedObjectId}, option, appliedSeconds, status, productStatus}]}], rows}</b> with
/// <b>fault</b> (the first fault, or ""), <b>differences</b> (how the fingerprint after the new game differed, or ""),
/// <b>resetSeconds</b>, <b>score</b> (the <b>score</b> figure of the season's result, "" until the last day's board and result were read), the seconds of each advance and each choice in <b>advance</b> and <b>click</b>, and <b>later</b>, the later effects the game's consequences applied
/// (<b>{option, seq, verb}</b>, once each, read from the store before the next game's reset). It stops at the first fault and
/// returns it as an error.
ClassMethod Game(ByRef coverage As %DynamicObject, Output record As %DynamicObject) As %Status
{
    Set record = {"run": "", "days": [], "rows": {}, "fault": "", "differences": "", "resetSeconds": "", "advance": [], "click": [], "later": [], "score": ""}
    Set tFault = ""
    Try {
        Set tFault = ..Reset(record)
        If tFault = "" Set tFault = ..PlayDays(.coverage, record)
        Set tQuiet = ..Quiet(record)
        If tFault = "" Set tFault = tQuiet
        If tFault = "" Set tFault = ..Confirmations(record)
        Do ..Applied(record)
        Set tSC = ##class(OcuRush.Engine.Snapshot).Fingerprint(.tNow)
        If $$$ISOK(tSC) {
            Set tIter = tNow.tables.%GetIterator()
            While tIter.%GetNext(.tTable, .tFigures) {
                Do record.rows.%Set(tTable, tFigures.rows)
            }
        }
    } Catch tEx {
        If tFault = "" Set tFault = "The play-through stopped on a runtime error: " _ tEx.DisplayString()
    }
    Set record.fault = tFault
    Return $Select(tFault = "": $$$OK, 1: $$$ERROR($$$GeneralError, tFault))
}

/// Starts a new game through <method>OcuRush.Engine.Turn.NewGame</method> and checks the start: its seconds go to
/// <var>record</var>'s <b>resetSeconds</b>, its run to <b>run</b>, and the fingerprint must be the starting one and no option may be left
/// (<b>differences</b> says how it was not). Returns the fault, or "".
ClassMethod Reset(record As %DynamicObject) As %String
{
    Set tBegun = ..Tick()
    Set tSC = ##class(OcuRush.Engine.Turn).NewGame(.tReply)
    Set record.resetSeconds = ..Seconds(tBegun)
    If $$$ISERR(tSC) Return "Turn.NewGame failed: " _ ..Why(tSC, tReply)
    Set record.run = tReply.run
    Set tSC = ##class(OcuRush.Engine.Snapshot).Fingerprint(.tNow)
    If $$$ISERR(tSC) Return "The fingerprint after the new game could not be read: " _ $System.Status.GetOneStatusText(tSC)
    Set tStarting = ##class(OcuRush.Engine.Snapshot).Starting()
    If tNow.%ToJSON() '= tStarting.%ToJSON() {
        Set tKeys = ##class(OcuRush.Engine.Snapshot).Differences(tNow, tStarting)
        Set record.differences = $Select(tKeys = "": "the fingerprint differs", 1: tKeys)
        Return "After a new game the fingerprint is not the starting one (differs in " _ record.differences _ ")."
    }
    Set tOptions = ##class(OcuRush.Product.Issues).OptionCount()
    If tOptions > 0 {
        Set record.differences = "the product holds " _ tOptions _ " option(s)"
        Return "After a new game the product still holds " _ tOptions _ " option(s) (action scenarios)."
    }
    Return ""
}

/// Plays each day of the active season (<method>PlayDay</method>); returns the first fault, or "".
ClassMethod PlayDays(ByRef coverage As %DynamicObject, record As %DynamicObject) As %String [ Private ]
{
    Set tSC = ##class(OcuRush.Season.Active).Copy(.tSeason)
    If $$$ISERR(tSC) Return "The active season could not be read: " _ $System.Status.GetOneStatusText(tSC)
    For tDay = 1:1:tSeason.days.Count() {
        Set tFault = ..PlayDay(tDay, .coverage, record)
        If tFault '= "" Return tFault
    }
    Return ""
}

/// Advances to the day <var>day</var>, waits until it leaves <b>dayStart</b> and chooses in each scene of it; appends the day to
/// <var>record</var>. Returns the first fault, or "".
ClassMethod PlayDay(day As %Integer, ByRef coverage As %DynamicObject, record As %DynamicObject) As %String [ Private ]
{
    Set tDay = {"day": (day), "readySeconds": "", "scenes": []}
    Do record.days.%Push(tDay)
    Set tBegun = ..Tick()
    Set tSC = ##class(OcuRush.Engine.Turn).Advance(.tReply)
    If $$$ISERR(tSC) Return "Turn.Advance to day " _ day _ " failed: " _ ..Why(tSC, tReply)
    For {
        Set tSC = ##class(OcuRush.Engine.Turn).State(.tReply)
        If $$$ISERR(tSC) Return "Turn.State on day " _ day _ " failed: " _ ..Why(tSC, tReply)
        Set tSeconds = ..Seconds(tBegun)
        If tReply.state.game.phase '= "dayStart" Quit
        If tSeconds >= ..#READYSECONDS Return "Day " _ day _ " was still at dayStart after " _ ..#READYSECONDS _ " s: " _ ..SceneStates(tReply.state) _ "."
        Hang ..#POLLSECONDS
    }
    Set tDay.readySeconds = tSeconds
    Do record.advance.%Push(tSeconds)
    Set tIter = tReply.state.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        Set tFault = ..PlayScene(tScene, day, .coverage, record, tDay)
        If tFault '= "" Return tFault
    }
    Return ..CheckBoard(day, record)
}

/// Reads the state once after the scenes of day <var>day</var> were carried out and checks the day's board: it holds <b>board</b> with <b>day</b> equal to <var>day</var>. On the season's last
/// day the phase must also be <b>seasonEnd</b> and the state must hold a <b>result</b>, whose <b>score</b> figure goes to <var>record</var>'s <b>score</b>. Returns the fault, or "".
ClassMethod CheckBoard(day As %Integer, record As %DynamicObject) As %String [ Private ]
{
    Set tSC = ##class(OcuRush.Engine.Turn).State(.tReply)
    If $$$ISERR(tSC) Return "Turn.State on day " _ day _ " failed: " _ ..Why(tSC, tReply)
    Set tState = tReply.state
    If '$IsObject(tState.%Get("board")) || (tState.board.%Get("day") '= day) Return "Day " _ day _ " ended with no board."
    Set tSC = ##class(OcuRush.Season.Active).Copy(.tSeason)
    If $$$ISERR(tSC) Return "The active season could not be read: " _ $System.Status.GetOneStatusText(tSC)
    If day < tSeason.days.Count() Return ""
    If (tState.game.phase '= "seasonEnd") || '$IsObject(tState.%Get("result")) Return "The season did not end at seasonEnd with a result."
    Set tIter = tState.result.figures.%GetIterator()
    While tIter.%GetNext(, .tFigure) {
        If tFigure.slot = "score" Set record.score = tFigure.value
    }
    If record.score = "" Return "The season did not end at seasonEnd with a result."
    Return ""
}

/// Chooses the option <method>Pick</method> gives in the scene <var>scene</var> (an entry of the state's <b>scenes</b>) of the day
/// <var>day</var> and waits for its decision to read <b>applied</b>; appends the scene to the day object <var>dayRecord</var>. Returns the
/// first fault, or "".
ClassMethod PlayScene(scene As %DynamicObject, day As %Integer, ByRef coverage As %DynamicObject, record As %DynamicObject, dayRecord As %DynamicObject) As %String [ Private ]
{
    Set tId = scene.id
    If scene.status = "failed" Return "The scene " _ tId _ " (" _ scene.kind _ ", day " _ day _ ") failed: " _ scene.message _ ..ComposeText(tId)
    If scene.status '= "ready" Return "The scene " _ tId _ " (" _ scene.kind _ ", day " _ day _ ") is " _ scene.status _ ", not ready."
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ContentId, Facts FROM OcuRush_Store.Scene WHERE SceneId = ? AND Run = ?", tId, record.run)
    If 'tRS.%Next() Return "The store holds no row for the scene " _ tId _ "."
    Set tContentId = tRS.%GetData(1)
    Set tContext = {"run": (record.run)}
    Set tFacts = $Select(tRS.%GetData(2) '= "": {}.%FromJSON(tRS.%GetData(2)), 1: {})
    Set tSC = ##class(OcuRush.Product.Dataset).ListRecords("issues", .tIssues, 1000, tContext, {"impactedObjectId": (tId)})
    If $$$ISERR(tSC) Return "The issue of the scene " _ tId _ " could not be read: " _ $System.Status.GetOneStatusText(tSC)
    Set tIssue = $Select(tIssues.%Size(): tIssues.%Get(0), 1: {})
    Set tOptionIds = []
    Set tIter = scene.options.%GetIterator()
    While tIter.%GetNext(, .tOption) {
        Do tOptionIds.%Push(tOption.id)
    }
    If 'coverage.%IsDefined(tContentId) {
        Set tTaken = {}
        Set tIter = tOptionIds.%GetIterator()
        While tIter.%GetNext(, .tOptionId) {
            Do tTaken.%Set(tOptionId, 0)
        }
        Do coverage.%Set(tContentId, tTaken)
    }
    Set tTaken = coverage.%Get(tContentId)
    Set tChosen = ..Pick(tOptionIds, tTaken)
    Do tTaken.%Set(tChosen, +tTaken.%Get(tChosen) + 1)
    Set tEntry = {"sceneId": (tId), "contentId": (tContentId), "kind": (scene.kind), "facts": (tFacts), "issue": {"triggerObjectId": (tIssue.%Get("triggerObjectId")), "impactedObjectId": (tIssue.%Get("impactedObjectId"))}, "option": (tChosen), "appliedSeconds": "", "status": "", "productStatus": ""}
    Do dayRecord.scenes.%Push(tEntry)
    Set tClick = ..Tick()
    Set tSC = ##class(OcuRush.Engine.Turn).Choose(tId, tChosen, .tReply)
    If $$$ISERR(tSC) Return "Turn.Choose of the option " _ tChosen _ " of the scene " _ tId _ " failed: " _ ..Why(tSC, tReply)
    For {
        Set tSC = ##class(OcuRush.Engine.Turn).State(.tReply)
        If $$$ISERR(tSC) Return "Turn.State after the choice in the scene " _ tId _ " failed: " _ ..Why(tSC, tReply)
        Set tSeconds = ..Seconds(tClick)
        Set tStatus = ..DecisionStatus(tReply.state, tId)
        If (tStatus = "applied") || (tStatus = "failed") Quit
        If tSeconds >= ..#APPLIEDSECONDS Return "The decision of the scene " _ tId _ " (option " _ tChosen _ ") was not applied within " _ ..#APPLIEDSECONDS _ " s; it reads '" _ tStatus _ "'."
        Hang ..#CHOICEPOLL
    }
    Set tEntry.status = tStatus
    If tStatus = "failed" Return "The decision of the scene " _ tId _ " (option " _ tChosen _ ") failed: the choice was not carried out."
    Set tEntry.appliedSeconds = tSeconds
    Do record.click.%Push(tSeconds)
    Return ""
}

/// The status of the decision of the scene <var>sceneId</var> in <var>state</var>, "" when it has none.
ClassMethod DecisionStatus(state As %DynamicObject, sceneId As %String) As %String [ Private ]
{
    Set tIter = state.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        If (tScene.id = sceneId) && $IsObject(tScene.decision) Return tScene.decision.status
    }
    Return ""
}

/// The statuses of the scenes of <var>state</var> as one line of <b>id status</b>, with the message of a scene that has one.
ClassMethod SceneStates(state As %DynamicObject) As %String [ Private ]
{
    Set tText = ""
    Set tIter = state.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        Set tText = tText _ $Select(tText = "": "", 1: "; ") _ tScene.id _ " " _ tScene.status _ $Select(tScene.message = "": "", 1: " (" _ tScene.message _ ")")
    }
    Return $Select(tText = "": "no scene", 1: tText)
}

/// " Composing it failed: <text>" when composing the stored scene <var>sceneId</var> is an error (for example an unfilled slot, which
/// names the scene), else "".
ClassMethod ComposeText(sceneId As %String) As %String [ Private ]
{
    Set tScene = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(sceneId)
    If '$IsObject(tScene) Return ""
    Set tSC = ##class(OcuRush.Engine.Composer).Compose(tScene, .tView)
    If $$$ISOK(tSC) Return ""
    Return " Composing it failed: " _ $System.Status.GetOneStatusText(tSC)
}

/// Waits (at most <parameter>QUIETSECONDS</parameter>) until no decision of the run <var>record</var>.<b>run</b> awaits the product's confirmation
/// and no OcuRush process waits. Returns the fault when it did not happen, else "".
ClassMethod Quiet(record As %DynamicObject) As %String [ Private ]
{
    Set tBegun = ..Tick()
    For {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE Run = ? AND ProductStatus = 'awaiting'", +record.run)
        Do tRS.%Next()
        Set tAwaiting = +tRS.%GetData(1)
        Set tWaiting = ##class(OcuRush.Product.Analysis).WaitingProcessCount()
        If 'tAwaiting && 'tWaiting Return ""
        If ..Seconds(tBegun) >= ..#QUIETSECONDS {
            Return "After " _ ..#QUIETSECONDS _ " s " _ tAwaiting _ " decision(s) still await the product and " _ tWaiting _ " process(es) still wait."
        }
        Hang 0.25
    }
}

/// Reads the product status of each decision of <var>record</var> into its scene entry. Returns the fault for the first decision that ended
/// <b>actionError</b>, else "".
ClassMethod Confirmations(record As %DynamicObject) As %String [ Private ]
{
    Set tFault = ""
    Set tDays = record.days.%GetIterator()
    While tDays.%GetNext(, .tDay) {
        Set tScenes = tDay.scenes.%GetIterator()
        While tScenes.%GetNext(, .tScene) {
            Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ProductStatus FROM OcuRush_Store.Decision WHERE SceneId = ? AND Run = ?", tScene.sceneId, +record.run)
            If 'tRS.%Next() Continue
            Set tScene.productStatus = tRS.%GetData(1)
            If (tScene.productStatus = "actionError") && (tFault = "") {
                Set tFault = "The product's confirmation of the decision of the scene " _ tScene.sceneId _ " (option " _ tScene.option _ ") ended actionError."
            }
        }
    }
    Return tFault
}

/// Adds what the game <var>record</var> measured to the run's lists: <var>advance</var> and <var>click</var> (the seconds), the most rows of
/// each registry table in <var>rows</var>, the score of the game's result in <var>scores</var> (when it has one), the games that applied each later effect in <var>later</var> (<b>{&lt;option id&gt;|&lt;seq&gt;: games}</b>) and the played events (<b>{kind, facts, day, contentId}</b>) in <var>events</var>.
ClassMethod Gather(record As %DynamicObject, advance As %DynamicArray, click As %DynamicArray, rows As %DynamicObject, events As %DynamicArray, later As %DynamicObject, scores As %DynamicArray) [ Private ]
{
    If record.score '= "" Do scores.%Push(record.score)
    Set tApplied = record.later.%GetIterator()
    While tApplied.%GetNext(, .tEntry) {
        Set tKey = tEntry.option _ "|" _ tEntry.seq
        Do later.%Set(tKey, +later.%Get(tKey) + 1, "number")
    }
    Set tIter = record.advance.%GetIterator()
    While tIter.%GetNext(, .tSeconds) {
        Do advance.%Push(tSeconds)
    }
    Set tIter = record.click.%GetIterator()
    While tIter.%GetNext(, .tSeconds) {
        Do click.%Push(tSeconds)
    }
    Set tIter = record.rows.%GetIterator()
    While tIter.%GetNext(.tTable, .tCount) {
        If 'rows.%IsDefined(tTable) || (tCount > rows.%Get(tTable)) Do rows.%Set(tTable, tCount)
    }
    Set tDays = record.days.%GetIterator()
    While tDays.%GetNext(, .tDay) {
        Set tScenes = tDay.scenes.%GetIterator()
        While tScenes.%GetNext(, .tScene) {
            Do events.%Push({"kind": (tScene.kind), "facts": (tScene.facts), "day": (tDay.day), "contentId": (tScene.contentId)})
        }
    }
}

/// Reads the consequences of run <var>record</var>.<b>run</b> that the store holds <b>applied</b> into <var>record</var>'s <b>later</b>, each <b>{option, seq, verb}</b> once, before the
/// next game's reset clears them. A read that fails leaves the list as it is.
ClassMethod Applied(record As %DynamicObject) [ Private ]
{
    Try {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT OptionId, Seq, Effect FROM OcuRush_Store.Consequence WHERE Run = ? AND Status = 'applied' ORDER BY SceneId, Seq", +record.run)
        If tRS.%SQLCODE < 0 Return
        Kill tSeen
        While tRS.%Next() {
            If $Data(tSeen(tRS.%GetData(1), +tRS.%GetData(2))) Continue
            Set tSeen(tRS.%GetData(1), +tRS.%GetData(2)) = ""
            Do record.later.%Push({"option": (tRS.%GetData(1)), "seq": (+tRS.%GetData(2)), "verb": ({}.%FromJSON(tRS.%GetData(3)).verb)})
        }
    } Catch ex {
    }
}

/// The report's <b>later</b>: for each later effect (an effect with <b>after</b>) of each option of each scene of <var>season</var>, in content order,
/// <b>{option, verb, applied}</b>, <b>applied</b> being the number of games <var>later</var> (<b>{&lt;option id&gt;|&lt;seq&gt;: games}</b>, <b>seq</b> counting the option's
/// later effects from 1) holds for it. Pure.
ClassMethod LaterReport(season As %RegisteredObject, later As %DynamicObject) As %DynamicArray [ Private ]
{
    Set tList = []
    For i = 1:1:season.sceneObjects.Count() {
        Set tScene = season.sceneObjects.GetAt(i)
        For j = 1:1:tScene.options.Count() {
            Set tOption = tScene.options.GetAt(j), tSeq = 0
            For k = 1:1:tOption.effects.Count() {
                Set tEffect = tOption.effects.GetAt(k)
                If tEffect.after = "" Continue
                Set tSeq = tSeq + 1
                Do tList.%Push({"option": (tOption.id), "verb": (tEffect.verb), "applied": (+later.%Get(tOption.id _ "|" _ tSeq))})
            }
        }
    }
    Return tList
}

/// The option of <var>optionIds</var> (a dynamic array of option ids in content order) that <var>taken</var> (an object of option id to
/// times taken; an id it lacks counts 0) holds the lowest count for, the first in content order among equals. Pure.
ClassMethod Pick(optionIds As %DynamicArray, taken As %DynamicObject) As %String
{
    Set tBest = "", tLeast = ""
    Set tIter = optionIds.%GetIterator()
    While tIter.%GetNext(, .tId) {
        Set tCount = +taken.%Get(tId)
        If (tBest = "") || (tCount < tLeast) Set tBest = tId, tLeast = tCount
    }
    Return tBest
}

/// 1 when every option of every scene in <var>coverage</var> was taken at least once.
ClassMethod Covered(coverage As %DynamicObject) As %Boolean [ Private ]
{
    Set tScenes = coverage.%GetIterator()
    While tScenes.%GetNext(, .tTaken) {
        Set tOptions = tTaken.%GetIterator()
        While tOptions.%GetNext(, .tCount) {
            If 'tCount Return 0
        }
    }
    Return 1
}

/// Adds a fault to <var>faults</var> for each option <var>coverage</var> holds with no turn taken, naming the option and its scene.
ClassMethod UncoveredFaults(coverage As %DynamicObject, faults As %DynamicArray) [ Private ]
{
    Set tScenes = coverage.%GetIterator()
    While tScenes.%GetNext(.tSceneId, .tTaken) {
        Set tOptions = tTaken.%GetIterator()
        While tOptions.%GetNext(.tOptionId, .tCount) {
            If 'tCount Do faults.%Push("The option " _ tOptionId _ " of the scene " _ tSceneId _ " was never taken.")
        }
    }
}

/// The scenes that no event of <var>events</var> (a dynamic array of <b>{kind, facts, day, contentId}</b>, the events a play-through saw
/// and the content scene each became) became, each as <b>{id, reason}</b> in the order of <var>sceneObjects</var> (a list of
/// <class>OcuRush.Content.Scene</class> in the season's declared order). The reason comes from <method>OcuRush.Engine.Scenes.Choose</method>
/// alone, asked of the scene by itself: <b>no event of kind &lt;kind&gt; occurred</b>; <b>shadowed: every played event it matches became
/// &lt;ids&gt;</b> (the scene alone matches some played event, and an earlier scene took each); or <b>its conditions held for no played
/// event</b>. Pure.
ClassMethod Unreachable(sceneObjects, events As %DynamicArray) As %DynamicArray
{
    Set tResult = []
    Kill tBecame
    Set tIter = events.%GetIterator()
    While tIter.%GetNext(, .tEvent) {
        Set tBecame(tEvent.contentId) = ""
    }
    For i = 1:1:sceneObjects.Count() {
        Set tScene = sceneObjects.GetAt(i)
        If $Data(tBecame(tScene.id)) Continue
        Set tAlone = ##class(%Library.ListOfObjects).%New()
        Do tAlone.Insert(tScene)
        Set tOfKind = 0, tIds = "", tMatching = 0
        Kill tSeen
        Set tIter = events.%GetIterator()
        While tIter.%GetNext(, .tEvent) {
            If tEvent.kind '= tScene.trigger.kind Continue
            Set tOfKind = tOfKind + 1
            If ##class(OcuRush.Engine.Scenes).Choose(tEvent.kind, tEvent.facts, tEvent.day, tAlone) '= tScene.id Continue
            Set tMatching = tMatching + 1
            If '$Data(tSeen(tEvent.contentId)) {
                Set tSeen(tEvent.contentId) = ""
                Set tIds = tIds _ $Select(tIds = "": "", 1: ", ") _ tEvent.contentId
            }
        }
        Set tReason = $Select('tOfKind: "no event of kind " _ tScene.trigger.kind _ " occurred", tMatching: "shadowed: every played event it matches became " _ tIds, 1: "its conditions held for no played event")
        Do tResult.%Push({"id": (tScene.id), "reason": (tReason)})
    }
    Return tResult
}

/// The timing of <var>samples</var> (a dynamic array of seconds) against <var>target</var>: <b>{target, limit, max, samples}</b>, where
/// <b>limit</b> is <parameter>LIMITFACTOR</parameter> times the target, <b>max</b> the largest sample ("" with none) and <b>samples</b> their count. Pure.
ClassMethod Timing(samples As %DynamicArray, target As %Numeric) As %DynamicObject
{
    Set tMax = ""
    Set tIter = samples.%GetIterator()
    While tIter.%GetNext(, .tSample) {
        If (tMax = "") || (tSample > tMax) Set tMax = tSample
    }
    Return {"target": (+target), "limit": (target * ..#LIMITFACTOR), "max": (tMax), "samples": (samples.%Size())}
}

/// 1 when the timing <var>timing</var> (<method>Timing</method>'s object) has a sample and its <b>max</b> is past its <b>limit</b>. Pure.
ClassMethod Over(timing As %DynamicObject) As %Boolean
{
    Return (timing.max '= "") && (timing.max > timing.limit)
}

/// The report's <b>scenes</b>: for each scene of <var>season</var> in declared order, <b>{id, kind, played, options: [{id, taken}]}</b>, <b>played</b>
/// being the sum of the times its options were taken in <var>coverage</var>.
ClassMethod SceneReport(season As %RegisteredObject, coverage As %DynamicObject) As %DynamicArray [ Private ]
{
    Set tScenes = []
    For i = 1:1:season.sceneObjects.Count() {
        Set tScene = season.sceneObjects.GetAt(i)
        Set tTaken = coverage.%Get(tScene.id)
        Set tOptions = [], tPlayed = 0
        For j = 1:1:tScene.options.Count() {
            Set tOptionId = tScene.options.GetAt(j).id
            Set tCount = $Select($IsObject(tTaken): +tTaken.%Get(tOptionId), 1: 0)
            Set tPlayed = tPlayed + tCount
            Do tOptions.%Push({"id": (tOptionId), "taken": (tCount)})
        }
        Do tScenes.%Push({"id": (tScene.id), "kind": (tScene.trigger.kind), "played": (tPlayed), "options": (tOptions)})
    }
    Return tScenes
}

/// The season, scene, day and option objects of <var>season</var> that are marked <b>literal</b>, each as <b>{file, path}</b> in the loader's
/// form: the file relative to the content folder, with <b>/</b>, and the JSON path from <b>$</b> with 0-based indexes. Pure.
ClassMethod Literal(season As %RegisteredObject) As %DynamicArray
{
    Set tList = []
    Set tFile = season.id _ "/" _ ##class(OcuRush.Content.Loader).#SEASONFILE
    If season.literal Do tList.%Push({"file": (tFile), "path": "$"})
    For i = 1:1:season.days.Count() {
        If season.days.GetAt(i).literal Do tList.%Push({"file": (tFile), "path": ("$.days[" _ (i - 1) _ "]")})
    }
    For i = 1:1:season.sceneObjects.Count() {
        Set tScene = season.sceneObjects.GetAt(i)
        Set tFile = season.id _ "/" _ ##class(OcuRush.Content.Loader).#SCENEDIR _ "/" _ tScene.id _ ".json"
        If tScene.literal Do tList.%Push({"file": (tFile), "path": "$"})
        For j = 1:1:tScene.options.Count() {
            If tScene.options.GetAt(j).literal Do tList.%Push({"file": (tFile), "path": ("$.options[" _ (j - 1) _ "]")})
        }
    }
    Return tList
}

/// The text of the error <var>status</var> of a <class>OcuRush.Engine.Turn</class> call, with the refusal code of <var>reply</var> when it
/// has one.
ClassMethod Why(status As %Status, reply) As %String [ Private ]
{
    Set tText = $System.Status.GetOneStatusText(status)
    If $IsObject(reply) && (reply.refusal '= "") Set tText = tText _ " (refusal " _ reply.refusal _ ")"
    Return tText
}

/// The elapsed-time counter, read through <parameter>COUNTER</parameter> by name (AD-19: a call timing).
ClassMethod Tick() As %Numeric [ Private ]
{
    Return $ClassMethod(..#COUNTER, "Now")
}

/// The seconds since the counter value <var>start</var>, to the millisecond.
ClassMethod Seconds(start As %Numeric) As %Numeric [ Private ]
{
    Return +$FNumber(..Tick() - start, "", 3)
}

}
