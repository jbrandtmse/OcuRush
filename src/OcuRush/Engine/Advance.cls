/// The advance of the game from one day to the next (AD-2, AD-16), in two phases. <method>Advance</method> first reruns phase 2
/// of a day still <b>raising</b>, settles the day's scenes (<method>Settle</method>: <b>ready</b> once the product took up the issue, <b>failed</b> when it did not, when the
/// product never raised it or when it no longer holds it), checks that the
/// game may advance and plans the next day's world step with no lock held. When the season's design names recorded weather samples it then
/// calls <b>OcuRush Weather</b> (<class>OcuRush.Engine.Weather</class>) for the day's reading, still with no lock held and before phase 1, so
/// that the reading, made from the forecast kept ahead of the advance or from the day's recorded sample, is written and read back before the day's events are detected (AD-14); the summary carries it in <b>weather</b> once
/// phase 1 has committed the day. It then works out the consequences that earlier choices set for the day (<method>OcuRush.Engine.Later.Work</method>, Story 3.4), still
/// with no lock held, and detects the day's events on the stock those consequences leave
/// (<class>OcuRush.Engine.Expiry</class> for the lots that cross the line, <class>OcuRush.Engine.LateTrucks</class> for the day's slipped trucks,
/// <class>OcuRush.Engine.Humidity</class> for a reading at or above the season's damp-air line), chooses each event's scene (<class>OcuRush.Engine.Scenes</class>, given the options the run's applied decisions took on earlier days, <method>OcuRush.Store.Decision.Chosen</method>) and runs
/// <method>Commit</method> (phase 1) and <method>Raise</method> (phase 2). Once the day is committed, and before phase 2, it asks
/// <method>OcuRush.Engine.Weather.Ahead</method> to arm the forecast fetch for the next day, which the weather item runs in the background and never on the
/// advance's path.
/// <p>Phase 1 runs under the world lock (<class>OcuRush.Engine.WorldLock</class>) in one transaction: the refusal check, the
/// world step, the consequences that earlier choices set for the day (<method>OcuRush.Engine.Later.Apply</method>: the lots' quantities, the ledger lines and the rows <b>applied</b>), the day's event rows, the day's <class>OcuRush.Store.Scene</class> rows and the game row, <b>raising</b>. It makes no
/// REST, cube or production call. Any error or refusal rolls all of it back. Phase 2 runs outside the lock and is idempotent: it
/// synchronizes the cubes, raises the issues of each kind's KPI, finds each scene's issue, starts an analysis where the kind
/// names an analysis service, and opens the day once every scene has its issue. A scene whose issue phase 2 cannot find or start stays
/// <b>raising</b>, with the product's error in <class>OcuRush.Engine.Log</class>, and fails once <parameter>SCENESECONDS</parameter>
/// have passed since phase 1 (<method>Settle</method>), which then opens the day: a scene that does not get going does not block the day.</p>
/// <p>An advance moves the game from day <i>d</i> to <i>d</i> + 1. Before its refusal check it finishes day <i>d</i> (phase 2 of
/// a day still <b>raising</b>, and <method>Settle</method>) and repairs earlier choices (<method>Repair</method>), which may write; the refusal itself writes nothing.
/// An advance that found the day <b>raising</b> and, once it was finished, no refusal, stops there: it answers that day with its events and plans
/// no other, so a retried advance never plays two days. Its codes:
/// <b>reset-in-progress</b>, <b>no-game</b>, <b>season-over</b>, <b>day-in-play</b> (a scene of the day that is neither
/// <b>failed</b> nor <b>applied</b> blocks the day) and <b>game-moved-on</b> (the game or the run changed after the plan was made). The summary of
/// <method>Advance</method> is <b>{refusal, run, day, date, world, weather, events}</b>: <b>refusal</b> is the code or "", <b>world</b> the
/// plan of <class>OcuRush.Engine.World</class>, <b>weather</b> the day's reading (<method>OcuRush.Engine.Weather.Call</method>) or "" when the season
/// names no sample, and <b>events</b> an array of <b>{uid, kind, scene, facts}</b>; <b>day</b>,
/// <b>date</b>, <b>world</b>, <b>weather</b> and <b>events</b> are set once phase 1 has committed the day, and are empty otherwise; an advance that only finished a
/// <b>raising</b> day sets <b>day</b>, <b>date</b> and <b>events</b> (the day's scenes, with no facts) and leaves <b>world</b> and <b>weather</b> empty.</p>
Class OcuRush.Engine.Advance Extends %RegisteredObject
{

/// The class whose <b>Plan</b> and <b>Apply</b> make the day's world step; a test double may name another.
Parameter WORLD = "OcuRush.Engine.World";

/// The class whose methods write the day's event rows; a test double may name another.
Parameter GATEWAY = "OcuRush.Product.World";

/// The class whose <b>SampleFor</b> and <b>Call</b> make the day's weather reading; a test double may name another.
Parameter WEATHER = "OcuRush.Engine.Weather";

/// The scene time (AD-16): the seconds that the product has to raise a scene's issue after phase 1 wrote the scene, and to take it up
/// into its workflow after phase 2 found it. <method>Overdue</method> decides both waits.
Parameter SCENESECONDS = 10;

/// The text of a scene that failed because the product did not take up its issue, in plain words, with the slot <b>{seconds}</b> for the scene time
/// (<method>Words</method> fills it).
Parameter FAILEDTEXT = "The product did not take up this scene's issue within {seconds} seconds, so the day goes on without it.";

/// The text of a scene that failed because the product did not raise its issue, in plain words, with the slot <b>{seconds}</b> for the scene time
/// (<method>Words</method> fills it).
Parameter NOISSUETEXT = "The product did not raise this scene's issue within {seconds} seconds, so the day goes on without it. Play the day's other scenes, then go on to the next day.";

/// The text of a scene that failed because the product no longer holds its issue, in plain words.
Parameter GONETEXT = "The product no longer holds this scene's issue, so the day goes on without it. Play the day's other scenes, then go on to the next day.";

/// The <b>Source</b> of the engine log's rows of <method>Raise</method>.
Parameter RAISESOURCE = "OcuRush.Engine.Advance:Raise";

/// The <b>Source</b> of the engine log's rows of <method>Settle</method>.
Parameter SETTLESOURCE = "OcuRush.Engine.Advance:Settle";

/// The <b>Source</b> of the engine log's rows of <method>Repair</method>.
Parameter REPAIRSOURCE = "OcuRush.Engine.Advance:Repair";

/// The words of the text <var>text</var> (<parameter>FAILEDTEXT</parameter> or <parameter>NOISSUETEXT</parameter>) with <b>{seconds}</b> replaced by this class's
/// <parameter>SCENESECONDS</parameter>: the words a failed scene's message holds and the state shows. A text without the slot is returned as it is. Pure.
ClassMethod Words(text As %String) As %String
{
    Return $Replace(text, "{seconds}", ##class(OcuRush.Engine.Advance).#SCENESECONDS)
}

/// The tries of the advance's repair of one decision, after which the decision is left as it is.
Parameter REPAIRATTEMPTS = 2;

/// The words of the product's refusal to start an analysis of an issue whose last analysis is still running.
Parameter STILLRUNNING = "is still running";

/// Moves the game to the next day and returns its summary in <var>summary</var>. The steps, in order: phase 2 of a day that is
/// still <b>raising</b> (an error of the lock or the store is returned); <method>Settle</method> with its read of the issues of the <b>ready</b> scenes (an error is returned); <method>Repair</method> (an error is returned); the refusal check; the plan of the next day's world
/// step, with no lock held; the day's weather reading (a call that makes no request when the day's reading is already written, and an error
/// that names the day when it was not written, so that nothing of the day is); the consequences that earlier choices set for the day, worked out on the
/// planned stock with no lock held (<method>OcuRush.Engine.Later.Work</method>, which writes nothing; an error is returned); the day's events; phase 1; the arming of the forecast fetch for the next
/// day (<method>OcuRush.Engine.Weather.Ahead</method>, which never throws); phase 2. A refusal is returned as an error in plain words, with its code in
/// <b>summary.refusal</b>; the refusal writes nothing, though the first three steps may already have written (day <i>d</i> finished, earlier choices repaired). A plan
/// that went stale before phase 1 fails <b>Apply</b>, rolls phase 1 back and is returned; the plan is not made again. An error of the work on one due consequence row (<method>OcuRush.Engine.Later.Work</method>,
/// or its <b>Apply</b> in phase 1, which rolls back) is counted for that row once the world lock is released (<method>OcuRush.Engine.Later.CountError</method>), and the error is returned: at
/// <parameter>OcuRush.Engine.Later.LATERATTEMPTS</parameter> errors the row is <b>failed</b> and the next advance goes on without it. The day's weather reading,
/// written before phase 1, stays, and a retried day reads it again. The
/// summary's <b>day</b>, <b>date</b>, <b>world</b>, <b>weather</b>, <b>events</b> and <b>overnight</b> (the overnight entries of the consequences that phase 1 applied) are set only once phase 1 has committed the day. A scene whose issue
/// phase 2 did not find leaves the day <b>raising</b> with the status OK (<method>Raise</method>); the next call finishes it. When the game was
/// <b>raising</b> as the call began and the refusal check passes (no live scene is left), the call plans nothing: it returns OK with the game's
/// <b>day</b> and <b>date</b>, <b>world</b> and <b>weather</b> "", <b>events</b> the day's scenes as <b>{uid, kind, scene, facts}</b> with <b>facts</b> "" and <b>overnight</b> [].
ClassMethod Advance(Output summary As %DynamicObject) As %Status
{
    Set summary = {"refusal": "", "run": (##class(OcuRush.Engine.Reset).Run()), "day": "", "date": "", "world": "", "weather": "", "events": [], "overnight": []}
    Try {
        Set tGame = ##class(OcuRush.Store.Game).Current()
        Set tWasRaising = ($IsObject(tGame) && (tGame.Status = "raising"))
        If tWasRaising {
            $$$ThrowOnError(..Raise())
        }
        $$$ThrowOnError(..Settle(1))
        $$$ThrowOnError(..Repair())
        Set tGame = ##class(OcuRush.Store.Game).Current()
        Set tMessage = ..Refusal(tGame, "", .tCode)
        If tMessage '= "" {
            Set summary.refusal = tCode
            Return $$$ERROR($$$GeneralError, tMessage)
        }
        If tWasRaising {
            Set summary.day = tGame.Day, summary.date = tGame.Date
            Set tIds = ##class(OcuRush.Store.Scene).ForDay(summary.run, tGame.Day).%GetIterator()
            While tIds.%GetNext(, .tId) {
                Set tScene = ##class(OcuRush.Store.Scene).%OpenId(tId)
                Do summary.events.%Push({"uid": (tScene.SceneId), "kind": (tScene.Kind), "scene": (tScene.ContentId), "facts": ""})
            }
            Return $$$OK
        }
        Set tDay = tGame.Day + 1
        $$$ThrowOnError($ClassMethod(..#WORLD, "Plan", tDay, .tPlan, .tStock))
        $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
        Set tSample = $ClassMethod(..#WEATHER, "SampleFor", tSeason, tPlan.date), tWeather = ""
        If tSample '= "" {
            $$$ThrowOnError($ClassMethod(..#WEATHER, "Call", tPlan.run, tDay, tPlan.date, tSample, .tWeather))
        }
        Set tSC = ##class(OcuRush.Engine.Later).Work(tPlan.run, tDay, tPlan.date, tStock, .tLater, .tStock, .tLaterFailed)
        If $$$ISERR(tSC) Return ..CountLater(tSC, tPlan.run, tLaterFailed)
        Set tPrevious = $Select(tDay = 1: tSeason.dayZero, 1: tSeason.days.GetAt(tDay - 1).date)
        Set tCandidates = []
        Set tFacts = ##class(OcuRush.Engine.Expiry).Detect(tStock, tPrevious, tPlan.date)
        If tFacts '= "" Do tCandidates.%Push({"kind": "expiry", "facts": (tFacts)})
        Set tFacts = ##class(OcuRush.Engine.LateTrucks).Detect(tPlan.slips)
        If tFacts '= "" Do tCandidates.%Push({"kind": "supplier", "facts": (tFacts)})
        Set tFacts = ##class(OcuRush.Engine.Humidity).Detect(tWeather, tSeason.rules.humidity, tStock, tPlan.date)
        If tFacts '= "" Do tCandidates.%Push({"kind": "humidity", "facts": (tFacts)})
        $$$ThrowOnError(##class(OcuRush.Store.Decision).Chosen(tPlan.run, tDay, .tChosen))
        $$$ThrowOnError(..Events(tPlan.run, tDay, tCandidates, tSeason, .tEvents, tChosen))
        Set tSC = ..Commit(tPlan, tEvents, .tRefusal, tLater, .tLaterFailed)
        Set summary.refusal = tRefusal
        If $$$ISERR(tSC) Return ..CountLater(tSC, tPlan.run, tLaterFailed)
        Set summary.day = tDay, summary.date = tPlan.date, summary.world = tPlan, summary.weather = tWeather, summary.events = tEvents, summary.overnight = []
        Set tEntries = tLater.%GetIterator()
        While tEntries.%GetNext(, .tEntry) {
            If $IsObject(tEntry.view) Do summary.overnight.%Push(tEntry.view)
        }
        Do $ClassMethod(..#WEATHER, "Ahead", tPlan.run, tDay, $Select(tDay < tSeason.days.Count(): tDay + 1, 1: ""))
        $$$ThrowOnError(..Raise())
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The error <var>status</var> of the work on a day's due consequences (<method>OcuRush.Engine.Later.Work</method> or the commit of <method>Later.Apply</method>), after the
/// work was rolled back and the world lock was released: when <var>failed</var> is the id of the row that gave it, the row's failure is counted for run <var>run</var>
/// (<method>OcuRush.Engine.Later.CountError</method>, which writes the engine-log row when the row became <b>failed</b>). Returns <var>status</var>, with the error of the count added
/// to it when counting failed.
ClassMethod CountLater(status As %Status, run As %Integer, failed As %String) As %Status [ Private ]
{
    If failed = "" Return status
    Set tCount = ##class(OcuRush.Engine.Later).CountError(failed, run, ##class(OcuRush.Engine.Log).StatusText(status))
    If $$$ISERR(tCount) Return $System.Status.AppendStatus(status, tCount)
    Return status
}

/// The day's events for day <var>day</var> of run <var>run</var> in <var>events</var>, a dynamic array of
/// <b>{uid, kind, scene, facts}</b>. <var>candidates</var> is a dynamic array of <b>{kind, facts}</b>, the events the detectors
/// proposed; <var>season</var> is the season (<class>OcuRush.Content.Season</class> with its scenes). At most
/// <b>season.rules.maxScenesPerDay</b> candidates are kept, in the order of the vocabulary's event kinds. Each event's uid is
/// <b>OCR-&lt;run&gt;-D&lt;day&gt;-&lt;kind&gt;-&lt;n&gt;</b>, <b>n</b> counting from 1 in each kind, and its <b>scene</b> is the scene
/// <method>OcuRush.Engine.Scenes.Choose</method> picks. Returns an error that names the event's uid when no scene matches one: a
/// play-through error (AD-16). <var>chosen</var> is the options the run's applied decisions took on days before <var>day</var>
/// (<method>OcuRush.Store.Decision.Chosen</method>), "" for none, and goes to <method>OcuRush.Engine.Scenes.Choose</method> unchanged. Pure.
ClassMethod Events(run As %Integer, day As %Integer, candidates As %DynamicArray, season, Output events As %DynamicArray, chosen = "") As %Status
{
    Set events = []
    Kill tByKind
    Set tKinds = ##class(OcuRush.Content.Vocabulary).Get().kinds
    For i = 0:1:tKinds.%Size() - 1 {
        Set tOrder(tKinds.%Get(i)) = i
    }
    Set tN = 0
    Set tIter = candidates.%GetIterator()
    While tIter.%GetNext(, .tCandidate) {
        Set tN = tN + 1
        Set tRank = $Get(tOrder(tCandidate.kind), tKinds.%Size())
        Set tByKind(tRank, tN) = tCandidate
    }
    Kill tSeq
    Set tKept = 0, tRank = ""
    For {
        Set tRank = $Order(tByKind(tRank))
        Quit:tRank=""
        Set tN = ""
        For {
            Set tN = $Order(tByKind(tRank, tN), 1, tCandidate)
            Quit:tN=""
            If tKept >= season.rules.maxScenesPerDay Quit
            Set tKept = tKept + 1
            Set tSeq(tCandidate.kind) = $Get(tSeq(tCandidate.kind)) + 1
            Set tUid = ##class(OcuRush.Engine.Snapshot).#GAMEPREFIX _ run _ "-D" _ day _ "-" _ tCandidate.kind _ "-" _ tSeq(tCandidate.kind)
            Set tScene = ##class(OcuRush.Engine.Scenes).Choose(tCandidate.kind, tCandidate.facts, day, season.sceneObjects, chosen)
            If tScene = "" {
                Return $$$ERROR($$$GeneralError, "The event " _ tUid _ " matches no scene of the season " _ season.id _ ", so the day was not advanced.")
            }
            Do events.%Push({"uid": (tUid), "kind": (tCandidate.kind), "scene": (tScene), "facts": (tCandidate.facts)})
        }
    }
    Return $$$OK
}

/// Phase 1. Under the world lock and in one transaction: the refusal check (the authoritative one, on the game row as it is stored,
/// read again under the lock), the world step
/// (<parameter>WORLD</parameter> <b>Apply</b> of <var>plan</var>), then, when <var>later</var> is a dynamic array (the entries of <method>OcuRush.Engine.Later.Work</method>), the consequences due that day
/// (<method>OcuRush.Engine.Later.Apply</method>: their lot writes, ledger lines and rows <b>applied</b>), one event row for each of <var>events</var> but a <b>humidity</b> one (its
/// event row is the day's reading, AD-2) through <parameter>GATEWAY</parameter> with its facts as JSON text, its <class>OcuRush.Store.Scene</class>
/// row (<b>raising</b>, with the event's facts as JSON text in <b>Facts</b>), and the game row at the plan's day and date, <b>raising</b>; then the commit. Any error or refusal rolls back this method's own
/// transaction level, which undoes every write, and the lock is released on every path. <var>refusal</var> returns the refusal's
/// code, "" when there was none; a refusal is recorded in <class>OcuRush.Engine.Log</class> (a <b>refusal</b> with its code, source
/// <b>OcuRush.Engine.Advance:Commit</b>), held while the transaction is open and flushed after its commit or rollback. Each scene's
/// <b>RaisedAt</b> is the elapsed-time counter (<method>Now</method>) at its write: the scene time of a scene that stays <b>raising</b> counts
/// from it. <var>failed</var> is the id of the consequence row whose <method>OcuRush.Engine.Later.Apply</method> gave the error that failed the phase, "" for any other outcome. Makes no REST, cube or production call.
ClassMethod Commit(plan As %DynamicObject, events As %DynamicArray, Output refusal As %String, later As %DynamicArray = "", Output failed As %String) As %Status
{
    Set refusal = "", failed = ""
    Set tSC = ##class(OcuRush.Engine.WorldLock).Take()
    If $$$ISERR(tSC) Return tSC
    TStart
    Try {
        Set tGame = ##class(OcuRush.Store.Game).Current()
        If $IsObject(tGame) $$$ThrowOnError(tGame.%Reload())
        Set tMessage = ..Refusal(tGame, plan, .tCode)
        If tMessage '= "" {
            Set refusal = tCode
            Do ##class(OcuRush.Engine.Log).Refusal("OcuRush.Engine.Advance:Commit", tCode, tMessage, plan.run, plan.day, "")
            $$$ThrowStatus($$$ERROR($$$GeneralError, tMessage))
        }
        $$$ThrowOnError($ClassMethod(..#WORLD, "Apply", plan))
        If $IsObject(later) $$$ThrowOnError(##class(OcuRush.Engine.Later).Apply(plan.run, plan.day, plan.date, later, .failed))
        Set tIter = events.%GetIterator()
        While tIter.%GetNext(, .tEvent) {
            If tEvent.kind '= "humidity" {
                $$$ThrowOnError($ClassMethod(..#GATEWAY, "InsertEvent", tEvent.uid, plan.run, plan.day, plan.date, tEvent.kind, tEvent.facts.%ToJSON()))
            }
            Set tScene = ##class(OcuRush.Store.Scene).%New()
            Set tScene.SceneId = tEvent.uid, tScene.ContentId = tEvent.scene, tScene.Kind = tEvent.kind, tScene.Facts = tEvent.facts.%ToJSON()
            Set tScene.Run = plan.run, tScene.Day = plan.day, tScene.Status = "raising", tScene.RaisedAt = ..Tick()
            $$$ThrowOnError(tScene.%Save())
        }
        Set tGame.Day = plan.day, tGame.Date = plan.date, tGame.Status = "raising"
        $$$ThrowOnError(tGame.%Save())
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    If $$$ISOK(tSC) {
        TCommit
    } Else {
        TRollback 1
    }
    Do ##class(OcuRush.Engine.WorldLock).Release()
    Do ##class(OcuRush.Engine.Log).Flush()
    Return tSC
}

/// Phase 2. Returns at once, sending nothing, unless the game's day is <b>raising</b>. Otherwise, outside the lock and with the
/// context <b>{run, day}</b> (and <b>eventUid</b> on a call for one scene): synchronizes the cubes
/// (<method>OcuRush.Engine.Reset.SyncCubes</method>) so the event cube lists the day's rows; raises the issues of the KPI of each
/// kind of the day's scenes; finds the issue of each scene still <b>raising</b> through the issues the product holds for its event
/// (exactly one is expected); starts an analysis through <method>AnalysisService</method> when
/// it names a process and the issue holds no analysis yet; and gives each scene it found its issue and opens the day when no scene of
/// it is still <b>raising</b> (<method>MarkOpen</method>). Whether the issue holds an
/// analysis is read from the issue's <b>latestAnalysis</b> (the list of issues does not carry it). The product answers that read with
/// HTTP 500 while the issue's analysis runs a custom process; on that answer the start is sent, and the product's refusal because the
/// issue's last analysis is still running means the analysis was started before, as does the same refusal after any read.
/// A scene that phase 2 cannot get going stays <b>raising</b> with no issue and the game stays <b>raising</b>: the cube sync fails, the kind has no
/// KPI definition, the KPI raise fails, the list of issues cannot be read or holds 0 issues or more than 1 for the scene, or the
/// analysis read or start fails. Each such error is one <b>failure</b> row of <class>OcuRush.Engine.Log</class>, code <b>raise-error</b>, source
/// <parameter>RAISESOURCE</parameter>, with the run, the day and the scene (the kind for an error of a kind, no subject for the cube sync, which
/// concerns the whole day), and is not returned; the next
/// call runs the whole phase again, and <method>Settle</method> fails the scene once the scene time has passed. An error of the lock or the store
/// is returned.
ClassMethod Raise() As %Status
{
    Try {
        Set tGame = ##class(OcuRush.Store.Game).Current()
        If '$IsObject(tGame) || (tGame.Status '= "raising") Return $$$OK
        Set tRun = ##class(OcuRush.Engine.Reset).Run(), tDay = tGame.Day
        Do ..Find(tRun, tDay, .tIssues)
        $$$ThrowOnError(..MarkOpen(tRun, tDay, tIssues))
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The work of <method>Raise</method> that calls the product: in <var>issues</var> a dynamic object of the id of each <b>raising</b> scene of day
/// <var>day</var> of run <var>run</var> whose issue was found, and whose analysis was started where the kind names one, to the issue's uid.
/// A product or definition error is logged (<method>LogRaise</method>) and the scene or kind it concerns is left out; the error is not returned.
ClassMethod Find(run As %Integer, day As %Integer, Output issues As %DynamicObject) [ Private ]
{
    Set issues = {}
    Set tContext = {"run": (run), "day": (day)}
    Set tSC = ##class(OcuRush.Engine.Reset).SyncCubes()
    If $$$ISERR(tSC) {
        Do ..LogRaise(run, day, "", "The cubes could not be synchronized, so the day's issues were not raised: " _ ##class(OcuRush.Engine.Log).StatusText(tSC))
        Return
    }
    Kill tKinds, tPending, tUnraised
    Set tIds = ##class(OcuRush.Store.Scene).ForDay(run, day).%GetIterator()
    While tIds.%GetNext(, .tId) {
        Set tScene = ##class(OcuRush.Store.Scene).%OpenId(tId)
        Set tKinds(tScene.Kind) = ""
        If tScene.Status = "raising" Set tPending(tScene.SceneId) = tScene.Kind
    }
    Set tKind = ""
    For {
        Set tKind = $Order(tKinds(tKind))
        Quit:tKind=""
        Set tDefinition = ##class(OcuRush.Install.KpiDefinitions).ForKind(tKind)
        If '$IsObject(tDefinition) {
            Do ..LogRaise(run, day, tKind, "No issue-raising KPI is defined for the event kind " _ tKind _ ", so the day's issues of that kind were not raised.")
            Set tUnraised(tKind) = ""
            Continue
        }
        Set tSC = ##class(OcuRush.Product.Issues).RaiseKpiIssues(tDefinition.name, , tContext)
        If $$$ISERR(tSC) {
            Do ..LogRaise(run, day, tKind, "The KPI " _ tDefinition.name _ " could not raise the day's issues of the event kind " _ tKind _ ": " _ ##class(OcuRush.Engine.Log).StatusText(tSC))
            Set tUnraised(tKind) = ""
        }
    }
    Set tSceneId = ""
    For {
        Set tSceneId = $Order(tPending(tSceneId), 1, tKind)
        Quit:tSceneId=""
        If $Data(tUnraised(tKind)) Continue
        Set tSceneContext = {"run": (run), "day": (day), "eventUid": (tSceneId)}
        Set tSC = ##class(OcuRush.Product.Dataset).ListRecords("issues", .tFound, 1000, tSceneContext, {"impactedObjectId": (tSceneId)})
        If $$$ISERR(tSC) {
            Do ..LogRaise(run, day, tSceneId, "The issues of the scene " _ tSceneId _ " could not be read: " _ ##class(OcuRush.Engine.Log).StatusText(tSC))
            Continue
        }
        If tFound.%Size() '= 1 {
            Do ..LogRaise(run, day, tSceneId, "The product holds " _ tFound.%Size() _ " issues for the scene " _ tSceneId _ ", not 1, so no issue was taken for it.")
            Continue
        }
        Set tIssue = tFound.%Get(0).uid
        Set tSC = ..Analyze(tIssue, tKind, tSceneContext)
        If $$$ISERR(tSC) {
            Do ..LogRaise(run, day, tSceneId, "The analysis of the issue of the scene " _ tSceneId _ " could not be started: " _ ##class(OcuRush.Engine.Log).StatusText(tSC))
            Continue
        }
        Do issues.%Set(tSceneId, tIssue)
    }
}

/// Starts the analysis of the issue <var>issue</var> of an event of kind <var>kind</var> with <var>context</var> when the kind names an
/// analysis service (<method>AnalysisService</method>) and the issue holds no analysis yet (see <method>Raise</method> for how that is read and
/// what the product's answers mean). Returns the error of the read or the start, else OK.
ClassMethod Analyze(issue As %String, kind As %String, context As %DynamicObject) As %Status [ Private ]
{
    Set tService = ..AnalysisService(kind)
    If tService = "" Return $$$OK
    Set tSC = ##class(OcuRush.Product.Dataset).GetRecord("issues", issue, .tRecord, context, .tHttp)
    If $$$ISOK(tSC) {
        Set tStart = (tRecord.%Get("latestAnalysis") = "")
    } ElseIf tHttp = 500 {
        Set tStart = 1
    } Else {
        Return tSC
    }
    If 'tStart Return $$$OK
    Set tSC = ##class(OcuRush.Product.Issues).StartAnalysis(issue, tService, context, .tHttp)
    If $$$ISERR(tSC) && '((tHttp = 400) && ($System.Status.GetErrorText(tSC) [ ..#STILLRUNNING)) Return tSC
    Return $$$OK
}

/// One <b>failure</b> row of the engine log of an error of phase 2: code <b>raise-error</b>, source <parameter>RAISESOURCE</parameter>, the run
/// <var>run</var>, the day <var>day</var>, <var>subject</var> (a scene id or an event kind) and the words <var>text</var>.
ClassMethod LogRaise(run As %Integer, day As %Integer, subject As %String, text As %String) [ Private ]
{
    Do ##class(OcuRush.Engine.Log).Failure(..#RAISESOURCE, "raise-error", text, run, day, subject)
}

/// Finishes the scenes of the day, by the game's status:
/// <ul>
/// <li><b>raising</b>: marks <b>failed</b> each <b>raising</b> scene whose scene time has passed since phase 1 (<method>Overdue</method>) with the plain
/// message <parameter>NOISSUETEXT</parameter> (filled by <method>Words</method>) and the log code <b>scene-not-raised</b>, then opens the day when no scene is left <b>raising</b>
/// (<method>MarkOpen</method>), and goes on as for an open day. While a scene is still within its scene time it changes nothing and takes no lock.
/// It makes no product call.</li>
/// <li><b>open</b>: settles each <b>raised</b> scene by what the product holds for its issue. First the product's status task runs once for the
/// whole call (<method>OcuRush.Product.Analysis.StampAnalyses</method>): it moves an issue whose analysis waits on its workflow task, which the
/// scene process sends, to <b>workflow</b>, which the product otherwise does once a minute. Then each scene's issue is read
/// outside the lock through the data API's list of issues (<method>ReadIssue</method>; an empty list means it is gone). An issue at
/// <b>workflow</b> makes the scene <b>ready</b> (<method>MarkScene</method>). Otherwise, once <method>Overdue</method> holds for the time phase 2 found
/// the issue, a scene whose issue is gone or is at any other status is marked <b>failed</b> with the plain message
/// <parameter>FAILEDTEXT</parameter> (filled by <method>Words</method>) and the log code <b>scene-not-taken-up</b>. With <var>readyToo</var> 1 (the advance's call) it also reads the issue of each
/// <b>ready</b> scene that has no choice in flight, and marks <b>failed</b> with <parameter>GONETEXT</parameter> and the code <b>scene-issue-gone</b>
/// one whose issue the product no longer holds. A choice is in flight (AD-3, <method>InFlight</method>) while the product's confirmation of its
/// decision is <b>awaiting</b>, whatever the decision's own status.</li></ul>
/// Each move to <b>failed</b> is one <b>failure</b> row of the engine log, source <parameter>SETTLESOURCE</parameter>. A failed scene does not block the day.
ClassMethod Settle(readyToo As %Boolean = 0) As %Status
{
    Try {
        Set tGame = ##class(OcuRush.Store.Game).Current()
        If '$IsObject(tGame) Return $$$OK
        Set tRun = ##class(OcuRush.Engine.Reset).Run(), tDay = tGame.Day
        If tGame.Status = "raising" {
            Set tLeft = 0
            Set tIds = ##class(OcuRush.Store.Scene).ForDay(tRun, tDay).%GetIterator()
            While tIds.%GetNext(, .tId) {
                Set tScene = ##class(OcuRush.Store.Scene).%OpenId(tId)
                If tScene.Status '= "raising" Continue
                If '..Overdue(tScene.RaisedAt, ..Tick()) {
                    Set tLeft = tLeft + 1
                    Continue
                }
                $$$ThrowOnError(..MarkScene(tScene.SceneId, tRun, "failed", ..Words(..#NOISSUETEXT), "raising", "scene-not-raised"))
            }
            If tLeft Return $$$OK
            $$$ThrowOnError(..MarkOpen(tRun, tDay, {}))
            Set tGame = ##class(OcuRush.Store.Game).Current()
            If '$IsObject(tGame) Return $$$OK
            $$$ThrowOnError(tGame.%Reload())
        }
        If tGame.Status '= "open" Return $$$OK
        Kill tRaised, tReady
        Set tIds = ##class(OcuRush.Store.Scene).ForDay(tRun, tDay).%GetIterator()
        While tIds.%GetNext(, .tId) {
            Set tScene = ##class(OcuRush.Store.Scene).%OpenId(tId)
            If tScene.Status = "raised" Set tRaised(tScene.SceneId) = $ListBuild(tScene.IssueId, tScene.RaisedAt)
            If readyToo && (tScene.Status = "ready") && '..InFlight(tScene.SceneId, tRun) Set tReady(tScene.SceneId) = tScene.IssueId
        }
        If $Data(tRaised) {
            $$$ThrowOnError(##class(OcuRush.Product.Analysis).StampAnalyses())
            Set tSceneId = ""
            For {
                Set tSceneId = $Order(tRaised(tSceneId), 1, tData)
                Quit:tSceneId=""
                Set tContext = {"run": (tRun), "day": (tDay), "eventUid": (tSceneId)}
                Set tGone = ..ReadIssue($List(tData, 1), tContext, .tRecord)
                If 'tGone && ($ZConvert(tRecord.%Get("status"), "L") = "workflow") {
                    $$$ThrowOnError(..MarkScene(tSceneId, tRun, "ready", ""))
                    Continue
                }
                If '..Overdue($List(tData, 2), ..Tick()) Continue
                $$$ThrowOnError(..MarkScene(tSceneId, tRun, "failed", ..Words(..#FAILEDTEXT), "raised", "scene-not-taken-up"))
            }
        }
        Set tSceneId = ""
        For {
            Set tSceneId = $Order(tReady(tSceneId), 1, tIssue)
            Quit:tSceneId=""
            Set tContext = {"run": (tRun), "day": (tDay), "eventUid": (tSceneId)}
            If ..ReadIssue(tIssue, tContext, .tRecord) {
                $$$ThrowOnError(..MarkScene(tSceneId, tRun, "failed", ..#GONETEXT, "ready", "scene-issue-gone"))
            }
        }
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// 1 when a scene time that began at <var>since</var> has passed at <var>now</var>, both readings of the elapsed-time counter
/// (<method>Now</method>): <var>now</var> is <parameter>SCENESECONDS</parameter> or more after <var>since</var>, or before it (the counter was
/// restarted). Pure.
ClassMethod Overdue(since As %Numeric, now As %Numeric) As %Boolean
{
    Return ((now - since >= ..#SCENESECONDS) || (now < since))
}

/// 1 when the scene <var>sceneId</var> of run <var>run</var> has a choice in flight (AD-3): the product's confirmation of its decision is still
/// <b>awaiting</b>, whether the decision reads <b>pending</b> or <b>failed</b>, since the advance may not read the issue from the product until that
/// status is final; <b>OcuRush Choice</b> records a final one within <parameter>OcuRush.Production.ChoiceOperation.CONFIRMSECONDS</parameter> of the
/// completion's return. Reads by SQL, with no lock;
/// throws a status when the statement fails.
ClassMethod InFlight(sceneId As %String, run As %Integer) As %Boolean [ Private ]
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE SceneId = ? AND Run = ? AND ProductStatus = 'awaiting'", sceneId, run)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the decision of the scene " _ sceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Do tRS.%Next()
    Return (+tRS.%GetData(1) > 0)
}

/// The repair of the earlier choices whose product status is <b>actionError</b> (AD-3); does nothing while a reset is in progress or when
/// there is no game row. It lists, by SQL and with no lock, each decision of the current run whose status is <b>applied</b> (a choice that
/// was carried out), whose product status is <b>actionError</b> and whose <b>Repairs</b> is below <parameter>REPAIRATTEMPTS</parameter>, and
/// repairs them one at a time (<method>RepairOne</method>), with no lock and outside the world lock (an advance served for a player holds the
/// turn, <class>OcuRush.Engine.TurnLock</class>, so other requests wait while a report blocks). A decision whose product status is
/// <b>awaiting</b>, or whose status is not <b>applied</b>, is left alone. A try that does not end <b>repaired</b> adds 1 to the decision's
/// <b>Repairs</b> (<method>OcuRush.Store.Decision.CountRepair</method>) and is one <b>failure</b> row of the engine log, code <b>repair-error</b>,
/// source <parameter>REPAIRSOURCE</parameter>, with the run, the decision's day and the scene, whose text says why and "attempt <i>n</i> of 2"; the
/// error is not returned, the advance goes on, and a decision tried <parameter>REPAIRATTEMPTS</parameter> times is not tried again. An SQL error of
/// the listing is returned.
ClassMethod Repair() As %Status [ Private ]
{
    Try {
        If ##class(OcuRush.Engine.Reset).InProgress() Return $$$OK
        If '$IsObject(##class(OcuRush.Store.Game).Current()) Return $$$OK
        Set tRun = ##class(OcuRush.Engine.Reset).Run()
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT SceneId, IssueId, Day, COALESCE(Repairs, 0) FROM OcuRush_Store.Decision WHERE Run = ? AND Status = 'applied' AND ProductStatus = 'actionError' AND COALESCE(Repairs, 0) < ? ORDER BY ID", tRun, ..#REPAIRATTEMPTS)
        If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Listing the choices to repair failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        Set tRows = []
        While tRS.%Next() {
            Do tRows.%Push({"sceneId": (tRS.%GetData(1)), "issueId": (tRS.%GetData(2)), "day": (tRS.%GetData(3)), "repairs": (tRS.%GetData(4))})
        }
        If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Listing the choices to repair failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        Set tIter = tRows.%GetIterator()
        While tIter.%GetNext(, .tRow) {
            Set tWhy = ..RepairOne(tRun, tRow)
            If tWhy '= "" {
                Do ##class(OcuRush.Store.Decision).CountRepair(tRow.sceneId, tRun)
                Do ##class(OcuRush.Engine.Log).Failure(..#REPAIRSOURCE, "repair-error", "The repair of the choice of the scene " _ tRow.sceneId _ " did not finish: " _ tWhy _ " (attempt " _ (tRow.repairs + 1) _ " of " _ ..#REPAIRATTEMPTS _ ").", tRun, tRow.day, tRow.sceneId)
            }
        }
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// One try of the repair of the decision <var>row</var> (<b>{sceneId, issueId, day, repairs}</b>) of run <var>run</var>. It reads the issue through
/// the data API's list (<method>ReadIssue</method>, with the context <b>{run, day, eventUid}</b>; AD-3 allows the read because <b>actionError</b>
/// is final) and notes the status it read in the issue cache. It then acts by <method>RepairOf</method> on the product's status: <b>report</b>
/// reports the action status OK of the issue (<method>OcuRush.Product.Analysis.ReportAction</method>), and on OK notes the issue <b>closed</b> in the
/// cache and marks the decision <b>repaired</b> (<method>OcuRush.Store.Decision.MarkProduct</method> from <b>actionError</b>); <b>mark</b> marks
/// it <b>repaired</b> with no report; an issue the product no longer holds, or at any other status, is left alone. Returns "" when the decision is
/// <b>repaired</b>, else the words that say why it is not, with no <b>ERROR #n:</b> prefix. Takes no lock and returns every error as words.
ClassMethod RepairOne(run As %Integer, row As %DynamicObject) As %String [ Private ]
{
    Set tWhy = ""
    Try {
        Set tGone = ..ReadIssue(row.issueId, {"run": (run), "day": (row.day), "eventUid": (row.sceneId)}, .tRecord)
        If tGone {
            Set tWhy = "the product no longer holds the issue " _ row.issueId _ "."
        } Else {
            Set tStatus = tRecord.%Get("status")
            Do ##class(OcuRush.Store.IssueCache).Note(row.issueId, run, tStatus)
            Set tDo = ..RepairOf(tStatus)
            If tDo = "" {
                Set tWhy = "the product holds the issue " _ row.issueId _ " at the status " _ tStatus _ ", which the repair leaves as it is."
            } Else {
                Set tSC = $$$OK
                If tDo = "report" {
                    Set tSC = ##class(OcuRush.Product.Analysis).ReportAction(row.issueId, $$$OK)
                    If $$$ISOK(tSC) Do ##class(OcuRush.Store.IssueCache).Note(row.issueId, run, ##class(OcuRush.Store.IssueCache).#CLOSED)
                }
                If $$$ISERR(tSC) {
                    Set tWhy = "the report of the action status failed: " _ ##class(OcuRush.Engine.Log).StatusText(tSC)
                } Else {
                    Do ##class(OcuRush.Store.Decision).MarkProduct(row.sceneId, run, "actionError", "repaired")
                }
            }
        }
    } Catch ex {
        Set tWhy = "the issue could not be read or marked: " _ ##class(OcuRush.Engine.Log).StatusText(ex.AsStatus())
    }
    Return tWhy
}

/// What the repair does for a decision in <b>actionError</b> whose issue the product holds at <var>status</var> (any letter case):
/// <b>report</b> for <b>workflow action triggered</b> (the product still waits for the action status, so reporting it is safe),
/// <b>mark</b> for <b>closed</b> (the issue is closed already, and reporting it would block for 25 seconds and fail), and "" for any other
/// status, <b>workflow action error</b> among them: nothing. Pure.
ClassMethod RepairOf(status As %String) As %String
{
    Return $Case($ZConvert(status, "L"), ##class(OcuRush.Store.IssueCache).#TRIGGERED: "report", ##class(OcuRush.Store.IssueCache).#CLOSED: "mark", : "")
}

/// Reads the issue <var>issue</var> through the data API's list of issues (a search on its uid) with <var>context</var> into
/// <var>record</var>. Returns 1 when the product holds no such issue, else 0. The product answers a read of a single issue
/// with HTTP 500 while the issue's analysis runs a custom process, so the list is the read that works in every state. Any failure
/// to read it is thrown as a status.
ClassMethod ReadIssue(issue As %String, context As %DynamicObject, Output record) As %Boolean [ Private ]
{
    Set record = ""
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("issues", .tFound, 1000, context, {"uid": (issue)}))
    If tFound.%Size() = 0 Return 1
    Set record = tFound.%Get(0)
    Return 0
}

/// The name of the business process that analyzes the issue of an event of kind <var>kind</var>: the <b>analysisService</b> of
/// the kind's KPI definition (<class>OcuRush.Install.KpiDefinitions</class>), "" when it names none. Phase 2 starts no analysis
/// for "" (the product answers 400 to one without a process).
ClassMethod AnalysisService(kind As %String) As %String
{
    Set tDefinition = ##class(OcuRush.Install.KpiDefinitions).ForKind(kind)
    Return $Select($IsObject(tDefinition): tDefinition.%Get("analysisService", ""), 1: "")
}

/// The elapsed-time counter, <b>$ZHorolog</b>: the same in every process of the instance, in seconds. It times
/// the scene time (<method>Overdue</method>, <parameter>SCENESECONDS</parameter>); no business date comes from it (AD-19).
ClassMethod Now() As %Numeric
{
    Return $ZHorolog
}

/// The counter's value, read through <method>Now</method> by name.
ClassMethod Tick() As %Numeric [ Private ]
{
    Return $ClassMethod($CLASSNAME(), "Now")
}

/// The refusal of an advance of <var>game</var> (the game row, "" when there is none), "" when the advance may go on, else its plain
/// message with the refusal's code in <var>code</var>. <var>plan</var> is the plan the advance was made from, or "" before it is
/// made; with a plan, the game must still be at the plan's day minus 1 and in the plan's run. A day that is <b>raising</b>, or one
/// with a scene that is neither <b>failed</b> nor <b>applied</b>, is <b>day-in-play</b>. The same check runs before the plan and again under the lock, where
/// it is authoritative. Reads only the game row, the scenes of its day and the season.
ClassMethod Refusal(game, plan, Output code As %String) As %String [ Private ]
{
    Set code = ""
    If ##class(OcuRush.Engine.Reset).InProgress() {
        Set code = "reset-in-progress"
        Return "The game is being reset, so the day cannot advance until the reset has finished."
    }
    If '$IsObject(game) {
        Set code = "no-game"
        Return "There is no game yet, so there is no day to advance."
    }
    $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
    If game.Day >= tSeason.days.Count() {
        Set code = "season-over"
        Return "The season is over: its last day has been played."
    }
    Set tInPlay = (game.Status = "raising")
    Set tIds = ##class(OcuRush.Store.Scene).ForDay(##class(OcuRush.Engine.Reset).Run(), game.Day).%GetIterator()
    While 'tInPlay && tIds.%GetNext(, .tId) {
        Set tStatus = ##class(OcuRush.Store.Scene).%OpenId(tId).Status
        Set tInPlay = ((tStatus '= "failed") && (tStatus '= "applied"))
    }
    If tInPlay {
        Set code = "day-in-play"
        Return "Today's scenes are not settled yet, so the day cannot advance."
    }
    If $IsObject(plan) && ((plan.day '= (game.Day + 1)) || (plan.run '= ##class(OcuRush.Engine.Reset).Run())) {
        Set code = "game-moved-on"
        Return "The game moved on while the day was being prepared, so the day was not advanced."
    }
    Return ""
}

/// Under the world lock: when the game is still in run <var>run</var> at day <var>day</var> and <b>raising</b>, gives each
/// <b>raising</b> scene of that day that <var>issues</var> holds an issue for (a dynamic object of scene id to issue uid) that issue, the
/// status <b>raised</b> and the time of the counter, leaves each other <b>raising</b> scene as it is, and sets the game's status to
/// <b>open</b> when no scene of the day is left <b>raising</b>, in one transaction; otherwise changes nothing. The game row and each scene row
/// are read again from the database under the lock (<b>%Reload</b>), since this process may hold them as it read them before. Makes no
/// product call.
ClassMethod MarkOpen(run As %Integer, day As %Integer, issues As %DynamicObject) As %Status [ Private ]
{
    Set tSC = ##class(OcuRush.Engine.WorldLock).Take()
    If $$$ISERR(tSC) Return tSC
    TStart
    Try {
        Set tGame = ##class(OcuRush.Store.Game).Current()
        If $IsObject(tGame) $$$ThrowOnError(tGame.%Reload())
        If $IsObject(tGame) && (tGame.Status = "raising") && (tGame.Day = day) && (##class(OcuRush.Engine.Reset).Run() = run) {
            Set tNow = ..Tick(), tLeft = 0
            Set tIds = ##class(OcuRush.Store.Scene).ForDay(run, day).%GetIterator()
            While tIds.%GetNext(, .tId) {
                Set tScene = ##class(OcuRush.Store.Scene).%OpenId(tId)
                $$$ThrowOnError(tScene.%Reload())
                If tScene.Status '= "raising" Continue
                If 'issues.%IsDefined(tScene.SceneId) {
                    Set tLeft = tLeft + 1
                    Continue
                }
                Set tScene.IssueId = issues.%Get(tScene.SceneId), tScene.Status = "raised", tScene.RaisedAt = tNow
                $$$ThrowOnError(tScene.%Save())
            }
            If 'tLeft {
                Set tGame.Status = "open"
                $$$ThrowOnError(tGame.%Save())
            }
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    If $$$ISOK(tSC) {
        TCommit
    } Else {
        TRollback 1
    }
    Do ##class(OcuRush.Engine.WorldLock).Release()
    Return tSC
}

/// Under the world lock: gives the scene <var>sceneId</var> the status <var>status</var> (<b>ready</b> or <b>failed</b>) and the plain
/// message <var>message</var> when its row is still at the status <var>from</var> (<b>raised</b> by default) and in run <var>run</var>;
/// otherwise changes nothing. The row is read again from the database under the lock (<b>%Reload</b>), since this process may hold the scene
/// as it read it before. When it made a scene <b>failed</b> it writes one <b>failure</b> row of the engine log, source <parameter>SETTLESOURCE</parameter>,
/// code <var>code</var>, with the run, the scene's day, the scene id as subject and <var>message</var> as text, after it let go of the lock.
/// Makes no product call.
ClassMethod MarkScene(sceneId As %String, run As %Integer, status As %String, message As %String, from As %String = "raised", code As %String = "") As %Status [ Private ]
{
    Set tSC = ##class(OcuRush.Engine.WorldLock).Take()
    If $$$ISERR(tSC) Return tSC
    Set tChanged = 0
    Try {
        If ##class(OcuRush.Store.Scene).SceneIdIdxExists(sceneId, .tId) {
            Set tScene = ##class(OcuRush.Store.Scene).%OpenId(tId)
            $$$ThrowOnError(tScene.%Reload())
            If (tScene.Status = from) && (tScene.Run = run) {
                Set tScene.Status = status, tScene.Message = message
                $$$ThrowOnError(tScene.%Save())
                Set tChanged = 1, tDay = tScene.Day
            }
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ##class(OcuRush.Engine.WorldLock).Release()
    If tChanged && (status = "failed") Do ##class(OcuRush.Engine.Log).Failure(..#SETTLESOURCE, code, message, run, tDay, sceneId)
    Return tSC
}

}
