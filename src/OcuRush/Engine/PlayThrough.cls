/// The play-through, the content gate (AD-7). <method>Run</method> plays whole games of the active season through
/// <class>OcuRush.Engine.Turn</class>, the one engine entry of the routes, at machine speed (<method>Game</method>), choosing in each
/// scene the option taken least so far (<method>Pick</method>), until every option of every scene that occurred has been taken
/// and every scene gated on an earlier choice was sought (<method>Search</method>: at most <parameter>MAXGAMES</parameter> games and
/// <parameter>SEARCHSECONDS</parameter> seconds), and returns one report: the coverage, the scenes no played event became with the
/// reason from <class>OcuRush.Engine.Scenes</class> (<method>Unreachable</method>, AD-16), the faults, the literal text fields, the
/// timings of AD-17 (<method>Timing</method>), the most rows a registry table held at a game's end, and the fingerprint after every
/// reset. A run with no fault writes <b>playthrough.json</b> into the season folder with the folder's SHA-256
/// (<method>OcuRush.Content.Loader.Hash</method>), the SHA-256 of the content files outside it that the season is played with (<b>inputsHash</b>:
/// <method>OcuRush.Content.Loader.Inputs</method> and <method>OcuRush.Content.Loader.FilesHash</method>) and the SHA-256 of the engine's source (<b>engineHash</b>: <parameter>SOURCEDIR</parameter> without its
/// <parameter>SOURCESKIP</parameter> folder, <method>OcuRush.Content.Loader.TreeHash</method>), and writes nothing otherwise. After each day's scenes it reads the state once more: the day must hold its board, and on the season's
/// last day the phase must be <b>seasonEnd</b> and the state must hold the season's result (Story 3.4b). Right after each day's advance it checks the
/// day's facts (<method>DayFault</method>): when the design gives a slip range (<b>slipsPerDayMin</b> and <b>slipsPerDayMax</b>) the trucks of the day's
/// <b>supplier</b> scene are counted against it (<method>SlipFault</method>), and each part that crosses the expiry line that day must keep a good lot
/// (<method>GoodLotFaults</method>, DW-128), and a designed week (one with a slip range) must keep at least one of the three kinds, <b>supplier</b>, <b>expiry</b> and <b>humidity</b>, off every day
/// (<method>ThreeKindFault</method>); the first fault ends the game like any other. It refuses to run, and writes nothing, on a copy that was loaded from other files than
/// the content folder holds now (<method>Refusal</method>): the report would otherwise vouch for files that were not played.
/// <p>The search. The first game is greedy: in each scene it takes the option taken least so far. A scene whose trigger holds an <b>option-chosen</b> condition can occur only in a
/// game that took the named option on an earlier day, which a greedy game does by chance only. So after a game the search asks <method>Target</method> for such a scene that was not
/// seen, or was seen with options untaken, and plays a game that takes, at their first chance, the options that scene's conditions name and, as far as those options
/// belong to gated scenes, the options that gate them (<b>wanted</b>, <method>Pick</method>); every other choice stays the least taken. A scene is targeted once while it
/// is unseen, and, once seen, again for each option it still lacks. The search ends <b>covered</b> when every option of every scene seen was taken and no scene is left to
/// target, <b>games</b> at <parameter>MAXGAMES</parameter>, <b>seconds</b> when the time used, the slowest game so far and the final new game would pass <parameter>SEARCHSECONDS</parameter>, and
/// <b>fault</b> at the first fault of a game. The games are deterministic: the same season and the same choices play the same games; only the time limit depends on the host's speed.</p>
/// <p>The report is a dynamic object <b>{season, hash, inputsHash, engineHash, result, seconds, stopped, games, scenes: [{id, kind, played, options: [{id, taken}]}], later: [{option, verb,
/// applied}], unreachable: [{id, reason}], literal: [{file, path}], faults, timings, rows, scores, fingerprint}</b>; <b>scores</b> (Story 3.4b) holds the score of each game's result, one number per game, in the
/// order they were played; <b>later</b> (Story 3.4) lists each later effect of the
/// season's options in content order (<method>LaterReport</method>) with the number of games that applied it, read from the store before each game's reset: information,
/// not a fault; <b>result</b> is <b>pass</b>, <b>fail</b> or
/// <b>refused</b> (a refused report holds <b>season</b>, <b>result</b> and <b>faults</b> only); <b>seconds</b> is the time of the whole run, to 0.1 s, and <b>stopped</b> the end of the
/// search: <b>covered</b>, <b>games</b>, <b>seconds</b> or <b>fault</b>. When a limit ended the search, the reason of each unreachable scene ends with
/// <method>StopNote</method>. <b>timings</b> holds
/// <b>advanceToReady</b>, <b>clickToApplied</b> and <b>reset</b>, each <b>{target, limit, max, samples, slowest}</b> (<b>clickToApplied</b> also <b>first</b>, the seconds of each game's first click, in game order) where <b>slowest</b> lists the
/// <parameter>SLOWEST</parameter> slowest steps, slowest first, as <b>{seconds, game, day, probe}</b> (an advance, <b>probe</b> where its seconds went, <b>{call, queue, scenes, reraised}</b>: the seconds of the first <b>Turn.Advance</b> call,
/// the seconds the day's issue analyses waited in the product's queue (<method>QueueSeconds</method>: from the first analysis start to the last take-up by a scene process, from OcuRush's call log, "" when one is not logged; they stay in the advance's seconds), the day's
/// scene count and the number of advances again (<method>Ready</method>); a report with a <b>reraised</b> above 0 is a <b>fail</b>, <method>ReraisedFaults</method>), <b>{seconds, game, day, scene, option, probe}</b> (a click, <b>scene</b> being the
/// content scene id, <b>probe</b> where the click's seconds went: <b>{sent, completing, facts, read, settle, close, state, synchAttempts, buildAttempts, lockRows, at}</b>, the seconds after the click at which the decision row first read <b>Sent</b> 1 and
/// <b>Completing</b> 1 ("" if never seen, and only as fine as one state read plus <parameter>CHOICEPOLL</parameter>), the seconds of the choice's own product reads
/// (<b>GET</b>s of its event uid other than the issues, from OcuRush's call log), the seconds of the state read that showed the choice applied, split into its three parts, <b>settle</b>, <b>close</b> (the board) and <b>state</b> ("" for a part not timed), the board's cube synchronization in that read (<method>OcuRush.Engine.Reset.SyncCubes</method>'s probe: <b>synchAttempts</b>, <b>buildAttempts</b> and <b>lockRows</b>, counts that are "" when that read made no board), and the <b>At</b> of the click's first call-log row) or <b>{seconds, game, settle}</b> (a reset, <b>game</b> the game it ended, <b>seconds</b> without the <b>settle</b> wait that
/// <method>OcuRush.Engine.Reset.SettleAnalyses</method> took, AD-17; <method>Slowest</method>), and <b>elsewhere</b>, which names the
/// script that gates activation and install, because the play-through runs neither. <b>fingerprint</b> is <b>starting</b>, or the keys
/// in which a fingerprint after a reset differed.</p>
/// <p>The play-through plays in recorded weather mode (AD-7): <method>Run</method> sets this process's override
/// (<method>OcuRush.Engine.Weather.Recorded</method>) before the first game and removes it after the final new game, so that no game of the run, the last included, arms a forecast fetch.</p>
/// <p>The class takes no lock and opens no transaction (<class>OcuRush.Engine.Turn</class> holds the turn of each call), writes
/// nothing but the report file, calls the product only through <b>OcuRush.Product.*</b>, reads the clock only through
/// <method>OcuRush.Engine.Advance.Now</method> by name (<parameter>COUNTER</parameter>; the call log's <b>At</b> is parsed, <method>AtSeconds</method>), and reads the season's content only through
/// <method>OcuRush.Season.Active.Copy</method> (and, for the refusal, the active season's id, dataset and source through
/// <class>OcuRush.Season.Active</class>): it holds no day count, date or season fact.</p>
Class OcuRush.Engine.PlayThrough Extends %RegisteredObject
{

/// The class whose <b>Now</b> is the elapsed-time counter (AD-19: a call timing).
Parameter COUNTER = "OcuRush.Engine.Advance";

/// The seconds between two reads of the state while a day starts.
Parameter POLLSECONDS = 0.05;

/// The most seconds a day may take to leave <b>dayStart</b>.
Parameter READYSECONDS = 15;

/// The most seconds <method>TimeAdvance</method> waits for the forecast fetch of its new game to have an outcome.
Parameter FORECASTSECONDS = 10;

/// The most often, in seconds, that <method>Ready</method> advances again while a scene of the day reads <b>raising</b>.
Parameter RERAISESECONDS = 1;

/// The seconds between two reads of the state while a choice is carried out.
Parameter CHOICEPOLL = 0.02;

/// The most seconds a decision may take to read <b>applied</b>.
Parameter APPLIEDSECONDS = 16;

/// The most seconds the end of a game waits for the product to confirm its decisions and for its processes to end.
Parameter QUIETSECONDS = 40;

/// The most games a run plays.
Parameter MAXGAMES = 20;

/// The most seconds the search of a run may take: it plays no further game that could end past it (<method>Search</method>).
Parameter SEARCHSECONDS = 300;

/// The target of the advance to every scene ready, in seconds (AD-17).
Parameter ADVANCETARGET = 2;

/// The target of a click to its outcome, in seconds (AD-17).
Parameter CLICKTARGET = 0.5;

/// The target of a reset, in seconds (AD-17).
Parameter RESETTARGET = 1;

/// A timing is over its limit when it passes this many times its target (AD-17).
Parameter LIMITFACTOR = 2;

/// The slowest steps of each timing that the report names.
Parameter SLOWEST = 3;

/// The folder of the engine's source, relative to the installed root, that <b>engineHash</b> covers (AD-7).
Parameter SOURCEDIR = "src/OcuRush";

/// The folder of <parameter>SOURCEDIR</parameter> that <b>engineHash</b> leaves out: the tests.
Parameter SOURCESKIP = "Test";

/// The script that gates the two timings the play-through does not run.
Parameter ELSEWHERE = "ci/install-test.sh";

/// Plays the season <var>seasonId</var> and returns the report in <var>report</var> (described in the class description). Returns OK
/// for a pass; otherwise an error that names the first fault, and nothing is written. It refuses, plays nothing and writes
/// nothing when <var>seasonId</var> is not the active season, the starting snapshot does not match the active season's dataset, or the active copy was loaded
/// from other files than <var>contentDir</var> holds (<method>OcuRush.Season.Active.Source</method>).
/// <var>contentDir</var> is the content folder that holds the season folder and receives the report; "" means the installed
/// <b>content/</b> folder. Whatever the run found, it ends with a new game, so that the instance is left at day 0.
ClassMethod Run(seasonId As %String, Output report As %DynamicObject, contentDir As %String = "") As %Status
{
    Set report = {"season": (seasonId), "result": "refused", "faults": []}
    If contentDir = "" Set contentDir = ##class(OcuRush.Engine.Config).Root() _ "content/"
    Set tProblem = ..Refusal(seasonId, contentDir)
    If tProblem '= "" {
        Do report.faults.%Push(tProblem)
        Return $$$ERROR($$$GeneralError, tProblem)
    }
    Set tBegun = ..Tick()
    Set tTally = ..Tally()
    Do ##class(OcuRush.Engine.Weather).Recorded(1)
    Set tSC = ##class(OcuRush.Season.Active).Copy(.tSeason)
    If $$$ISERR(tSC) {
        Do tTally.faults.%Push("The active season could not be read: " _ $System.Status.GetOneStatusText(tSC))
    } Else {
        Do ..Search(tSeason, tTally)
    }
    Set tFaults = tTally.faults, tCoverage = tTally.coverage, tGames = tTally.games, tFingerprint = tTally.fingerprint
    Set tAdvance = tTally.advance, tClick = tTally.click, tResets = tTally.resets, tRows = tTally.rows, tEvents = tTally.events, tLater = tTally.later, tScores = tTally.scores
    Try {
        Set tFinal = {"resetSeconds": "", "settleSeconds": "", "differences": ""}
        Set tFault = ..Reset(tFinal)
        If tGames > 0 {
            Do tResets.%Push(tFinal.resetSeconds)
            If tFinal.resetSeconds '= "" Do tTally.steps.reset.%Push({"seconds": (tFinal.resetSeconds), "game": (tGames), "settle": (tFinal.settleSeconds)})
        }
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
    Set tUnreachable = ..Unreached(tSeason, tTally)
    Set tIter = tUnreachable.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If tClean Do tFaults.%Push("The scene " _ tEntry.id _ " is unreachable: " _ tEntry.reason _ $Select($Extract(tEntry.reason, *) = ".": "", 1: "."))
    }
    Set tTimings = {"advanceToReady": (..Timing(tAdvance, ..#ADVANCETARGET)), "clickToApplied": (..Timing(tClick, ..#CLICKTARGET)), "reset": (..Timing(tResets, ..#RESETTARGET)), "elsewhere": {"activation": (..#ELSEWHERE), "install": (..#ELSEWHERE)}}
    Do ..ReraisedFaults(tTally.steps.advanceToReady, tFaults)
    For tName = "advanceToReady", "clickToApplied", "reset" {
        Set tTiming = tTimings.%Get(tName)
        Set tTiming.slowest = ..Slowest(tTally.steps.%Get(tName), ..#SLOWEST)
        If ..Over(tTiming) Do tFaults.%Push("The timing " _ tName _ " reached " _ tTiming.max _ " s, past its limit of " _ tTiming.limit _ " s.")
    }
    Set tTimings.clickToApplied.first = tTally.first
    Set tSC = ##class(OcuRush.Content.Loader).Hash(contentDir, seasonId, .tHash)
    If $$$ISERR(tSC) Do tFaults.%Push("The season folder could not be hashed: " _ $System.Status.GetOneStatusText(tSC))
    Set tSC = ##class(OcuRush.Content.Loader).FilesHash(contentDir, ##class(OcuRush.Content.Loader).Inputs(tSeason), .tInputsHash)
    If $$$ISERR(tSC) Do tFaults.%Push("The season's inputs could not be hashed: " _ $System.Status.GetOneStatusText(tSC))
    Set tSC = ##class(OcuRush.Content.Loader).TreeHash(##class(OcuRush.Engine.Config).Root() _ ..#SOURCEDIR, ..#SOURCESKIP, .tEngineHash)
    If $$$ISERR(tSC) Do tFaults.%Push("The engine source could not be hashed: " _ $System.Status.GetOneStatusText(tSC))
    Set report = {"season": (seasonId), "hash": (tHash), "inputsHash": (tInputsHash), "engineHash": (tEngineHash), "result": "fail", "seconds": (+$FNumber(..Seconds(tBegun), "", 1)), "stopped": (tTally.stopped), "games": (tGames), "scenes": (..SceneReport(tSeason, tCoverage)), "later": (..LaterReport(tSeason, tLater)), "unreachable": (tUnreachable), "literal": (..Literal(tSeason)), "faults": (tFaults), "timings": (tTimings), "rows": (tRows), "scores": (tScores), "fingerprint": (tFingerprint)}
    If tFaults.%Size() Return ..Finish(report, tFaults)
    Set report.result = "pass"
    Set tSC = ##class(OcuRush.Content.Loader).WriteReport(contentDir, seasonId, report)
    If $$$ISERR(tSC) {
        Do tFaults.%Push("The report could not be written: " _ $System.Status.GetOneStatusText(tSC))
        Set report.result = "fail"
    }
    Return ..Finish(report, tFaults)
}

/// A new tally for <method>Search</method>, a dynamic object: <b>coverage</b> (<method>Game</method>'s), <b>games</b> (played), <b>stopped</b> ("" until the search ends),
/// <b>elapsed</b> (the search's seconds, to 0.1 s, when it ended), <b>faults</b>, <b>fingerprint</b> and the lists <method>Gather</method> fills: <b>advance</b>, <b>click</b>,
/// <b>resets</b>, <b>rows</b>, <b>events</b>, <b>later</b> and <b>scores</b>; <b>first</b>, the first click's seconds of each game (<method>FirstClick</method>); and <b>steps</b>, <b>{advanceToReady: [], clickToApplied: [], reset: []}</b>, each timed step with its game,
/// day and scene (<method>Steps</method>).
ClassMethod Tally() As %DynamicObject
{
    Return {"coverage": {}, "games": 0, "stopped": "", "elapsed": 0, "faults": [], "fingerprint": "starting", "advance": [], "click": [], "resets": [], "rows": {}, "events": [], "later": {}, "scores": [], "first": [], "steps": {"advanceToReady": [], "clickToApplied": [], "reset": []}}
}

/// Adds the timed steps of the game <var>record</var> (<method>Game</method>'s), the game number <var>game</var>, to <var>steps</var> (<method>Tally</method>'s <b>steps</b>): for each
/// day with a <b>readySeconds</b>, <b>{seconds, game, day}</b> to <b>advanceToReady</b>, with the day's <b>probe</b> when it has one (<method>Ready</method>); for each scene of it with an <b>appliedSeconds</b>, <b>{seconds, game, day, scene, option}</b>
/// to <b>clickToApplied</b>, <b>scene</b> being the content scene id, with the scene's <b>probe</b> when it has one (<method>PlayScene</method>). Pure.
ClassMethod Steps(record As %DynamicObject, game As %Integer, steps As %DynamicObject)
{
    Set tDays = record.days.%GetIterator()
    While tDays.%GetNext(, .tDay) {
        If tDay.readySeconds '= "" {
            Set tAdvance = {"seconds": (tDay.readySeconds), "game": (game), "day": (tDay.day)}
            If $IsObject(tDay.probe) Set tAdvance.probe = tDay.probe
            Do steps.advanceToReady.%Push(tAdvance)
        }
        Set tScenes = tDay.scenes.%GetIterator()
        While tScenes.%GetNext(, .tScene) {
            If tScene.appliedSeconds = "" Continue
            Set tStep = {"seconds": (tScene.appliedSeconds), "game": (game), "day": (tDay.day), "scene": (tScene.contentId), "option": (tScene.option)}
            If $IsObject(tScene.probe) Set tStep.probe = tScene.probe
            Do steps.clickToApplied.%Push(tStep)
        }
    }
}

/// The <b>appliedSeconds</b> of the first scene of the game <var>record</var> (<method>Game</method>'s) that has one, in the order the scenes were played; "" when no scene has. Pure.
ClassMethod FirstClick(record As %DynamicObject) As %String
{
    Set tDays = record.days.%GetIterator()
    While tDays.%GetNext(, .tDay) {
        Set tScenes = tDay.scenes.%GetIterator()
        While tScenes.%GetNext(, .tScene) {
            If tScene.appliedSeconds '= "" Return tScene.appliedSeconds
        }
    }
    Return ""
}

/// The at most <var>n</var> slowest entries of <var>steps</var> (a dynamic array of objects with <b>seconds</b>), slowest first, entries of equal seconds in the order they are in
/// <var>steps</var> (the order they were played). Fewer than <var>n</var> when <var>steps</var> holds fewer. Pure.
ClassMethod Slowest(steps As %DynamicArray, n As %Integer) As %DynamicArray
{
    Set tResult = []
    Kill tStep
    Set tCount = steps.%Size()
    For i = 1:1:tCount {
        Set tStep(i) = steps.%Get(i - 1)
    }
    For tTaken = 1:1:n {
        Set tBest = ""
        For i = 1:1:tCount {
            If '$Data(tStep(i)) Continue
            If (tBest = "") || (tStep(i).seconds > tStep(tBest).seconds) Set tBest = i
        }
        If tBest = "" Quit
        Do tResult.%Push(tStep(tBest))
        Kill tStep(tBest)
    }
    Return tResult
}

/// Plays the games of the search for the season <var>season</var> (<class>OcuRush.Content.Season</class> with its scenes) and records them in <var>tally</var>
/// (<method>Tally</method>). The first game is greedy; each next game takes the options the next <method>Target</method> wants, or is greedy when there is none. It
/// ends, setting <b>stopped</b>, in this order of the checks after each game: <b>fault</b> (the game's fault goes to <b>faults</b>), <b>covered</b> (<method>Covered</method> and no
/// target left), <b>games</b> (<parameter>MAXGAMES</parameter> played) and <b>seconds</b> (the seconds used, the slowest game so far and the limit of the final reset would pass
/// <parameter>SEARCHSECONDS</parameter>). A runtime error is a fault.
ClassMethod Search(season As %RegisteredObject, tally As %DynamicObject)
{
    Set tBegun = ..Tick(), tSlowest = 0, tTried = {}, tCoverage = tally.coverage, tResetLimit = ..#RESETTARGET * ..#LIMITFACTOR
    Try {
        Set tTarget = ""
        For {
            Set tWanted = ""
            If $IsObject(tTarget) {
                Set tWanted = tTarget.wanted
                Do tTried.%Set(tTarget.scene, +tTried.%Get(tTarget.scene) + 1, "number")
            }
            Set tGameBegun = ..Tick()
            Do ..Game(.tCoverage, .tRecord, tWanted)
            Set tTook = ..Seconds(tGameBegun)
            If tTook > tSlowest Set tSlowest = tTook
            Set tally.games = tally.games + 1
            Do ..Gather(tRecord, tally.advance, tally.click, tally.rows, tally.events, tally.later, tally.scores)
            Do ..Steps(tRecord, tally.games, tally.steps)
            Set tFirst = ..FirstClick(tRecord)
            If tFirst '= "" Do tally.first.%Push(tFirst)
            If tally.games > 1 {
                Do tally.resets.%Push(tRecord.resetSeconds)
                If tRecord.resetSeconds '= "" Do tally.steps.reset.%Push({"seconds": (tRecord.resetSeconds), "game": (tally.games - 1), "settle": (tRecord.settleSeconds)})
            }
            If (tally.fingerprint = "starting") && (tRecord.differences '= "") Set tally.fingerprint = tRecord.differences
            If tRecord.fault '= "" {
                Do tally.faults.%Push(tRecord.fault)
                Set tally.stopped = "fault"
                Quit
            }
            Set tTarget = ..Target(season, tCoverage, tTried)
            If ..Covered(tCoverage) && '$IsObject(tTarget) {
                Set tally.stopped = "covered"
                Quit
            }
            If tally.games >= ..#MAXGAMES {
                Set tally.stopped = "games"
                Quit
            }
            If ..Seconds(tBegun) + tSlowest + tResetLimit > ..#SEARCHSECONDS {
                Set tally.stopped = "seconds"
                Quit
            }
        }
    } Catch tEx {
        Do tally.faults.%Push("The play-through stopped on a runtime error: " _ tEx.DisplayString())
        Set tally.stopped = "fault"
    }
    Set tally.elapsed = +$FNumber(..Seconds(tBegun), "", 1)
}

/// The next scene the search seeks, as <b>{scene, wanted}</b>, or "" when there is none. The candidates are the scenes of <var>season</var> in declared order
/// with an <b>option-chosen</b> condition (a condition that names an option) that <var>coverage</var> (<method>Game</method>'s) does not hold, or holds with an option
/// untaken. <var>tried</var> is <b>{&lt;scene id&gt;: games played for it}</b>: an unseen scene is a candidate while that is 0, and a seen one with an option untaken while it is
/// fewer than the scene's options, so a scene that no game reaches is sought once and one that is reached takes each of its options in a game of its own. <b>wanted</b> is
/// <b>{&lt;option id&gt;: 1}</b>: the options the scene's conditions name and, closed over the gates, the options that gate the scenes that own them
/// (<method>Wanted</method>). Pure.
ClassMethod Target(season As %RegisteredObject, coverage As %DynamicObject, tried As %DynamicObject)
{
    For i = 1:1:season.sceneObjects.Count() {
        Set tScene = season.sceneObjects.GetAt(i)
        Set tWanted = ..Wanted(season.sceneObjects, tScene)
        If 'tWanted.%Size() Continue
        Set tTried = +tried.%Get(tScene.id)
        If 'coverage.%IsDefined(tScene.id) {
            If tTried >= 1 Continue
        } Else {
            Set tUntaken = 0, tIter = coverage.%Get(tScene.id).%GetIterator()
            While tIter.%GetNext(, .tCount) {
                If 'tCount Set tUntaken = tUntaken + 1
            }
            If 'tUntaken || (tTried >= tScene.options.Count()) Continue
        }
        Return {"scene": (tScene.id), "wanted": (tWanted)}
    }
    Return ""
}

/// The options that a game must take to reach the scene <var>scene</var> of <var>scenes</var> (a list of <class>OcuRush.Content.Scene</class>), as
/// <b>{&lt;option id&gt;: 1}</b>: those its conditions name, and, for each scene that owns one of them, those that scene's conditions name, and so on, each scene read once. Empty when
/// the scene has no condition that names an option. Pure.
ClassMethod Wanted(scenes, scene) As %DynamicObject [ Private ]
{
    Set tWanted = {}
    Kill tOwner, tQueue, tDone
    For i = 1:1:scenes.Count() {
        For j = 1:1:scenes.GetAt(i).options.Count() {
            Set tOwner(scenes.GetAt(i).options.GetAt(j).id) = i
        }
    }
    Set tHead = 1, tTail = 1, tQueue(1) = scene
    Set tDone(scene.id) = ""
    While tHead <= tTail {
        Set tNext = tQueue(tHead), tHead = tHead + 1
        For j = 1:1:tNext.trigger.when.Count() {
            Set tOption = tNext.trigger.when.GetAt(j).option
            If tOption = "" Continue
            Do tWanted.%Set(tOption, 1, "number")
            If '$Data(tOwner(tOption)) Continue
            Set tOwnerScene = scenes.GetAt(tOwner(tOption))
            If $Data(tDone(tOwnerScene.id)) Continue
            Set tDone(tOwnerScene.id) = ""
            Set tTail = tTail + 1, tQueue(tTail) = tOwnerScene
        }
    }
    Return tWanted
}

/// The scenes of <var>season</var> that no event of <var>tally</var> (<method>Search</method>'s) became, as <method>Unreachable</method> gives them, each reason followed by
/// <method>StopNote</method> for the way the search ended (after a period when the reason has none). Pure.
ClassMethod Unreached(season As %RegisteredObject, tally As %DynamicObject) As %DynamicArray
{
    Set tList = ..Unreachable(season.sceneObjects, tally.events)
    Set tNote = ..StopNote(tally.stopped, tally.games, tally.elapsed)
    Set tIter = tList.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If tNote '= "" Set tEntry.reason = tEntry.reason _ $Select($Extract(tEntry.reason, *) = ".": "", 1: ".") _ tNote
    }
    Return tList
}

/// The sentence a run adds to the reason of each unreachable scene when the search ended before every path was tried: for <var>stopped</var> <b>games</b>
/// " The search stopped after &lt;<var>games</var>&gt; games, its limit, before every path was tried." and for <b>seconds</b> " The search stopped after
/// &lt;<var>seconds</var>&gt; s, its limit of &lt;<parameter>SEARCHSECONDS</parameter>&gt; s, before every path was tried."; "" for any other end. Pure.
ClassMethod StopNote(stopped As %String, games As %Integer, seconds As %Numeric) As %String
{
    If stopped = "games" Return " The search stopped after " _ games _ " games, its limit, before every path was tried."
    If stopped = "seconds" Return " The search stopped after " _ seconds _ " s, its limit of " _ ..#SEARCHSECONDS _ " s, before every path was tried."
    Return ""
}

/// The status of a run: OK with no fault, else an error that names the first fault of <var>faults</var>, and a report whose result is
/// <b>pass</b> becomes <b>fail</b>.
ClassMethod Finish(report As %DynamicObject, faults As %DynamicArray) As %Status [ Private ]
{
    If 'faults.%Size() Return $$$OK
    If report.result = "pass" Set report.result = "fail"
    Return $$$ERROR($$$GeneralError, "The play-through found " _ faults.%Size() _ $Select(faults.%Size() = 1: " fault", 1: " faults") _ "; the first: " _ faults.%Get(0))
}

/// Why the play-through may not run for <var>seasonId</var> on the content folder <var>contentDir</var>, in plain words, or "" when it may: the season is not the active one, the
/// starting snapshot is not the one for the active season's dataset (<method>OcuRush.Engine.Snapshot.Problem</method>), or the files the active copy was loaded from
/// (<method>OcuRush.Season.Active.Source</method>: the season folder and its inputs) are not the files <var>contentDir</var> holds now, hashed as <method>Run</method>
/// hashes them for the report, or no source was kept. The checks run in that order, and the first that fails gives the text.
ClassMethod Refusal(seasonId As %String, contentDir As %String) As %String [ Private ]
{
    Set tActive = ##class(OcuRush.Season.Active).Id()
    If seasonId '= tActive {
        Return "The play-through plays the active season only: it was asked to play '" _ seasonId _ "' and the active season is '" _ tActive _ "'. Nothing was played or written."
    }
    Set tProblem = ##class(OcuRush.Engine.Snapshot).Problem(##class(OcuRush.Season.Active).Dataset())
    If tProblem '= "" Return tProblem _ ", so the play-through refused to run. Nothing was played or written."
    Set tSource = $Select($$$ISOK(##class(OcuRush.Season.Active).Copy(.tSeason)): ##class(OcuRush.Season.Active).Source(), 1: "")
    If tSource '= "" {
        Set tHashed = ##class(OcuRush.Content.Loader).Hash(contentDir, seasonId, .tHash)
        If $$$ISOK(tHashed) Set tHashed = ##class(OcuRush.Content.Loader).FilesHash(contentDir, ##class(OcuRush.Content.Loader).Inputs(tSeason), .tInputs)
        If $$$ISOK(tHashed) && ($ListBuild(tHash, tInputs) = tSource) Return ""
    }
    Return "The active season '" _ seasonId _ "' was loaded from other files than " _ contentDir _ " holds, so the play-through refused to run. Nothing was played or written."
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
/// returns it as an error. <var>wanted</var> ("" for none) is <b>{&lt;option id&gt;: 1}</b>, the options the game takes at their first chance
/// (<method>Pick</method>); the record keeps it in <b>wanted</b> and the options the game took in <b>used</b>.
ClassMethod Game(ByRef coverage As %DynamicObject, Output record As %DynamicObject, wanted As %DynamicObject = "") As %Status
{
    Set record = {"run": "", "days": [], "rows": {}, "fault": "", "differences": "", "resetSeconds": "", "settleSeconds": "", "advance": [], "click": [], "later": [], "score": "", "wanted": (wanted), "used": {}}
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

/// Starts a new game through <method>OcuRush.Engine.Turn.NewGame</method> and checks the start: its seconds, less the seconds of the reset's wait for the product's
/// analyses to settle (AD-17), go to <var>record</var>'s <b>resetSeconds</b> (never below 0) and the wait to <b>settleSeconds</b> (<b>^||OcuRush.Settled</b>, which
/// <method>OcuRush.Engine.Reset.SettleAnalyses</method> sets), its run to <b>run</b>, and the fingerprint must be the starting one and no option may be left
/// (<b>differences</b> says how it was not). Returns the fault, or "".
ClassMethod Reset(record As %DynamicObject) As %String
{
    Kill ^||OcuRush.Settled
    Set tBegun = ..Tick()
    Set tSC = ##class(OcuRush.Engine.Turn).NewGame(.tReply)
    Set tTotal = ..Seconds(tBegun)
    Set record.settleSeconds = +$Get(^||OcuRush.Settled)
    Set record.resetSeconds = $Select(tTotal > record.settleSeconds: +$FNumber(tTotal - record.settleSeconds, "", 3), 1: 0)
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
    Set tFault = ..TimeDay(day, record, tDay, 1, .tReply)
    If tFault '= "" Return tFault
    Set tIter = tReply.state.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        Set tFault = ..PlayScene(tScene, day, .coverage, record, tDay)
        If tFault '= "" Return tFault
    }
    Return ..CheckBoard(day, record)
}

/// The timed part of a day's advance, shared by <method>PlayDay</method> and <method>TimeAdvance</method>: takes the call-log mark, advances through
/// <method>OcuRush.Engine.Turn.Advance</method> with the counter running, checks the day's facts (<method>DayFault</method>) when <var>checks</var> is 1, and waits
/// for the day to be ready (<method>Ready</method>, which sets <var>dayRecord</var>'s <b>readySeconds</b> and <b>probe</b> and adds to <var>record</var>'s <b>advance</b>).
/// <var>reply</var> is the state's reply that showed the day ready. Returns the first fault, or "".
ClassMethod TimeDay(day As %Integer, record As %DynamicObject, dayRecord As %DynamicObject, checks As %Boolean, Output reply As %DynamicObject) As %String [ Private ]
{
    Set tMark = ##class(OcuRush.Store.CallLog).LastId()
    Set tBegun = ..Tick()
    Set tSC = ##class(OcuRush.Engine.Turn).Advance(.reply)
    Set tCall = ..Seconds(tBegun)
    If $$$ISERR(tSC) Return "Turn.Advance to day " _ day _ " failed: " _ ..Why(tSC, reply)
    If checks {
        Set tFault = ..DayFault(day, record, reply)
        If tFault '= "" Return tFault
    }
    Return ..Ready(day, record, dayRecord, tBegun, tMark, tCall, .reply)
}

/// Times one advance of day 1 of a new game, as a host measurement and not a gate (the stored weather mode applies, <b>live</b> included): starts a new game
/// (<method>OcuRush.Engine.Turn.NewGame</method>), waits at most <parameter>FORECASTSECONDS</parameter> for the forecast fetch that game armed ahead of day 1 to have an outcome
/// (<method>AwaitForecast</method>), then times the advance of day 1 as <method>PlayDay</method> times one (<method>TimeDay</method>), without the day's fact checks, so
/// that a day that raises all three kinds of scene is timed instead of faulted. <var>result</var> is <b>{seconds, call, queue, scenes, kinds, reraised, run, day,
/// mode, fallback, log}</b>: <b>seconds</b> the advance's seconds to ready, <b>call</b>, <b>queue</b>, <b>scenes</b> and <b>reraised</b> its probe (<method>Ready</method>), <b>kinds</b> the kinds of the
/// day's scenes, <b>mode</b> and <b>fallback</b> the day's weather reading's mode and fallback code ("" for none), and <b>log</b> the rows of <class>OcuRush.Engine.Log</class>
/// written during the advance, each <b>{ID, Kind, Code, Source, Run, Day, Subject, Text}</b> as the log holds it (<method>OcuRush.Engine.Log.Record</method> redacted its text when it
/// was written). A caller that prints the rows checks them against the service password first, as <b>ci/host-timings.sh</b> does: no class outside <b>OcuRush.Test</b> calls the gateway's
/// test-support search. Returns an error naming the fault when the advance did not
/// finish; <var>result</var> then holds what was read.
ClassMethod TimeAdvance(Output result As %DynamicObject) As %Status
{
    Set result = {"seconds": "", "call": "", "queue": "", "scenes": "", "kinds": [], "reraised": "", "run": "", "day": 1, "mode": "", "fallback": "", "log": []}
    Set tFault = ""
    Try {
        Set tSC = ##class(OcuRush.Engine.Turn).NewGame(.tNew)
        If $$$ISERR(tSC) Return $$$ERROR($$$GeneralError, "Turn.NewGame failed: " _ ..Why(tSC, tNew))
        Set result.run = tNew.run
        Do ..AwaitForecast(tNew.run, ..#FORECASTSECONDS)
        Set tRecord = {"run": (tNew.run), "advance": [], "days": []}, tDay = {"day": 1, "readySeconds": "", "scenes": []}
        Set tLogMark = ##class(OcuRush.Engine.Log).LastId()
        Set tFault = ..TimeDay(1, tRecord, tDay, 0, .tReply)
        Set tLogEnd = ##class(OcuRush.Engine.Log).LastId()
        If tFault '= "" Return $$$ERROR($$$GeneralError, tFault)
        Set result.seconds = tDay.readySeconds
        Set result.call = tDay.probe.call, result.queue = tDay.probe.queue, result.scenes = tDay.probe.scenes, result.reraised = tDay.probe.reraised
        Set result.day = ##class(OcuRush.Store.Game).Current().Day
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Kind FROM OcuRush_Store.Scene WHERE Run = ? AND Day = 1 ORDER BY ID", tNew.run)
        While tRS.%Next() {
            Do result.kinds.%Push(tRS.%GetData(1))
        }
        Set tUid = ##class(OcuRush.Engine.Weather).Uid(tNew.run, 1)
        Set tSC = ##class(OcuRush.Product.Dataset).GetRecord(##class(OcuRush.Engine.Weather).#READINGS, tUid, .tReading, {"run": (tNew.run), "day": 1, "eventUid": (tUid)}, .tHttp)
        If $$$ISERR(tSC) || '$IsObject(tReading) Return $$$ERROR($$$GeneralError, "The weather reading of day 1 was not read back (HTTP " _ $Get(tHttp) _ ").")
        Set result.mode = tReading.mode
        Set tPayload = $Select(tReading.payload '= "": {}.%FromJSON(tReading.payload), 1: {})
        Set result.fallback = tPayload.%Get("fallback")
        Set tRows = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID, Kind, Code, Source, Run, Day, Subject, Text FROM OcuRush_Engine.Log WHERE ID > ? AND ID <= ? ORDER BY ID", tLogMark, tLogEnd)
        While tRows.%Next() {
            Set tRow = {"ID": (+tRows.%GetData(1)), "Kind": (tRows.%GetData(2)), "Code": (tRows.%GetData(3)), "Source": (tRows.%GetData(4)), "Run": (tRows.%GetData(5)), "Day": (tRows.%GetData(6)), "Subject": (tRows.%GetData(7)), "Text": (tRows.%GetData(8))}
            Do result.log.%Push(tRow)
        }
    } Catch tEx {
        Return tEx.AsStatus()
    }
    Return $$$OK
}

/// Waits for the forecast fetch that the new game of run <var>run</var> armed ahead of its day 1 to have an outcome, for at most <var>seconds</var> (the elapsed-time
/// counter), polling every <parameter>POLLSECONDS</parameter>. Returns at once when the run holds no forecast call (the weather is recorded) or every one has an outcome. Reads the store only.
ClassMethod AwaitForecast(run As %Integer, seconds As %Numeric) [ Private ]
{
    Set tBegun = ..Tick()
    For {
        Set tPending = 0, tIter = ##class(OcuRush.Store.WeatherCall).Forecasts(run).%GetIterator()
        While tIter.%GetNext(, .tRow) {
            If tRow.outcome = "" Set tPending = 1
        }
        If 'tPending Return
        If ..Seconds(tBegun) >= seconds Return
        Hang ..#POLLSECONDS
    }
}

/// Waits for the day <var>day</var>, whose advance began at the counter value <var>begun</var> (<method>Tick</method>) and returned after <var>call</var> seconds, to leave
/// <b>dayStart</b> (at most <parameter>READYSECONDS</parameter>), reading the state every <parameter>POLLSECONDS</parameter>; <var>reply</var> is the state's reply that showed
/// it. While a scene of the state reads <b>raising</b> (phase 2 did not get it going) it advances again, as AD-2 provides, at most once per
/// <parameter>RERAISESECONDS</parameter>; a refusal <b>day-in-play</b> of that advance is normal, and so is <b>season-over</b>, which the advance gives on the season's last day after its own phase 2 ran again
/// (the wait goes on until the scene leaves <b>raising</b>, or fails at <parameter>READYSECONDS</parameter>); any other error is the day's fault. A page does not advance again, so the number of
/// advances it took is reported (<b>reraised</b>) and <method>Run</method> fails a report that has one. On ready it sets <var>dayRecord</var>'s <b>readySeconds</b>, adds the seconds to
/// <var>record</var>'s <b>advance</b> and sets <var>dayRecord</var>'s <b>probe</b>: <b>{call, queue, scenes, reraised}</b>: <var>call</var>, the seconds the day's analyses
/// waited in the product's queue (<method>QueueSeconds</method> over the call log after <var>mark</var>, an <method>OcuRush.Store.CallLog.LastId</method> taken before the advance), the
/// day's scene count and the advances again. Returns the fault, or "".
ClassMethod Ready(day As %Integer, record As %DynamicObject, dayRecord As %DynamicObject, begun As %Numeric, mark As %Integer, call As %Numeric, Output reply As %DynamicObject) As %String
{
    Set tReraised = 0, tLast = begun
    For {
        Set tSC = ##class(OcuRush.Engine.Turn).State(.reply)
        If $$$ISERR(tSC) Return "Turn.State on day " _ day _ " failed: " _ ..Why(tSC, reply)
        Set tSeconds = ..Seconds(begun)
        If reply.state.game.phase '= "dayStart" Quit
        If tSeconds >= ..#READYSECONDS Return "Day " _ day _ " was still at dayStart after " _ ..#READYSECONDS _ " s: " _ ..SceneStates(reply.state) _ "."
        If ..Raising(reply.state) && (..Tick() - tLast >= ..#RERAISESECONDS) {
            Set tAgain = ""
            Set tSC = ##class(OcuRush.Engine.Turn).Advance(.tAgain)
            Set tLast = ..Tick(), tReraised = tReraised + 1
            If $$$ISERR(tSC) && '($IsObject(tAgain) && ((tAgain.refusal = "day-in-play") || (tAgain.refusal = "season-over"))) Return "Turn.Advance to day " _ day _ " again failed: " _ ..Why(tSC, tAgain)
        }
        Hang ..#POLLSECONDS
    }
    Set dayRecord.readySeconds = tSeconds
    Do record.advance.%Push(tSeconds)
    Set dayRecord.probe = {"call": (call), "queue": (..QueueSeconds(record.run, day, mark)), "scenes": (reply.state.scenes.%Size()), "reraised": (tReraised)}
    Return ""
}

/// 1 when a scene of <var>state</var> reads <b>raising</b>.
ClassMethod Raising(state As %DynamicObject) As %Boolean [ Private ]
{
    Set tIter = state.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        If tScene.status = "raising" Return 1
    }
    Return 0
}

/// The faults for the advances of <var>steps</var> (<method>Tally</method>'s <b>steps.advanceToReady</b>) whose <b>probe</b> counts a <b>reraised</b> above 0, one for each, added to <var>faults</var>: a content gate
/// fails such a day, naming the game and the day, because a player's page does not advance again and a player would have seen the scene fail at the scene time. Pure.
ClassMethod ReraisedFaults(steps As %DynamicArray, faults As %DynamicArray)
{
    Set tIter = steps.%GetIterator()
    While tIter.%GetNext(, .tStep) {
        If '$IsObject(tStep.probe) || (+tStep.probe.reraised < 1) Continue
        Do faults.%Push("Day " _ tStep.day _ " of game " _ tStep.game _ " needed " _ tStep.probe.reraised _ " more advance(s) before every scene was ready; a player's page does not advance again, so a player would have seen the scene fail.")
    }
}

/// The seconds the product's analysis queue added to the day <var>day</var> of run <var>run</var>, from the call-log rows after <var>mark</var> (<method>OcuRush.Store.CallLog.LastId</method>) of that run and
/// day, in id order: a uid's first <b>POST</b> of <b>runissueanalysis/&lt;uid&gt;</b> is its start (later posts of the same uid are ignored) and the first later <b>GET</b>
/// of <b>/issues?</b> with <b>uid=&lt;uid&gt;</b> and no event uid is its take-up by the scene process. Returns the latest take-up less the earliest start, to three
/// decimals, or "" when no start is logged or a started uid has no take-up. Reads the store only; <b>At</b> is parsed (<method>AtSeconds</method>), never a clock.
ClassMethod QueueSeconds(run As %String, day As %Integer, mark As %Integer) As %String
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Method, Path, EventUid, ""At"" FROM OcuRush_Store.CallLog WHERE ID > ? AND Run = ? AND Day = ? ORDER BY ID", +mark, +run, +day)
    Kill tFrom, tTake
    While tRS.%Next() {
        Set tMethod = tRS.%GetData(1), tPath = tRS.%GetData(2)
        If (tMethod = "POST") && (tPath [ "runissueanalysis/") {
            Set tUid = $Piece($Piece(tPath, "runissueanalysis/", 2), "?", 1)
            If (tUid '= "") && '$Data(tFrom(tUid)) Set tFrom(tUid) = ..AtSeconds(tRS.%GetData(4))
        } ElseIf (tMethod = "GET") && (tPath [ "/issues?") && (tRS.%GetData(3) = "") && (tPath [ "uid=") {
            Set tUid = $Piece($Piece(tPath, "uid=", 2), "&", 1)
            If $Data(tFrom(tUid)) && '$Data(tTake(tUid)) Set tTake(tUid) = ..AtSeconds(tRS.%GetData(4))
        }
    }
    Set tUid = $Order(tFrom(""))
    If tUid = "" Return ""
    Set tFirst = "", tLast = ""
    While tUid '= "" {
        If '$Data(tTake(tUid)) || (tFrom(tUid) = "") || (tTake(tUid) = "") Return ""
        If (tFirst = "") || (tFrom(tUid) < tFirst) Set tFirst = tFrom(tUid)
        If (tLast = "") || (tTake(tUid) > tLast) Set tLast = tTake(tUid)
        Set tUid = $Order(tFrom(tUid))
    }
    Return +$FNumber(tLast - tFirst, "", 3)
}

/// The seconds of the call-log time <var>at</var> (<method>OcuRush.Store.CallLog.Stamp</method>'s form, <b>YYYY-MM-DDTHH:MM:SS.fffZ</b>, UTC) since the epoch of
/// <b>$ZDateTimeH</b>, so that two of them can be subtracted: a parse of the text, no clock is read. "" for a text that is not a time.
ClassMethod AtSeconds(at As %String) As %Numeric
{
    Set tHorolog = $ZDateTimeH($Translate($Piece(at, "Z", 1), "T", " "), 3, 1, , , , , , , "")
    If tHorolog = "" Return ""
    Return $Piece(tHorolog, ",", 1) * 86400 + $Piece(tHorolog, ",", 2)
}

/// The <b>At</b> of the first call-log row after <var>mark</var>, "" when there is none: the time of a click's first call.
ClassMethod ClickAt(mark As %Integer) As %String
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT TOP 1 ""At"" FROM OcuRush_Store.CallLog WHERE ID > ? ORDER BY ID", +mark)
    Return $Select(tRS.%Next(): tRS.%GetData(1), 1: "")
}

/// The first fault of the day <var>day</var> that the advance just made (<var>reply</var> is the advance's reply), read before the day's scenes are chosen in, or "": the day's
/// slips against the design's range (<method>SlipFault</method>), the day's kinds of scene (<method>ThreeKindFault</method>) and, when the day has an expiry scene, each crossing part's good lot
/// (<method>GoodLotFaults</method>), over the facts the store holds for the day's <b>supplier</b>, <b>expiry</b> and <b>humidity</b> scenes and the stock the
/// product holds now, read once as <method>OcuRush.Engine.World.Plan</method> reads it. The game is named by its run number, <var>record</var>'s <b>run</b>.
ClassMethod DayFault(day As %Integer, record As %DynamicObject, reply As %DynamicObject) As %String [ Private ]
{
    Set tSC = ##class(OcuRush.Season.Active).Copy(.tSeason)
    If $$$ISERR(tSC) Return "The active season could not be read: " _ $System.Status.GetOneStatusText(tSC)
    Set tDate = $Select($IsObject(reply.game): reply.game.date, 1: "")
    Set tSlips = 0, tLots = "", tKinds = []
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Kind, Facts FROM OcuRush_Store.Scene WHERE Run = ? AND Day = ? AND Kind IN ('supplier', 'expiry', 'humidity')", record.run, day)
    While tRS.%Next() {
        Do tKinds.%Push(tRS.%GetData(1))
        Set tFacts = $Select(tRS.%GetData(2) '= "": {}.%FromJSON(tRS.%GetData(2)), 1: {})
        If tRS.%GetData(1) = "supplier" {
            If tFacts.%GetTypeOf("trucks") = "array" Set tSlips = tSlips + tFacts.trucks.%Size()
        } ElseIf (tRS.%GetData(1) = "expiry") && (tFacts.%GetTypeOf("lots") = "array") {
            Set tLots = tFacts.lots
        }
    }
    Set tFault = ..SlipFault(tSeason.design, record.run, day, tDate, tSlips)
    If tFault '= "" Return tFault
    Set tFault = ..ThreeKindFault(tSeason.design, record.run, day, tDate, tKinds)
    If tFault '= "" Return tFault
    If '$IsObject(tLots) Return ""
    Set tSC = ##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tStock, 1000, {"run": (record.run)})
    If $$$ISERR(tSC) Return "The stock of day " _ day _ " could not be read: " _ $System.Status.GetOneStatusText(tSC)
    Set tFaults = ..GoodLotFaults(tLots, tStock, record.run, day, tDate)
    Return $Select(tFaults.%Size(): tFaults.%Get(0), 1: "")
}

/// The fault of a game day whose slips are outside the design's range, or "". <var>design</var> is the season's <class>OcuRush.Content.Design</class>; <var>game</var>, <var>day</var>
/// and <var>date</var> name the day in the words, and <var>count</var> is the number of trucks that slipped that day (the length of the <b>trucks</b> of the day's
/// <b>supplier</b> scene, 0 with no such scene). A design with no range (<b>slipsPerDayMin</b> and <b>slipsPerDayMax</b> unset) has no fault. Pure.
ClassMethod SlipFault(design, game As %String, day As %Integer, date As %String, count As %Integer) As %String
{
    If (design.slipsPerDayMin = "") || (design.slipsPerDayMax = "") Return ""
    If (count >= design.slipsPerDayMin) && (count <= design.slipsPerDayMax) Return ""
    Return "Day " _ day _ " of game " _ game _ " (" _ date _ ") had " _ count _ " slips; the design asks for " _ design.slipsPerDayMin _ " to " _ design.slipsPerDayMax _ "."
}

/// The fault of a game day that raised a late truck, an expiring lot and damp air together, or "". <var>design</var> is the season's <class>OcuRush.Content.Design</class>; <var>kinds</var> is a dynamic
/// array of the kinds of the day's scenes (<b>supplier</b>, <b>expiry</b>, <b>humidity</b>); <var>game</var>, <var>day</var> and <var>date</var> name the day in the words. A design with no
/// slip range has no fault. Pure.
ClassMethod ThreeKindFault(design, game As %String, day As %Integer, date As %String, kinds As %DynamicArray) As %String
{
    If (design.slipsPerDayMin = "") || (design.slipsPerDayMax = "") Return ""
    Kill tHas
    Set tIter = kinds.%GetIterator()
    While tIter.%GetNext(, .tKind) {
        Set tHas(tKind) = ""
    }
    If '$Data(tHas("supplier")) || '$Data(tHas("expiry")) || '$Data(tHas("humidity")) Return ""
    Return "Day " _ day _ " of game " _ game _ " (" _ date _ ") raised a late truck, an expiring lot and damp air together; a designed week keeps one of the three away."
}

/// The faults of the parts that cross the expiry line on a game day, as a dynamic array of text (empty for none): one for each distinct part of <var>lots</var> (the day's <b>expiry</b>
/// scene's <b>facts.lots</b>, a dynamic array of objects with <b>item</b>) that <class>OcuRush.Engine.Lots</class>.<method>Next</method> finds no good lot for in <var>stock</var> (the lots as the data API lists them) on
/// <var>date</var>, in the order the parts first appear. <var>game</var>, <var>day</var> and <var>date</var> name the day in the words. Pure.
ClassMethod GoodLotFaults(lots As %DynamicArray, stock As %DynamicArray, game As %String, day As %Integer, date As %String) As %DynamicArray
{
    Set tFaults = []
    Kill tSeen
    Set tIter = lots.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        Set tItem = tLot.item
        If $Data(tSeen(tItem)) Continue
        Set tSeen(tItem) = ""
        If '$IsObject(##class(OcuRush.Engine.Lots).Next(stock, tItem, date)) {
            Do tFaults.%Push("Day " _ day _ " of game " _ game _ " (" _ date _ "): the part " _ tItem _ " has a lot crossing the expiry line and no good lot left.")
        }
    }
    Return tFaults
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
    Set tChosen = ..Take(tContentId, tOptionIds, .coverage, record)
    Set tEntry = {"sceneId": (tId), "contentId": (tContentId), "kind": (scene.kind), "facts": (tFacts), "issue": {"triggerObjectId": (tIssue.%Get("triggerObjectId")), "impactedObjectId": (tIssue.%Get("impactedObjectId"))}, "option": (tChosen), "appliedSeconds": "", "status": "", "productStatus": ""}
    Do dayRecord.scenes.%Push(tEntry)
    Set tMark = ##class(OcuRush.Store.CallLog).LastId(), tSentAt = "", tCompletingAt = ""
    Set tClick = ..Tick()
    Set tSC = ##class(OcuRush.Engine.Turn).Choose(tId, tChosen, .tReply)
    If $$$ISERR(tSC) Return "Turn.Choose of the option " _ tChosen _ " of the scene " _ tId _ " failed: " _ ..Why(tSC, tReply)
    For {
        Set tReadBegun = ..Tick()
        Kill ^||OcuRush.StateParts
        Set tSC = ##class(OcuRush.Engine.Turn).State(.tReply)
        If $$$ISERR(tSC) Return "Turn.State after the choice in the scene " _ tId _ " failed: " _ ..Why(tSC, tReply)
        Set tSeconds = ..Seconds(tClick), tRead = ..Seconds(tReadBegun)
        Do ..Watch(tId, tSeconds, .tSentAt, .tCompletingAt)
        Set tStatus = ..DecisionStatus(tReply.state, tId)
        If (tStatus = "applied") || (tStatus = "failed") Quit
        If tSeconds >= ..#APPLIEDSECONDS Return "The decision of the scene " _ tId _ " (option " _ tChosen _ ") was not applied within " _ ..#APPLIEDSECONDS _ " s; it reads '" _ tStatus _ "'."
        Hang ..#CHOICEPOLL
    }
    Set tEntry.status = tStatus
    If tStatus = "failed" Return "The decision of the scene " _ tId _ " (option " _ tChosen _ ") failed: the choice was not carried out."
    Set tEntry.appliedSeconds = tSeconds
    Set tParts = $Get(^||OcuRush.StateParts)
    Set tEntry.probe = {"sent": (tSentAt), "completing": (tCompletingAt), "facts": (..FactSeconds(tId, tMark)), "read": (tRead), "settle": ($ListGet(tParts, 1)), "close": ($ListGet(tParts, 2)), "state": ($ListGet(tParts, 3)), "synchAttempts": ($ListGet(tParts, 4)), "buildAttempts": ($ListGet(tParts, 5)), "lockRows": ($ListGet(tParts, 6)), "at": (..ClickAt(tMark))}
    Do record.click.%Push(tSeconds)
    Return ""
}

/// Reads the decision row of the scene <var>sceneId</var> once and, for each of <var>sent</var> and <var>completing</var> that is still "" while the row reads 1 for it, sets it
/// to <var>seconds</var>, the seconds since the click of the state read just made. Reads the store only.
ClassMethod Watch(sceneId As %String, seconds As %Numeric, ByRef sent As %String, ByRef completing As %String) [ Private ]
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Sent, Completing FROM OcuRush_Store.Decision WHERE SceneId = ?", sceneId)
    If 'tRS.%Next() Return
    If (sent = "") && (+tRS.%GetData(1) = 1) Set sent = seconds
    If (completing = "") && (+tRS.%GetData(2) = 1) Set completing = seconds
}

/// The seconds the product reads of the scene <var>sceneId</var> took: the sum of the <b>Ms</b> of the call-log rows after <var>mark</var> (<method>OcuRush.Store.CallLog.LastId</method>) that carry the scene as their
/// event uid, are <b>GET</b>s and are not on the issues (the choice's acceptance reads those), to the millisecond. Reads the store only.
ClassMethod FactSeconds(sceneId As %String, mark As %Integer) As %Numeric [ Private ]
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT SUM(Ms) FROM OcuRush_Store.CallLog WHERE ID > ? AND EventUid = ? AND Method = 'GET' AND Path NOT LIKE '%/issues%'", mark, sceneId)
    Return $Select(tRS.%Next(): +$FNumber(+tRS.%GetData(1) / 1000, "", 3), 1: 0)
}

/// The option the game <var>record</var> takes in a scene of the content scene <var>contentId</var> whose options are <var>optionIds</var> (a dynamic array of ids in content
/// order): <method>Pick</method>'s with the record's <b>wanted</b> and <b>used</b>. It counts the option in <var>coverage</var> (which lists the scene's options at 0 the first time the scene
/// occurs) and in the record's <b>used</b>.
ClassMethod Take(contentId As %String, optionIds As %DynamicArray, ByRef coverage As %DynamicObject, record As %DynamicObject) As %String [ Private ]
{
    If 'coverage.%IsDefined(contentId) {
        Set tTaken = {}
        Set tIter = optionIds.%GetIterator()
        While tIter.%GetNext(, .tOptionId) {
            Do tTaken.%Set(tOptionId, 0)
        }
        Do coverage.%Set(contentId, tTaken)
    }
    Set tTaken = coverage.%Get(contentId)
    Set tChosen = ..Pick(optionIds, tTaken, record.wanted, record.used)
    Do tTaken.%Set(tChosen, +tTaken.%Get(tChosen) + 1)
    Do record.used.%Set(tChosen, 1, "number")
    Return tChosen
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
/// each registry table in <var>rows</var>, the score of the game's result in <var>scores</var> (when it has one), the games that applied each later effect in <var>later</var> (<b>{&lt;option id&gt;|&lt;seq&gt;: games}</b>) and the played events (<b>{kind, facts, day, contentId, chosen}</b>, <b>chosen</b> being <b>{&lt;option id&gt;: 1}</b> for the options the game's scenes took on days before the event's day, those whose decision read <b>applied</b>) in <var>events</var>.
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
    Set tEarlier = {}
    Set tDays = record.days.%GetIterator()
    While tDays.%GetNext(, .tDay) {
        Set tChosen = {}.%FromJSON(tEarlier.%ToJSON())
        Set tScenes = tDay.scenes.%GetIterator()
        While tScenes.%GetNext(, .tScene) {
            Do events.%Push({"kind": (tScene.kind), "facts": (tScene.facts), "day": (tDay.day), "contentId": (tScene.contentId), "chosen": (tChosen)})
            If tScene.status = "applied" Do tEarlier.%Set(tScene.option, 1, "number")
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
/// times taken; an id it lacks counts 0) holds the lowest count for, the first in content order among equals. With <var>wanted</var> (<b>{&lt;option id&gt;: 1}</b>, "" for
/// none) it first looks only at the options that are in <var>wanted</var> and not in <var>used</var> (<b>{&lt;option id&gt;: 1}</b>, the options the game already took): when
/// there is one it is the least taken of them, and otherwise the choice is as above. Pure.
ClassMethod Pick(optionIds As %DynamicArray, taken As %DynamicObject, wanted As %DynamicObject = "", used As %DynamicObject = "") As %String
{
    If $IsObject(wanted) {
        Set tBest = "", tLeast = ""
        Set tIter = optionIds.%GetIterator()
        While tIter.%GetNext(, .tId) {
            If 'wanted.%IsDefined(tId) || ($IsObject(used) && used.%IsDefined(tId)) Continue
            Set tCount = +taken.%Get(tId)
            If (tBest = "") || (tCount < tLeast) Set tBest = tId, tLeast = tCount
        }
        If tBest '= "" Return tBest
    }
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
/// event</b>. Each event is asked with its own <b>chosen</b> (the options of the game's earlier days; an event with none counts none). Pure.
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
            If ##class(OcuRush.Engine.Scenes).Choose(tEvent.kind, tEvent.facts, tEvent.day, tAlone, $Select($IsObject(tEvent.chosen): tEvent.chosen, 1: "")) '= tScene.id Continue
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
