/// The advance of the game from one day to the next (AD-2, AD-16), in two phases. <method>Advance</method> first reruns phase 2
/// of a day still <b>raising</b>, settles the day's scenes (<method>Settle</method>: <b>ready</b> once the product took up the issue, <b>failed</b> when it did not), checks that the
/// game may advance and plans the next day's world step with no lock held. It then detects the day's events
/// (<class>OcuRush.Engine.Expiry</class>), chooses each event's scene (<class>OcuRush.Engine.Scenes</class>) and runs
/// <method>Commit</method> (phase 1) and <method>Raise</method> (phase 2).
/// <p>Phase 1 runs under the world lock (<class>OcuRush.Engine.WorldLock</class>) in one transaction: the refusal check, the
/// world step, the day's event rows, the day's <class>OcuRush.Store.Scene</class> rows and the game row, <b>raising</b>. It makes no
/// REST, cube or production call. Any error or refusal rolls all of it back. Phase 2 runs outside the lock and is idempotent: it
/// synchronizes the cubes, raises the issues of each kind's KPI, finds each scene's issue, starts an analysis where the kind
/// names an analysis service, and opens the day.</p>
/// <p>An advance moves the game from day <i>d</i> to <i>d</i> + 1. Before its refusal check it finishes day <i>d</i> (phase 2 of
/// a day still <b>raising</b>, and <method>Settle</method>) and repairs earlier choices (<method>Repair</method>), which may write; the refusal itself writes nothing. Its codes:
/// <b>reset-in-progress</b>, <b>no-game</b>, <b>season-over</b>, <b>day-in-play</b> (a scene of the day that is neither
/// <b>failed</b> nor <b>applied</b> blocks the day) and <b>game-moved-on</b> (the game or the run changed after the plan was made). The summary of
/// <method>Advance</method> is <b>{refusal, run, day, date, world, events}</b>: <b>refusal</b> is the code or "", <b>world</b> the
/// plan of <class>OcuRush.Engine.World</class>, and <b>events</b> an array of <b>{uid, kind, scene, facts}</b>; <b>day</b>,
/// <b>date</b>, <b>world</b> and <b>events</b> are set once phase 1 has committed the day, and are empty otherwise.</p>
Class OcuRush.Engine.Advance Extends %RegisteredObject
{

/// The class whose <b>Plan</b> and <b>Apply</b> make the day's world step; a test double may name another.
Parameter WORLD = "OcuRush.Engine.World";

/// The class whose methods write the day's event rows; a test double may name another.
Parameter GATEWAY = "OcuRush.Product.World";

/// The seconds after phase 2 that the product has to take up a scene's issue into its workflow (AD-16).
Parameter SCENESECONDS = 10;

/// The text of a scene that failed, in plain words.
Parameter FAILEDTEXT = "The product did not take up this scene's issue within 10 seconds, so the day goes on without it.";

/// The words of the product's refusal to start an analysis of an issue whose last analysis is still running.
Parameter STILLRUNNING = "is still running";

/// Moves the game to the next day and returns its summary in <var>summary</var>. The steps, in order: phase 2 of a day that is
/// still <b>raising</b> (an error is returned); <method>Settle</method>; <method>Repair</method> (an error is returned); the refusal check; the plan of the next day's world
/// step, with no lock held; the day's events; phase 1; phase 2. A refusal is returned as an error in plain words, with its code in
/// <b>summary.refusal</b>; the refusal writes nothing, though the first three steps may already have written (day <i>d</i> finished, earlier choices repaired). A plan
/// that went stale before phase 1 fails <b>Apply</b>, rolls everything back and is returned; the plan is not made again. The
/// summary's <b>day</b>, <b>date</b>, <b>world</b> and <b>events</b> are set only once phase 1 has committed the day. An error in
/// phase 2 is returned and leaves the day <b>raising</b>, for the next call to finish.
ClassMethod Advance(Output summary As %DynamicObject) As %Status
{
    Set summary = {"refusal": "", "run": (##class(OcuRush.Engine.Reset).Run()), "day": "", "date": "", "world": "", "events": []}
    Try {
        Set tGame = ##class(OcuRush.Store.Game).Current()
        If $IsObject(tGame) && (tGame.Status = "raising") {
            $$$ThrowOnError(..Raise())
        }
        $$$ThrowOnError(..Settle())
        $$$ThrowOnError(..Repair())
        Set tGame = ##class(OcuRush.Store.Game).Current()
        Set tMessage = ..Refusal(tGame, "", .tCode)
        If tMessage '= "" {
            Set summary.refusal = tCode
            Return $$$ERROR($$$GeneralError, tMessage)
        }
        Set tDay = tGame.Day + 1
        $$$ThrowOnError($ClassMethod(..#WORLD, "Plan", tDay, .tPlan, .tStock))
        $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
        Set tPrevious = $Select(tDay = 1: tSeason.dayZero, 1: tSeason.days.GetAt(tDay - 1).date)
        Set tCandidates = []
        Set tFacts = ##class(OcuRush.Engine.Expiry).Detect(tStock, tPrevious, tPlan.date)
        If tFacts '= "" Do tCandidates.%Push({"kind": "expiry", "facts": (tFacts)})
        $$$ThrowOnError(..Events(tPlan.run, tDay, tCandidates, tSeason, .tEvents))
        Set tSC = ..Commit(tPlan, tEvents, .tRefusal)
        Set summary.refusal = tRefusal
        $$$ThrowOnError(tSC)
        Set summary.day = tDay, summary.date = tPlan.date, summary.world = tPlan, summary.events = tEvents
        $$$ThrowOnError(..Raise())
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The day's events for day <var>day</var> of run <var>run</var> in <var>events</var>, a dynamic array of
/// <b>{uid, kind, scene, facts}</b>. <var>candidates</var> is a dynamic array of <b>{kind, facts}</b>, the events the detectors
/// proposed; <var>season</var> is the season (<class>OcuRush.Content.Season</class> with its scenes). At most
/// <b>season.rules.maxScenesPerDay</b> candidates are kept, in the order of the vocabulary's event kinds. Each event's uid is
/// <b>OCR-&lt;run&gt;-D&lt;day&gt;-&lt;kind&gt;-&lt;n&gt;</b>, <b>n</b> counting from 1 in each kind, and its <b>scene</b> is the scene
/// <method>OcuRush.Engine.Scenes.Choose</method> picks. Returns an error that names the event's uid when no scene matches one: a
/// play-through error (AD-16). Pure.
ClassMethod Events(run As %Integer, day As %Integer, candidates As %DynamicArray, season, Output events As %DynamicArray) As %Status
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
            Set tScene = ##class(OcuRush.Engine.Scenes).Choose(tCandidate.kind, tCandidate.facts, day, season.sceneObjects)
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
/// (<parameter>WORLD</parameter> <b>Apply</b> of <var>plan</var>), one event row for each of <var>events</var> through
/// <parameter>GATEWAY</parameter> with its facts as JSON text, its <class>OcuRush.Store.Scene</class> row (<b>raising</b>), and the
/// game row at the plan's day and date, <b>raising</b>; then the commit. Any error or refusal rolls back this method's own
/// transaction level, which undoes every write, and the lock is released on every path. <var>refusal</var> returns the refusal's
/// code, "" when there was none; a refusal is recorded in <class>OcuRush.Engine.Log</class> (a <b>refusal</b> with its code, source
/// <b>OcuRush.Engine.Advance:Commit</b>), held while the transaction is open and flushed after its commit or rollback. Makes no REST, cube
/// or production call.
ClassMethod Commit(plan As %DynamicObject, events As %DynamicArray, Output refusal As %String) As %Status
{
    Set refusal = ""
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
        Set tIter = events.%GetIterator()
        While tIter.%GetNext(, .tEvent) {
            $$$ThrowOnError($ClassMethod(..#GATEWAY, "InsertEvent", tEvent.uid, plan.run, plan.day, plan.date, tEvent.kind, tEvent.facts.%ToJSON()))
            Set tScene = ##class(OcuRush.Store.Scene).%New()
            Set tScene.SceneId = tEvent.uid, tScene.ContentId = tEvent.scene, tScene.Kind = tEvent.kind
            Set tScene.Run = plan.run, tScene.Day = plan.day, tScene.Status = "raising"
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
/// (exactly one is expected, else an error names the scene); starts an analysis through <method>AnalysisService</method> when
/// it names a process and the issue holds no analysis yet; and opens the day (<method>MarkOpen</method>). Whether the issue holds an
/// analysis is read from the issue's <b>latestAnalysis</b> (the list of issues does not carry it). The product answers that read with
/// HTTP 500 while the issue's analysis runs a custom process; on that answer the start is sent, and the product's refusal because the
/// issue's last analysis is still running means the analysis was started before, as does the same refusal after any read. An error at
/// any step is returned and the day stays <b>raising</b>, so the next call runs the whole phase again.
ClassMethod Raise() As %Status
{
    Try {
        Set tGame = ##class(OcuRush.Store.Game).Current()
        If '$IsObject(tGame) || (tGame.Status '= "raising") Return $$$OK
        Set tRun = ##class(OcuRush.Engine.Reset).Run(), tDay = tGame.Day
        Set tContext = {"run": (tRun), "day": (tDay)}
        $$$ThrowOnError(##class(OcuRush.Engine.Reset).SyncCubes())
        Kill tKinds, tPending
        Set tIds = ##class(OcuRush.Store.Scene).ForDay(tRun, tDay).%GetIterator()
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
                $$$ThrowStatus($$$ERROR($$$GeneralError, "No issue-raising KPI is defined for the event kind " _ tKind _ ", so the day's issues were not raised."))
            }
            $$$ThrowOnError(##class(OcuRush.Product.Issues).RaiseKpiIssues(tDefinition.name, , tContext))
        }
        Set tIssues = {}
        Set tSceneId = ""
        For {
            Set tSceneId = $Order(tPending(tSceneId), 1, tKind)
            Quit:tSceneId=""
            Set tSceneContext = {"run": (tRun), "day": (tDay), "eventUid": (tSceneId)}
            $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("issues", .tFound, 1000, tSceneContext, {"impactedObjectId": (tSceneId)}))
            If tFound.%Size() '= 1 {
                $$$ThrowStatus($$$ERROR($$$GeneralError, "The product holds " _ tFound.%Size() _ " issues for the scene " _ tSceneId _ ", not 1, so the day was not opened."))
            }
            Set tIssue = tFound.%Get(0).uid
            Do tIssues.%Set(tSceneId, tIssue)
            Set tService = ..AnalysisService(tKind)
            If tService '= "" {
                Set tSC = ##class(OcuRush.Product.Dataset).GetRecord("issues", tIssue, .tRecord, tSceneContext, .tHttp)
                If $$$ISOK(tSC) {
                    Set tStart = (tRecord.%Get("latestAnalysis") = "")
                } ElseIf tHttp = 500 {
                    Set tStart = 1
                } Else {
                    $$$ThrowStatus(tSC)
                }
                If tStart {
                    Set tSC = ##class(OcuRush.Product.Issues).StartAnalysis(tIssue, tService, tSceneContext, .tHttp)
                    If $$$ISERR(tSC) && '((tHttp = 400) && ($System.Status.GetErrorText(tSC) [ ..#STILLRUNNING)) $$$ThrowStatus(tSC)
                }
            }
        }
        $$$ThrowOnError(..MarkOpen(tRun, tDay, tIssues))
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// Settles each <b>raised</b> scene of the open day by what the product holds for its issue; does nothing unless the game's day is
/// <b>open</b> and a scene of it is <b>raised</b>. First the product's status task runs once for the whole call
/// (<method>OcuRush.Product.Analysis.StampAnalyses</method>): it moves an issue whose analysis waits on its workflow task, which the
/// scene process sends, to <b>workflow</b>, which the product otherwise does once a minute. Then each scene's issue is read
/// outside the lock through the data API's list of issues (<method>ReadIssue</method>; an empty list means it is gone). An issue at
/// <b>workflow</b> makes the scene <b>ready</b> (<method>MarkScene</method>). Otherwise, once <parameter>SCENESECONDS</parameter> have
/// passed since phase 2 found the issue, or when the elapsed-time counter is below the time stored (it was restarted), a scene whose
/// issue is gone or is at any other status is marked <b>failed</b> (<method>MarkScene</method>) with the plain message
/// <parameter>FAILEDTEXT</parameter>. A failed scene does not block the day.
ClassMethod Settle() As %Status
{
    Try {
        Set tGame = ##class(OcuRush.Store.Game).Current()
        If '$IsObject(tGame) || (tGame.Status '= "open") Return $$$OK
        Set tRun = ##class(OcuRush.Engine.Reset).Run(), tDay = tGame.Day
        Kill tRaised
        Set tIds = ##class(OcuRush.Store.Scene).ForDay(tRun, tDay).%GetIterator()
        While tIds.%GetNext(, .tId) {
            Set tScene = ##class(OcuRush.Store.Scene).%OpenId(tId)
            If tScene.Status = "raised" Set tRaised(tScene.SceneId) = $ListBuild(tScene.IssueId, tScene.RaisedAt)
        }
        If '$Data(tRaised) Return $$$OK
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
            Set tElapsed = ..Tick() - $List(tData, 2)
            If (tElapsed >= 0) && (tElapsed < ..#SCENESECONDS) Continue
            $$$ThrowOnError(..MarkScene(tSceneId, tRun, "failed", ..#FAILEDTEXT))
        }
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The repair of the earlier choices whose product status is <b>actionError</b> (AD-3); does nothing while a reset is in progress or when
/// there is no game row. It reads, by SQL and with no lock, each decision of the current run whose status is <b>applied</b> (a choice that
/// was carried out) and whose product status is <b>actionError</b>, with the status of its issue in the issue cache
/// (<class>OcuRush.Store.IssueCache</class>), and acts by <method>RepairOf</method>, one decision at a time, taking no lock and outside the world
/// lock (an advance served for a player holds the turn, <class>OcuRush.Engine.TurnLock</class>, so other requests wait while a report blocks):
/// <b>report</b> reports the action status OK of the issue (<method>OcuRush.Product.Analysis.ReportAction</method>), and on OK notes the
/// issue <b>closed</b> in the cache and marks the decision <b>repaired</b> (<method>OcuRush.Store.Decision.MarkProduct</method> from
/// <b>actionError</b>); on an error nothing changes, the advance goes on and the next advance tries again. <b>mark</b> marks the decision
/// <b>repaired</b> with no call to the product. A decision whose product status is <b>awaiting</b>, or whose status is not <b>applied</b>,
/// is left alone. The issue is never read from the product. An SQL error is returned.
ClassMethod Repair() As %Status [ Private ]
{
    Try {
        If ##class(OcuRush.Engine.Reset).InProgress() Return $$$OK
        If '$IsObject(##class(OcuRush.Store.Game).Current()) Return $$$OK
        Set tRun = ##class(OcuRush.Engine.Reset).Run()
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT d.SceneId, d.IssueId, c.Status FROM OcuRush_Store.Decision d LEFT JOIN OcuRush_Store.IssueCache c ON c.IssueId = d.IssueId AND c.Run = d.Run WHERE d.Run = ? AND d.Status = 'applied' AND d.ProductStatus = 'actionError' ORDER BY d.ID", tRun)
        If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Listing the choices to repair failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        Set tRows = []
        While tRS.%Next() {
            Do tRows.%Push({"sceneId": (tRS.%GetData(1)), "issueId": (tRS.%GetData(2)), "status": (tRS.%GetData(3))})
        }
        If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Listing the choices to repair failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        Set tIter = tRows.%GetIterator()
        While tIter.%GetNext(, .tRow) {
            Set tDo = ..RepairOf(tRow.status)
            If tDo = "report" {
                If $$$ISERR(##class(OcuRush.Product.Analysis).ReportAction(tRow.issueId, $$$OK)) Continue
                Do ##class(OcuRush.Store.IssueCache).Note(tRow.issueId, tRun, ##class(OcuRush.Store.IssueCache).#CLOSED)
            }
            If tDo '= "" Do ##class(OcuRush.Store.Decision).MarkProduct(tRow.sceneId, tRun, "actionError", "repaired")
        }
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// What the repair does for a decision in <b>actionError</b> whose issue the cache shows at <var>cachedStatus</var> (any letter case):
/// <b>report</b> for <b>workflow action triggered</b> (the product still waits for the action status, so reporting it is safe),
/// <b>mark</b> for <b>closed</b> (the issue is closed already, and reporting it would block for 25 seconds and fail), and "" for any other
/// status, <b>workflow action error</b> among them: nothing. Pure.
ClassMethod RepairOf(cachedStatus As %String) As %String
{
    Return $Case($ZConvert(cachedStatus, "L"), ##class(OcuRush.Store.IssueCache).#TRIGGERED: "report", ##class(OcuRush.Store.IssueCache).#CLOSED: "mark", : "")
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

/// The elapsed-time counter, <b>$ZHorolog</b>: the same in every process of the instance, in seconds. It times the calls of
/// phase 2 against <parameter>SCENESECONDS</parameter>; no business date comes from it (AD-19).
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
/// <b>raising</b> scene of that day the issue <var>issues</var> holds for it (a dynamic object of scene id to issue uid), the status
/// <b>raised</b> and the time of the counter, and sets the game's status to <b>open</b>, in one transaction; otherwise changes
/// nothing. The game row and each scene row are read again from the database under the lock (<b>%Reload</b>), since this process may
/// hold them as it read them before. Makes no product call.
ClassMethod MarkOpen(run As %Integer, day As %Integer, issues As %DynamicObject) As %Status [ Private ]
{
    Set tSC = ##class(OcuRush.Engine.WorldLock).Take()
    If $$$ISERR(tSC) Return tSC
    TStart
    Try {
        Set tGame = ##class(OcuRush.Store.Game).Current()
        If $IsObject(tGame) $$$ThrowOnError(tGame.%Reload())
        If $IsObject(tGame) && (tGame.Status = "raising") && (tGame.Day = day) && (##class(OcuRush.Engine.Reset).Run() = run) {
            Set tNow = ..Tick()
            Set tIds = ##class(OcuRush.Store.Scene).ForDay(run, day).%GetIterator()
            While tIds.%GetNext(, .tId) {
                Set tScene = ##class(OcuRush.Store.Scene).%OpenId(tId)
                $$$ThrowOnError(tScene.%Reload())
                If tScene.Status '= "raising" Continue
                Set tScene.IssueId = issues.%Get(tScene.SceneId), tScene.Status = "raised", tScene.RaisedAt = tNow
                $$$ThrowOnError(tScene.%Save())
            }
            Set tGame.Status = "open"
            $$$ThrowOnError(tGame.%Save())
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
/// message <var>message</var> when its row is still <b>raised</b> and in run <var>run</var>; otherwise changes nothing. The row is read
/// again from the database under the lock (<b>%Reload</b>), since this process may hold the scene as it read it before. Makes no product
/// call.
ClassMethod MarkScene(sceneId As %String, run As %Integer, status As %String, message As %String) As %Status [ Private ]
{
    Set tSC = ##class(OcuRush.Engine.WorldLock).Take()
    If $$$ISERR(tSC) Return tSC
    Try {
        If ##class(OcuRush.Store.Scene).SceneIdIdxExists(sceneId, .tId) {
            Set tScene = ##class(OcuRush.Store.Scene).%OpenId(tId)
            $$$ThrowOnError(tScene.%Reload())
            If (tScene.Status = "raised") && (tScene.Run = run) {
                Set tScene.Status = status, tScene.Message = message
                $$$ThrowOnError(tScene.%Save())
            }
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ##class(OcuRush.Engine.WorldLock).Release()
    Return tSC
}

}
