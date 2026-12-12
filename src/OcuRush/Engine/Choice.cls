/// A player's choice of an option of a scene (AD-3), in two parts. <method>Accept</method> runs under the turn that
/// <class>OcuRush.Engine.Turn</class> holds: it checks the choice, reads the scene's issue once (not for a new choice of a scene whose decision
/// reads <b>failed</b>) and records the decision, and sends nothing.
/// The decision reaches the product through <b>OcuRush Entry</b>'s poll of <class>OcuRush.Store.Decision</class>
/// (<class>OcuRush.Production.DecisionAdapter</class>), so the answer does not wait for the product. A decision still <b>pending</b>
/// <parameter>EXPIRESECONDS</parameter> after it was recorded reads as <b>failed</b> (<method>DecisionStatus</method>): it stands for nothing,
/// any option of its scene may be chosen, and the new decision replaces it in place. When the product completes the task,
/// the scene process calls <method>Apply</method>, which reads the option's facts from the product with no lock, works out the option's
/// effects (<method>Effects</method>, over the verbs of <class>OcuRush.Engine.EffectVerb</class>) and, under the world lock and in one
/// transaction (<method>Carry</method>), writes the product rows of the effects (the new lots, a landed or canceled truck), the lot's quantity, the ledger lines, the scene and the decision <b>applied</b>, or, for an expired
/// decision, writes only the decision <b>failed</b>. An effect of the option that carries <b>after</b> and <b>overnight</b> is a later effect (Story 3.4,
/// <class>OcuRush.Engine.Later</class>): it is not worked out here. <method>Carry</method> stores it as a <class>OcuRush.Store.Consequence</class> row, in the same transaction that marks the decision <b>applied</b>, and the
/// advance of the day it falls due applies it in phase 1; an option with only later effects reads no facts here. Only the decision's own completion is carried out: a completion counts as its own while the
/// decision has the completion's letter, still has the <b>ChosenAt</b> the completion was read against, and <b>Completing</b> is 1
/// (<method>OcuRush.Store.Decision.MarkCompleting</method>, set by <b>OcuRush Choice</b>);
/// any other is the refusal <b>stale-completion</b>, decided before it could error or be counted. An <method>Apply</method> that returns an error counts it for the scene (<method>CountError</method>); the
/// <parameter>APPLYATTEMPTS</parameter>th error of the scene's own decision marks the scene and the decision <b>failed</b>, so that a
/// choice that cannot be carried out does not block the day. The class makes no
/// <b>Ens</b> call and takes the world lock only for the one transaction of <method>Record</method>, the one of <method>Carry</method> and the one of
/// <method>CountError</method>, in which no product call is made.
Class OcuRush.Engine.Choice Extends %RegisteredObject
{

/// The class whose <b>Now</b> is the elapsed-time counter (AD-19): the one reading of time that a decision keeps.
Parameter COUNTER = "OcuRush.Engine.Advance";

/// The <b>Source</b> of the engine log's rows of <method>Apply</method>, and of <method>Warm</method>'s <b>warm-error</b> rows.
Parameter LOGSOURCE = "OcuRush.Engine.Choice:Apply";

/// The scene id <method>Warm</method> reads with: no row holds it.
Parameter WARMSCENE = "OCR-warm";

/// The seconds after which a decision still <b>pending</b> reads as <b>failed</b> (AD-3).
Parameter EXPIRESECONDS = 15;

/// The errors of <method>Apply</method> on the completions of a scene's own decision after which the scene and the decision are marked
/// <b>failed</b>: the first may be passing, and a new choice (AD-3) offers the second attempt.
Parameter APPLYATTEMPTS = 2;

/// The words of the scene that failed because its choice could not be carried out, in plain words.
Parameter NOTCARRIEDTEXT = "This scene's choice could not be carried out, so the day goes on without it. Play the day's other scenes, then go on to the next day.";

/// The class whose methods write the lot and the ledger lines of a carried-out choice; a test double may name another.
Parameter GATEWAY = "OcuRush.Product.World";

/// The words of the refusal <b>not-found</b>: the scene is not one of today's.
Parameter NOTFOUNDTEXT = "There is no such scene today.";

/// The words of the refusal <b>not-ready</b>: the game or the scene is not open for a choice.
Parameter NOTREADYTEXT = "This scene is not open for a choice.";

/// The words of the refusal <b>no-such-option</b>: the scene has no option of that id.
Parameter NOOPTIONTEXT = "This scene has no such option.";

/// The words of the refusal <b>choice-made</b>: the scene already has a decision for another option.
Parameter CHOICEMADETEXT = "Another option was already chosen for this scene.";

/// Accepts the choice of the option <var>optionId</var> of the scene <var>sceneId</var>. <var>result</var> is <b>{refusal, message,
/// decision}</b>: <b>refusal</b> is "" or a code of <method>Verdict</method> with its plain words in <b>message</b>, and <b>decision</b>
/// is the decision as the state shows it (<method>OcuRush.Engine.State.DecisionView</method>) once the choice is recorded or was
/// recorded before, else "". In order: phase 2 of a day still <b>raising</b> (<method>OcuRush.Engine.Advance.Raise</method>) and
/// <method>OcuRush.Engine.Advance.Settle</method>, an error in either returned; the check with no lock (<method>Look</method>, then
/// <method>Verdict</method>), where <b>same</b> answers with the stored decision and records nothing; one read of the scene's issue
/// through the gateway, outside the lock, after which a scene whose issue the product no longer holds is <b>not-ready</b> (no read is made
/// when the look found a decision, which is then a <b>failed</b> one: the product's issue is not read while its decision is unconfirmed);
/// and <method>Record</method>, whose own check under the world lock is the authoritative one. A refusal is returned with the status OK.
ClassMethod Accept(sceneId As %String, optionId As %String, Output result As %DynamicObject) As %Status
{
    Set result = {"refusal": "", "message": "", "decision": ""}
    Try {
        $$$ThrowOnError(##class(OcuRush.Engine.Advance).Raise())
        $$$ThrowOnError(##class(OcuRush.Engine.Advance).Settle())
        Set tLook = ..Look(sceneId, optionId)
        If ..Answer(tLook, result) Return $$$OK
        Set tRun = ##class(OcuRush.Engine.Reset).Run()
        Set tIssue = ""
        If '$IsObject(tLook.stored) {
            $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("issues", .tFound, 1000, {"run": (tRun), "day": (tLook.day), "eventUid": (sceneId)}, {"uid": (tLook.issueId)}))
            If tFound.%Size() = 0 {
                Do ..Refuse(result, "not-ready")
                Return $$$OK
            }
            Set tIssue = tFound.%Get(0)
        }
        $$$ThrowOnError(..Record(sceneId, optionId, tIssue, .result))
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The verdict on a choice, "" to record it, <b>same</b> when the scene's decision is for the same option, else the code of a refusal.
/// <var>gameStatus</var> is the game row's status ("" when there is no row), <var>sceneStatus</var> the status of the scene of the
/// current run and the game's day ("" when there is none), <var>decision</var> the option id of the scene's decision ("" when there is
/// none), <var>optionId</var> the option chosen and <var>options</var> the ids of the scene's options as a <b>$List</b>. The first that
/// holds, in order: <b>no-game</b>; <b>not-found</b>; <b>not-ready</b> (a game that is not <b>open</b> or a scene that is neither
/// <b>ready</b> nor <b>applied</b>); <b>no-such-option</b>; <b>not-ready</b> again for an <b>applied</b> scene with no decision;
/// <b>same</b>; <b>choice-made</b>. An <b>applied</b> scene answers like a <b>ready</b> one that has a decision. <var>decisionStatus</var>
/// is the status the decision reads as (<method>DecisionStatus</method>, "" by default): a <b>failed</b> decision counts as no decision, so
/// any option of the scene, the same one included, gets the verdict of a scene with none. Pure.
ClassMethod Verdict(gameStatus As %String, sceneStatus As %String, decision As %String, optionId As %String, options As %List, decisionStatus As %String = "") As %String
{
    If gameStatus = "" Return "no-game"
    If sceneStatus = "" Return "not-found"
    If (gameStatus '= "open") || ((sceneStatus '= "ready") && (sceneStatus '= "applied")) Return "not-ready"
    If '$ListFind(options, optionId) Return "no-such-option"
    If (decision = "") || (decisionStatus = "failed") Return $Select(sceneStatus = "applied": "not-ready", 1: "")
    Return $Select(decision = optionId: "same", 1: "choice-made")
}

/// The status a decision reads as: <b>failed</b> for a <var>status</var> of <b>pending</b> recorded at the elapsed-time counter
/// <var>chosenAt</var> when <var>now</var> is <parameter>EXPIRESECONDS</parameter> or more after it, or before it (the counter was
/// restarted); otherwise <var>status</var> unchanged. <var>now</var> is the counter's reading
/// (<method>OcuRush.Engine.Advance.Now</method>, through <parameter>COUNTER</parameter>). Pure.
ClassMethod DecisionStatus(status As %String, chosenAt As %Numeric, now As %Numeric) As %String
{
    If status '= "pending" Return status
    Return $Select((now - chosenAt >= ..#EXPIRESECONDS) || (now < chosenAt): "failed", 1: status)
}

/// The plain words of the refusal <var>code</var>, "" for a code that is none.
ClassMethod Words(code As %String) As %String
{
    Return $Case(code, "not-found": ..#NOTFOUNDTEXT, "not-ready": ..#NOTREADYTEXT, "no-such-option": ..#NOOPTIONTEXT, "choice-made": ..#CHOICEMADETEXT, "no-game": ##class(OcuRush.Engine.State).#NOGAMETEXT, : "")
}

/// Sets the refusal <var>code</var> and its words in <var>result</var>.
ClassMethod Refuse(result As %DynamicObject, code As %String) [ Private ]
{
    Set result.refusal = code, result.message = ..Words(code)
}

/// Turns the look <var>look</var> (<method>Look</method>) into the answer in <var>result</var> when it is final: a refusal, or
/// <b>same</b> with the stored decision. Returns 1 then, and 0 when the choice is to be recorded.
ClassMethod Answer(look As %DynamicObject, result As %DynamicObject) As %Boolean [ Private ]
{
    If look.verdict = "" Return 0
    If look.verdict = "same" {
        Set result.decision = ##class(OcuRush.Engine.State).DecisionView(look.stored.%Get("status"), look.stored.%Get("productStatus"), look.stored.%Get("optionId"), look.stored.%Get("letter"), look.stored.%Get("outcome"))
    } Else {
        Do ..Refuse(result, look.verdict)
    }
    Return 1
}

/// What the store holds for a choice of <var>optionId</var> on the scene <var>sceneId</var>, read by SQL with no lock, as <b>{verdict,
/// day, issueId, letter, stored}</b>: the <method>Verdict</method>; the game's day; the scene's issue uid; the letter of the option
/// chosen ("" when the scene has no such option); and the scene's decision as <b>{optionId, letter, status, productStatus, outcome}</b>, or "";
/// <b>status</b> is the status the decision reads as (<method>DecisionStatus</method>, read with the counter once) and <b>outcome</b> is the
/// outcome text of the decision's option in the scene's stored view ("" when there is none).
ClassMethod Look(sceneId As %String, optionId As %String) As %DynamicObject [ Private ]
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tGameStatus = "", tDay = "", tSceneStatus = "", tIssueId = "", tOptions = "", tLetter = "", tStored = "", tDecision = "", tDecisionStatus = ""
    Kill tOutcomes
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT TOP 1 Day, Status FROM OcuRush_Store.Game ORDER BY ID")
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the game row failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    If tRS.%Next() Set tDay = +tRS.%GetData(1), tGameStatus = tRS.%GetData(2)
    If tGameStatus '= "" {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Status, IssueId, ""View"" FROM OcuRush_Store.Scene WHERE SceneId = ? AND Run = ? AND Day = ?", sceneId, tRun, tDay)
        If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the scene " _ sceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        If tRS.%Next() {
            Set tSceneStatus = tRS.%GetData(1), tIssueId = tRS.%GetData(2)
            If tRS.%GetData(3) '= "" {
                Set tIter = {}.%FromJSON(tRS.%GetData(3)).options.%GetIterator()
                While tIter.%GetNext(, .tOption) {
                    Set tOptions = tOptions _ $ListBuild(tOption.%Get("id"))
                    Set tOutcomes(tOption.%Get("id")) = tOption.%Get("outcome")
                    If tOption.%Get("id") = optionId Set tLetter = tOption.%Get("letter")
                }
            }
        }
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT OptionId, Letter, Status, ProductStatus, ChosenAt FROM OcuRush_Store.Decision WHERE SceneId = ?", sceneId)
        If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the decision of the scene " _ sceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        If tRS.%Next() {
            Set tDecisionStatus = ..DecisionStatus(tRS.%GetData(3), tRS.%GetData(5), $ClassMethod(..#COUNTER, "Now"))
            Set tStored = {"optionId": (tRS.%GetData(1)), "letter": (tRS.%GetData(2)), "status": (tDecisionStatus), "productStatus": (tRS.%GetData(4)), "outcome": ($Get(tOutcomes(tRS.%GetData(1))))}
            Set tDecision = tRS.%GetData(1)
        }
    }
    Return {"verdict": (..Verdict(tGameStatus, tSceneStatus, tDecision, optionId, tOptions, tDecisionStatus)), "day": (tDay), "issueId": (tIssueId), "letter": (tLetter), "stored": (tStored)}
}

/// Records the choice under the world lock, in one transaction: it looks again (<method>Look</method>), and that verdict is the
/// authoritative one. On "" it writes the <class>OcuRush.Store.IssueCache</class> row of the issue (<var>issue</var>, the record the
/// product's list gave: its status and raising KPI, and the run; with "" for <var>issue</var>, a re-choice, the row is left as it is),
/// then the <class>OcuRush.Store.Decision</class> as the transaction's last write (<b>pending</b>, <b>awaiting</b>, not sent, not completing, no repairs, with the run,
/// the day, the option's id and letter, the issue uid and the elapsed-time counter <method>OcuRush.Engine.Advance.Now</method>). When the
/// scene already has a decision, a <b>failed</b> one, that row is read again (<b>%Reload</b>) and replaced in place, with the same id. The
/// decision is sent by the poll, not here. <var>result</var>
/// gets the refusal or the decision as <method>Accept</method> describes. The lock is released on every path, and an error rolls the
/// transaction back.
ClassMethod Record(sceneId As %String, optionId As %String, issue As %DynamicObject, result As %DynamicObject) As %Status [ Private ]
{
    Set tSC = ##class(OcuRush.Engine.WorldLock).Take()
    If $$$ISERR(tSC) Return tSC
    Set tStarted = 0
    Try {
        TStart
        Set tStarted = 1
        Set tLook = ..Look(sceneId, optionId)
        If '..Answer(tLook, result) {
            Set tRun = ##class(OcuRush.Engine.Reset).Run()
            If $IsObject(issue) {
                Set tCache = ##class(OcuRush.Store.IssueCache).IssueIdIdxOpen(tLook.issueId)
                If '$IsObject(tCache) Set tCache = ##class(OcuRush.Store.IssueCache).%New(), tCache.IssueId = tLook.issueId
                Set tCache.Run = tRun, tCache.Status = issue.%Get("status"), tCache.Kpi = issue.%Get("triggerObjectId")
                $$$ThrowOnError(tCache.%Save())
            }
            Set tDecision = $Select($IsObject(tLook.stored): ##class(OcuRush.Store.Decision).SceneIdIdxOpen(sceneId), 1: "")
            If $IsObject(tDecision) {
                $$$ThrowOnError(tDecision.%Reload())
            } Else {
                Set tDecision = ##class(OcuRush.Store.Decision).%New()
            }
            Set tDecision.SceneId = sceneId, tDecision.Run = tRun, tDecision.Day = tLook.day, tDecision.OptionId = optionId, tDecision.Letter = tLook.letter
            Set tDecision.IssueId = tLook.issueId, tDecision.Status = "pending", tDecision.ProductStatus = "awaiting", tDecision.Sent = 0, tDecision.Completing = 0, tDecision.Repairs = 0
            Set tDecision.ChosenAt = $ClassMethod(..#COUNTER, "Now")
            $$$ThrowOnError(tDecision.%Save())
            Set result.decision = ##class(OcuRush.Engine.State).DecisionView("pending", "awaiting", optionId, tLook.letter)
        }
        TCommit
        Set tStarted = 0
    } Catch ex {
        Set tSC = ex.AsStatus()
        If tStarted TRollback 1
    }
    Do ##class(OcuRush.Engine.WorldLock).Release()
    Return tSC
}

/// Carries out the choice of the scene <var>sceneId</var> that the product has completed: <var>run</var> is the run the work belongs
/// to and <var>letter</var> the letter of the option the product completed with. <var>result</var> is <b>{applied, refusal}</b>:
/// <b>applied</b> is 1 when the effects were written and the scene and decision marked <b>applied</b>, and <b>refusal</b> the code of
/// the refusal otherwise, "" when there is none; a refusal changes nothing, except <b>expired</b>, which stores the decision <b>failed</b>
/// (<method>Carry</method>), and returns the status OK. In order:
/// <ol>
/// <li>With no lock, it reads the scene's decision, the scene and the option's effects from the active season. A scene with no
/// decision is <b>no-decision</b>, and a completion that is not the decision's own (another letter, or <b>Completing</b> 0) is
/// <b>stale-completion</b>; nothing is written.</li>
/// <li>With no lock and only when the option has effects for today (those with no <b>after</b>, <method>OcuRush.Engine.Later.Split</method>), it reads the facts they need from the product (<method>Facts</method>).</li>
/// <li>It works out the effects (<method>Effects</method>), which is pure.</li>
/// <li>Under the world lock and in one transaction (<method>Carry</method>) it refuses stale or reset work, or a completion that is no longer the decision's
/// own, else writes the effects' product rows, the lot, the
/// ledger lines, the scene and the decision.</li></ol>
/// Each refusal is recorded in <class>OcuRush.Engine.Log</class> as a <b>refusal</b> with its code, and each error as a <b>failure</b> with the code
/// <b>error</b> and the status text; each error of a completion that is the decision's own is also counted for the scene (<method>CountError</method>), and the error is returned all the
/// same. The log's held entries are flushed before the method returns.
ClassMethod Apply(sceneId As %String, run As %Integer, letter As %String, Output result As %DynamicObject) As %Status
{
    Set tSC = ..Work(sceneId, run, letter, .result, .tDay, .tChosenAt)
    If $$$ISERR(tSC) {
        Do ##class(OcuRush.Engine.Log).Failure(..#LOGSOURCE, "error", ##class(OcuRush.Engine.Log).StatusText(tSC), run, tDay, sceneId)
        Set tCount = ..CountError(sceneId, run, letter, tChosenAt)
        If $$$ISERR(tCount) Do ##class(OcuRush.Engine.Log).Failure(..#LOGSOURCE, "error", "The error of the choice of the scene " _ sceneId _ " could not be counted: " _ ##class(OcuRush.Engine.Log).StatusText(tCount), run, tDay, sceneId)
    } ElseIf result.refusal '= "" {
        Do ##class(OcuRush.Engine.Log).Refusal(..#LOGSOURCE, result.refusal, ..RefusalText(result.refusal, sceneId, run), run, tDay, sceneId)
    }
    Do ##class(OcuRush.Engine.Log).Flush()
    Return tSC
}

/// The work of <method>Apply</method>, with no log: <var>day</var> returns the scene's day once the store gave it, else "", and
/// <var>chosenAt</var> the <b>ChosenAt</b> of the decision the completion was read against, "" when it was not read.
ClassMethod Work(sceneId As %String, run As %Integer, letter As %String, Output result As %DynamicObject, Output day As %String, Output chosenAt As %String) As %Status [ Private ]
{
    Set result = {"applied": 0, "refusal": ""}, day = "", chosenAt = ""
    Try {
        Set tSeen = ..Seen(sceneId, letter, .chosenAt)
        Set day = tSeen.day
        If tSeen.refusal '= "" {
            Set result.refusal = tSeen.refusal
            Return $$$OK
        }
        Do ##class(OcuRush.Engine.Later).Split(tSeen.effects, .tToday, .tLater)
        If tToday.%Size() > 0 {
            $$$ThrowOnError(..Facts(sceneId, run, tSeen, .tFacts))
        }
        $$$ThrowOnError(..Effects(tToday, $Get(tFacts), .tTake, .tLines, .tWrites))
        $$$ThrowOnError(..Carry(sceneId, run, tSeen, tTake, tLines, tWrites, .tRefusal, tLater))
        If tRefusal '= "" {
            Set result.refusal = tRefusal
        } Else {
            Set result.applied = 1
        }
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The plain words of the refusal <var>code</var> of <method>Apply</method> for the scene <var>sceneId</var> of run <var>run</var>, for
/// the engine log. Pure.
ClassMethod RefusalText(code As %String, sceneId As %String, run As %Integer) As %String [ Private ]
{
    Return "The choice of the scene " _ sceneId _ " of run " _ run _ " was not carried out: " _ $Case(code, "resetting": "a reset is in progress.", "stale-run": "the current run is not " _ run _ ".", "no-decision": "the scene has no pending decision of that run.", "not-ready": "the scene is not ready, or the game is not open on its day.", "expired": "its decision was still pending " _ ..#EXPIRESECONDS _ " seconds after it was recorded, so it was marked failed.", "stale-completion": "the completion is not its decision's own: the decision was replaced, or has another letter, or its completion was not under way.", : "it was refused with the code " _ code _ ".")
}

/// The effects of an option, in content order, worked out from the facts <var>facts</var> (of an expiry or a damp-air event <b>{lot, item, quantity, value,
/// linesQuantity}</b>, of a late-truck event the facts of <class>OcuRush.Engine.EffectVerb</class>; see <method>Facts</method>; ignored when there are no effects). <var>effects</var> is a dynamic array of
/// <b>{verb, share, price, fee}</b>, the parameters the content gave. Each effect's verb class (<method>OcuRush.Engine.EffectVerb.ClassOf</method>)
/// gives its units and lines, and each effect takes from what the effects before it left of the lot. <var>take</var> is <b>{uid, before,
/// after}</b>, the lot and its quantity before and after all the effects, or "" when nothing is taken; <var>lines</var> is a dynamic array of the
/// effects' ledger lines <b>{verb, account, amount, units, payload}</b>, in order. <var>writes</var> is a dynamic array of the product rows the effects write
/// (<method>OcuRush.Engine.EffectVerb.Writes</method>), in order, with the lots numbered from 1 across all the effects; it is empty when no effect writes any. A verb with no class is an error that names it. Pure.
/// <method>Apply</method> passes it the effects for today only (<method>OcuRush.Engine.Later.Split</method>); <method>OcuRush.Engine.Later.Resolve</method> passes it one later effect, with <b>facts.quantity</b> set to what the lot holds on its due day.
ClassMethod Effects(effects As %DynamicArray, facts As %DynamicObject, Output take, Output lines As %DynamicArray, Output writes As %DynamicArray) As %Status
{
    Set take = "", lines = [], writes = []
    Try {
        If '$IsObject(effects) || (effects.%Size() = 0) Return $$$OK
        Set tFacts = {}.%FromJSON(facts.%ToJSON())
        Set tLeft = +facts.quantity, tLot = 0
        Set tIter = effects.%GetIterator()
        While tIter.%GetNext(, .tEffect) {
            Set tClass = ##class(OcuRush.Engine.EffectVerb).ClassOf(tEffect.verb)
            Do tFacts.%Set("lotsBefore", tLot, "number")
            $$$ThrowOnError($ClassMethod(tClass, "Lines", tEffect, tFacts, tLeft, .tUnits, .tLines))
            $$$ThrowOnError($ClassMethod(tClass, "Writes", tEffect, tFacts, .tLot, .tWrites))
            Set tLeft = tLeft - tUnits
            Set tLineIter = tLines.%GetIterator()
            While tLineIter.%GetNext(, .tLine) {
                Do lines.%Push(tLine)
            }
            Set tWriteIter = tWrites.%GetIterator()
            While tWriteIter.%GetNext(, .tWrite) {
                Do writes.%Push(tWrite)
            }
        }
        If tLeft < +facts.quantity Set take = {"uid": (facts.lot), "before": (+facts.quantity), "after": (tLeft)}
    } Catch ex {
        Set take = "", lines = [], writes = []
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// What <method>Apply</method> reads of the store and the season with no lock, as <b>{refusal, optionId, chosenAt, kind, day, effects}</b>:
/// <b>refusal</b> is <b>no-decision</b> when the scene has no decision, <b>stale-completion</b> when the decision's letter is not <var>letter</var> or
/// its <b>Completing</b> is not 1 (the completion is not the decision's own), <b>not-ready</b> when it has no scene, else ""; <b>optionId</b>
/// is the decision's option and <b>chosenAt</b> its <b>ChosenAt</b> as a number; <b>kind</b> and <b>day</b> are the scene's; <b>effects</b> is the dynamic array of the option's effects
/// from the active season, each <b>{verb[, share][, price][, fee][, after, overnight]}</b> (a later effect also carries its <b>after</b> and <b>overnight</b>). An option the season's scene does not have is an error. The output <var>chosenAt</var> is set
/// as soon as the decision is read, "" before, so that it is known when a later read throws.
ClassMethod Seen(sceneId As %String, letter As %String, Output chosenAt As %String) As %DynamicObject [ Private ]
{
    Set chosenAt = ""
    Set tSeen = {"refusal": "", "optionId": "", "chosenAt": "", "kind": "", "day": "", "effects": []}
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT OptionId, Letter, ChosenAt, Completing, Day FROM OcuRush_Store.Decision WHERE SceneId = ?", sceneId)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the decision of the scene " _ sceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    If 'tRS.%Next() {
        Set tSeen.refusal = "no-decision"
        Return tSeen
    }
    Set tSeen.optionId = tRS.%GetData(1), tSeen.chosenAt = +tRS.%GetData(3), tSeen.day = +tRS.%GetData(5), chosenAt = tSeen.chosenAt
    If (tRS.%GetData(2) '= letter) || (+tRS.%GetData(4) '= 1) {
        Set tSeen.refusal = "stale-completion"
        Return tSeen
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ContentId, Kind, Day FROM OcuRush_Store.Scene WHERE SceneId = ?", sceneId)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the scene " _ sceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    If 'tRS.%Next() {
        Set tSeen.refusal = "not-ready"
        Return tSeen
    }
    Set tContentId = tRS.%GetData(1), tSeen.kind = tRS.%GetData(2), tSeen.day = +tRS.%GetData(3)
    $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
    Set tOption = ""
    For i = 1:1:tSeason.sceneObjects.Count() {
        Set tContent = tSeason.sceneObjects.GetAt(i)
        If tContent.id '= tContentId Continue
        For j = 1:1:tContent.options.Count() {
            If tContent.options.GetAt(j).id = tSeen.optionId Set tOption = tContent.options.GetAt(j)
        }
    }
    If '$IsObject(tOption) {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "The scene " _ sceneId _ " has a decision for the option " _ tSeen.optionId _ ", which the season's scene " _ tContentId _ " does not have, so nothing was carried out."))
    }
    For k = 1:1:tOption.effects.Count() {
        Set tEffect = tOption.effects.GetAt(k)
        Set tObject = {"verb": (tEffect.verb)}
        If tEffect.share '= "" Do tObject.%Set("share", tEffect.share, "number")
        If tEffect.price '= "" Do tObject.%Set("price", tEffect.price, "number")
        If tEffect.fee '= "" Do tObject.%Set("fee", tEffect.fee, "number")
        If tEffect.after '= "" Do tObject.%Set("after", tEffect.after, "number")
        If tEffect.overnight '= "" Do tObject.%Set("overnight", tEffect.overnight, "string")
        Do tSeen.effects.%Push(tObject)
    }
    Return tSeen
}

/// Does the reads of the choice path once, on a scene id no row holds (<parameter>WARMSCENE</parameter>), so that a game's first click
/// is not the first use of that code and of the product's issue list: <method>Look</method>, <method>Seen</method>, the status read of
/// <method>OcuRush.Store.Decision.StatusOf</method>, the list of <method>OcuRush.Store.Decision.Unsent</method>, the season copy, and one list read of the
/// product's issues. It takes no lock and opens no transaction, and writes nothing but the call-log row of that one list read. On success it adds 1 to
/// the process-private counter <b>^||OcuRush.Warmed</b>. It always returns OK: an error is written once to the engine log, as a failure with the code
/// <b>warm-error</b>, and nothing else.
ClassMethod Warm() As %Status
{
    Set tRun = "", tDay = ""
    Try {
        Set tRun = ##class(OcuRush.Engine.Reset).Run()
        Set tId = ..#WARMSCENE
        Set tLook = ..Look(tId, "")
        Set tDay = tLook.day
        Do ..Seen(tId, "", .tChosenAt)
        Do ##class(OcuRush.Store.Decision).StatusOf(tId, tRun, 0)
        Do ##class(OcuRush.Store.Decision).Unsent()
        $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("issues", .tFound, 1000, {"run": (tRun)}, {"uid": (tId)}))
        Set tCount = $Increment(^||OcuRush.Warmed)
    } Catch ex {
        Do ##class(OcuRush.Engine.Log).Failure(..#LOGSOURCE, "warm-error", ex.DisplayString(), tRun, tDay)
    }
    Return $$$OK
}

/// The facts the effects of the scene <var>sceneId</var> need, read from the product with no lock, in <var>facts</var>; public since Story 3.4, since <method>OcuRush.Engine.Later.Work</method> reads them
/// again on the day a later effect falls due (<var>seen</var> then holds only the <b>kind</b> and the <b>day</b>). Only the kinds <b>expiry</b>,
/// <b>supplier</b> and <b>humidity</b> have facts: another kind is an error that names the three. Each call carries the context <b>{run, day, eventUid}</b>. For an expiry event the facts are
/// <b>{lot, item, quantity, value, linesQuantity}</b>, from <method>ExpiryFacts</method>; for a damp-air event the same, from <method>HumidityFacts</method>; for a late-truck event, <b>{kind, scene, truck,
/// supplierId, location, eta, date, lines, units, lots}</b> (see <class>OcuRush.Engine.EffectVerb</class>), from <method>SupplierFacts</method>.
ClassMethod Facts(sceneId As %String, run As %Integer, seen As %DynamicObject, Output facts As %DynamicObject) As %Status
{
    Set facts = ""
    Try {
        Set tContext = {"run": (run), "day": (seen.day), "eventUid": (sceneId)}
        If seen.kind = "expiry" {
            $$$ThrowOnError(..ExpiryFacts(sceneId, tContext, .facts))
        } ElseIf seen.kind = "supplier" {
            $$$ThrowOnError(..SupplierFacts(sceneId, tContext, .facts))
        } ElseIf seen.kind = "humidity" {
            $$$ThrowOnError(..HumidityFacts(sceneId, tContext, .facts))
        } Else {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "The scene " _ sceneId _ " is of the kind " _ seen.kind _ ", whose effects cannot be carried out yet; only the kinds expiry, supplier and humidity have them, so nothing was carried out."))
        }
    } Catch ex {
        Set facts = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The facts of an expiry event: <b>{lot, item, quantity, value, linesQuantity}</b>, the lot and part of the scene's event
/// (<b>rushevents/&lt;sceneId&gt;</b>) as <method>LotFacts</method> prices them.
ClassMethod ExpiryFacts(sceneId As %String, context As %DynamicObject, Output facts As %DynamicObject) As %Status [ Private ]
{
    Set facts = ""
    Try {
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).GetRecord("rushevents", sceneId, .tEvent, context))
        Set tPayload = {}.%FromJSON(tEvent.payload)
        $$$ThrowOnError(..LotFacts(tPayload.lot, tPayload.item, context, sceneId, .facts))
    } Catch ex {
        Set facts = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The facts of a damp-air event: <b>{lot, item, quantity, value, linesQuantity}</b>, the lot and part the event names, which the day step stored with the scene (<b>Facts</b> of
/// <class>OcuRush.Store.Scene</class>: the day's reading is the event and has no event row), as <method>LotFacts</method> prices them. An event with no lot is an error.
ClassMethod HumidityFacts(sceneId As %String, context As %DynamicObject, Output facts As %DynamicObject) As %Status [ Private ]
{
    Set facts = ""
    Try {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Facts FROM OcuRush_Store.Scene WHERE SceneId = ?", sceneId)
        If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the facts of the scene " _ sceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        Set tPayload = $Select(tRS.%Next() && (tRS.%GetData(1) '= ""): {}.%FromJSON(tRS.%GetData(1)), 1: {})
        If tPayload.%Get("lot") = "" {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "The damp-air event of the scene " _ sceneId _ " names no lot, so its effects cannot be priced and nothing was carried out."))
        }
        $$$ThrowOnError(..LotFacts(tPayload.lot, tPayload.item, context, sceneId, .facts))
    } Catch ex {
        Set facts = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The facts of the lot <var>lot</var> of the part <var>item</var> for the scene <var>sceneId</var>: <b>{lot, item, quantity, value, linesQuantity}</b>, the lot's quantity now
/// (<b>productinventories/&lt;lot&gt;</b>) and the part's cost from its purchase order lines
/// (<b>purchaseorderlines</b>, one page) as <method>OcuRush.Engine.Composer.PartCost</method> gives it, <b>value</b> over <b>linesQuantity</b>. A part with no cost is an error.
ClassMethod LotFacts(lot As %String, item As %String, context As %DynamicObject, sceneId As %String, Output facts As %DynamicObject) As %Status [ Private ]
{
    Set facts = ""
    Try {
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).GetRecord("productinventories", lot, .tInventory, context))
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("purchaseorderlines", .tLines, 1000, context, {"productId": (item)}))
        If '##class(OcuRush.Engine.Composer).PartCost(tLines, .tQuantity, .tValue) {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "The part " _ item _ " has no purchase order line with a quantity above 0, so the effects of the scene " _ sceneId _ " cannot be priced and nothing was carried out."))
        }
        Set facts = {"lot": (lot), "item": (item), "quantity": (+tInventory.quantity), "value": (tValue), "linesQuantity": (tQuantity)}
    } Catch ex {
        Set facts = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The facts of a late-truck event, <b>{kind, scene, truck, supplierId, location, eta, date, lines, units, lots}</b>: the lead truck as
/// <method>OcuRush.Engine.LateTrucks.Truck</method> reads it, the game date (<method>OcuRush.Engine.Clock.Today</method>), and the lots its parts make: the
/// shipment's landings (<method>OcuRush.Engine.World.Landings</method>), in <method>OcuRush.Engine.World.Ordered</method> order, each
/// <b>{productId, siteLocationId, quantity, expirationDate}</b> with the quantity of the part on the truck and the expiration date the game date plus the part's shelf life
/// (<method>OcuRush.Engine.World.ShelfLife</method>, from the stock read here). A part with no shelf life is an error that names it, and so is a part with no cost.
ClassMethod SupplierFacts(sceneId As %String, context As %DynamicObject, Output facts As %DynamicObject) As %Status [ Private ]
{
    Set facts = ""
    Try {
        $$$ThrowOnError(##class(OcuRush.Engine.LateTrucks).Truck(sceneId, context, .tTruck))
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tStock, 1000, context))
        $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
        Set tToday = ##class(OcuRush.Engine.Clock).Today()
        Set tLife = ##class(OcuRush.Engine.World).ShelfLife(tStock, tSeason.dayZero)
        Set tLanded = ##class(OcuRush.Engine.World).Landings([(tTruck.record)], "", "9999-12-31")
        Set tLots = []
        Set tIter = ##class(OcuRush.Engine.World).Ordered(tLanded).%GetIterator()
        While tIter.%GetNext(, .tKey) {
            Set tLand = tLanded.%Get(tKey)
            If +tLand.quantity < 1 Continue
            If 'tLife.%IsDefined(tLand.productId) {
                $$$ThrowStatus($$$ERROR($$$GeneralError, "The part " _ tLand.productId _ " is on the truck " _ tTruck.truck _ ", and the starting stock holds no lot of it, so its shelf life is not known; nothing was carried out."))
            }
            Do tLots.%Push({"productId": (tLand.productId), "siteLocationId": (tLand.siteLocationId), "quantity": (+tLand.quantity), "expirationDate": ($ZDate($ZDateH(tToday, 3) + tLife.%Get(tLand.productId), 3))})
        }
        Set facts = {"kind": "supplier", "scene": (sceneId), "truck": (tTruck.truck), "supplierId": (tTruck.supplierId), "location": (tTruck.location), "eta": (tTruck.eta), "date": (tToday), "lines": (tTruck.lines), "units": (tTruck.units), "lots": (tLots)}
    } Catch ex {
        Set facts = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// Under the world lock and in one transaction, carries out the choice of the scene <var>sceneId</var> of run <var>run</var>: first the
/// refusal (<method>Refusal</method>, authoritative, which writes nothing), else, in order, each of <var>writes</var> (as <method>Effects</method> gives them: a new lot
/// through <b>InsertLot</b> with the game date as its storage date, a landed truck through <b>LandShipment</b>, a canceled truck through <b>CancelShipment</b>; a write of any
/// other kind is an error), the lot (<var>take</var> as <method>Effects</method>
/// gives it, through <b>SetLotQuantity</b>, which fails when the lot changed since it was read), each of <var>lines</var> as a ledger line
/// (<b>InsertLedger</b>, uid <b>&lt;sceneId&gt;-L&lt;n&gt;</b>, the run, the day <b>seen.day</b>, the game date, the scene and the option),
/// each of <var>later</var> (the option's later effects, <method>OcuRush.Engine.Later.Split</method>'s) stored as a <class>OcuRush.Store.Consequence</class> row (<b>Schedule</b>, due on <b>seen.day</b> plus the effect's <b>after</b>), the scene <b>applied</b> and, as the last write, the decision <b>applied</b>. On the refusal <b>expired</b> the only write is the decision
/// from <b>pending</b> to <b>failed</b>, committed. <var>refusal</var> returns the refusal code or "". The
/// writes go through the class named by <parameter>GATEWAY</parameter>. No product, REST, cube or production call is made. An error rolls
/// everything back, and the lock is released on every path.
ClassMethod Carry(sceneId As %String, run As %Integer, seen As %DynamicObject, take, lines As %DynamicArray, writes As %DynamicArray, Output refusal As %String, later As %DynamicArray = "") As %Status [ Private ]
{
    Set refusal = ""
    Set tSC = ##class(OcuRush.Engine.WorldLock).Take()
    If $$$ISERR(tSC) Return tSC
    Set tStarted = 0
    Try {
        TStart
        Set tStarted = 1
        Set refusal = ..Refusal(sceneId, run, seen.day, seen.chosenAt)
        If refusal = "" {
            Set tToday = ##class(OcuRush.Engine.Clock).Today(), tN = 0
            Set tWrites = writes.%GetIterator()
            While tWrites.%GetNext(, .tWrite) {
                If tWrite.write = "lot" {
                    $$$ThrowOnError($ClassMethod(..#GATEWAY, "InsertLot", tWrite.uid, tWrite.productId, tWrite.siteLocationId, tWrite.quantity, tWrite.expirationDate, tToday))
                } ElseIf tWrite.write = "land" {
                    $$$ThrowOnError($ClassMethod(..#GATEWAY, "LandShipment", tWrite.uid, tWrite.arrivedAt))
                } ElseIf tWrite.write = "cancel" {
                    $$$ThrowOnError($ClassMethod(..#GATEWAY, "CancelShipment", tWrite.uid))
                } Else {
                    $$$ThrowStatus($$$ERROR($$$GeneralError, "The scene " _ sceneId _ " has a write of the kind '" _ tWrite.write _ "', which the choice cannot carry out, so nothing was carried out."))
                }
            }
            If take '= "" $$$ThrowOnError($ClassMethod(..#GATEWAY, "SetLotQuantity", take.uid, take.before, take.after))
            Set tIter = lines.%GetIterator()
            While tIter.%GetNext(, .tLine) {
                Set tN = tN + 1
                $$$ThrowOnError($ClassMethod(..#GATEWAY, "InsertLedger", sceneId _ "-L" _ tN, run, seen.day, tToday, sceneId, seen.optionId, tLine.%Get("verb"), tLine.%Get("account"), tLine.%Get("amount"), tLine.%Get("units"), tLine.payload.%ToJSON()))
            }
            If $IsObject(later) {
                Set tSeq = 0
                Set tLaterIter = later.%GetIterator()
                While tLaterIter.%GetNext(, .tLater) {
                    Set tSeq = tSeq + 1
                    Do ##class(OcuRush.Store.Consequence).Schedule(sceneId, tSeq, run, seen.day, seen.kind, seen.optionId, tLater)
                }
            }
            $$$ThrowOnError(..MarkApplied("Scene", sceneId, run, "ready"))
            $$$ThrowOnError(..MarkApplied("Decision", sceneId, run, "pending"))
        } ElseIf refusal = "expired" {
            $$$ThrowOnError(..MarkApplied("Decision", sceneId, run, "pending", "failed"))
        }
        TCommit
        Set tStarted = 0
    } Catch ex {
        Set tSC = ex.AsStatus()
        Set refusal = ""
        If tStarted TRollback 1
    }
    Do ##class(OcuRush.Engine.WorldLock).Release()
    Return tSC
}

/// The refusal of the work of run <var>run</var> on the scene <var>sceneId</var> of day <var>day</var>, read under the world lock: the first
/// that holds of <b>resetting</b> (a reset or new game is under way), <b>stale-run</b> (the current run is not <var>run</var>),
/// <b>no-decision</b> (the scene has no decision of that run that is still <b>pending</b>), <b>stale-completion</b> (that pending decision no
/// longer has the <b>ChosenAt</b> <var>chosenAt</var> the completion was read against, or its <b>Completing</b> is not 1), <b>not-ready</b> (the scene of that run is
/// not <b>ready</b>, or the game is not <b>open</b> at <var>day</var>) and <b>expired</b> (that pending decision reads as <b>failed</b>,
/// <method>DecisionStatus</method>); "" when none holds. Reads by SQL and writes nothing.
ClassMethod Refusal(sceneId As %String, run As %Integer, day As %Integer, chosenAt As %String) As %String [ Private ]
{
    Set tStale = ..Stale(run)
    If tStale '= "" Return tStale
    If '..Holds("SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE SceneId = ? AND Run = ? AND Status = 'pending'", sceneId, run) Return "no-decision"
    If '..Own(sceneId, run, chosenAt) Return "stale-completion"
    If '..Holds("SELECT COUNT(*) FROM OcuRush_Store.Scene WHERE SceneId = ? AND Run = ? AND Status = 'ready'", sceneId, run) Return "not-ready"
    If '..Holds("SELECT COUNT(*) FROM OcuRush_Store.Game WHERE Status = 'open' AND Day = ?", day) Return "not-ready"
    If ..DecisionStatus("pending", chosenAt, $ClassMethod(..#COUNTER, "Now")) = "failed" Return "expired"
    Return ""
}

/// Counts the error that <method>Apply</method> returned for the completion of the scene <var>sceneId</var> of run <var>run</var> with the
/// letter <var>letter</var>, under the world lock and in one transaction, only when no reset is under way (<method>Stale</method>), the run is the
/// current one, the scene of that run is <b>ready</b> and its decision of that run is the decision's own completion
/// (<method>Own</method>: <b>pending</b>, with the letter <var>letter</var>, the <b>ChosenAt</b> <var>chosenAt</var> and <b>Completing</b> 1; with no
/// <var>chosenAt</var>, an error before the decision was read, nothing is counted): it adds 1 to
/// the scene's <b>ApplyErrors</b>, and at <parameter>APPLYATTEMPTS</parameter> it also marks the scene <b>failed</b> with
/// <parameter>NOTCARRIEDTEXT</parameter> and the decision <b>failed</b> (<method>MarkApplied</method>). The second case is one <b>failure</b> row of the
/// engine log, code <b>scene-not-carried-out</b>, source <parameter>LOGSOURCE</parameter>, written after the commit. A completion that does not meet
/// every condition, such as one with another letter than the decision's or one for a decision that was replaced, counts for nothing. The lock is released on every path, and an error
/// rolls the transaction back and is returned. Makes no product call.
ClassMethod CountError(sceneId As %String, run As %Integer, letter As %String, chosenAt As %String) As %Status [ Private ]
{
    Set tSC = ##class(OcuRush.Engine.WorldLock).Take()
    If $$$ISERR(tSC) Return tSC
    Set tStarted = 0, tFailed = 0
    Try {
        TStart
        Set tStarted = 1
        If (chosenAt '= "") && (..Stale(run) = "") && ..Own(sceneId, run, chosenAt, letter) {
            Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ApplyErrors, Day FROM OcuRush_Store.Scene WHERE SceneId = ? AND Run = ? AND Status = 'ready'", sceneId, run)
            If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the scene " _ sceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
            If tRS.%Next() {
                Set tErrors = +tRS.%GetData(1) + 1, tDay = tRS.%GetData(2)
                Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET ApplyErrors = ? WHERE SceneId = ? AND Run = ?", tErrors, sceneId, run)
                If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Counting the error of the scene " _ sceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
                If tErrors >= ..#APPLYATTEMPTS {
                    $$$ThrowOnError(..MarkApplied("Scene", sceneId, run, "ready", "failed", ..#NOTCARRIEDTEXT))
                    $$$ThrowOnError(..MarkApplied("Decision", sceneId, run, "pending", "failed"))
                    Set tFailed = 1
                }
            }
        }
        TCommit
        Set tStarted = 0
    } Catch ex {
        Set tSC = ex.AsStatus()
        Set tFailed = 0
        If tStarted TRollback 1
    }
    Do ##class(OcuRush.Engine.WorldLock).Release()
    If tFailed Do ##class(OcuRush.Engine.Log).Failure(..#LOGSOURCE, "scene-not-carried-out", ..#NOTCARRIEDTEXT, run, tDay, sceneId)
    Return tSC
}

/// 1 when the scene <var>sceneId</var> has a decision of run <var>run</var> that is the owner of a completion: it is <b>pending</b>, its <b>ChosenAt</b> is
/// <var>chosenAt</var> and <b>Completing</b> is 1, and, when <var>letter</var> is not "", its letter is <var>letter</var>. Reads by SQL, with no lock of
/// its own, and throws a status when the statement fails.
ClassMethod Own(sceneId As %String, run As %Integer, chosenAt As %String, letter As %String = "") As %Boolean [ Private ]
{
    If chosenAt = "" Return 0
    If letter = "" Return ..Holds("SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE SceneId = ? AND Run = ? AND Status = 'pending' AND ChosenAt = ? AND Completing = 1", sceneId, run, +chosenAt)
    Return ..Holds("SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE SceneId = ? AND Run = ? AND Status = 'pending' AND ChosenAt = ? AND Completing = 1 AND Letter = ?", sceneId, run, +chosenAt, letter)
}

/// <b>resetting</b> while a reset or new game is under way, <b>stale-run</b> when the current run is not <var>run</var>, else "". Reads only.
ClassMethod Stale(run As %Integer) As %String [ Private ]
{
    If ##class(OcuRush.Engine.Reset).InProgress() Return "resetting"
    If ##class(OcuRush.Engine.Reset).Run() '= run Return "stale-run"
    Return ""
}

/// 1 when the count that the SQL <var>sql</var> (a <b>SELECT COUNT(*)</b> with the arguments <var>args</var>) gives is above 0. Throws a
/// status when the statement fails.
ClassMethod Holds(sql As %String, args...) As %Boolean [ Private ]
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, sql, args...)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the store failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Do tRS.%Next()
    Return (+tRS.%GetData(1) > 0)
}

/// Sets the status of the row of the store class <var>table</var> (<b>Scene</b> or <b>Decision</b>) for the scene <var>sceneId</var> of
/// run <var>run</var> from <var>from</var> to <var>to</var> (<b>applied</b> by default), in one SQL <b>UPDATE</b>; with a <var>message</var> (only
/// for <b>Scene</b>) it also sets the row's plain message. An error unless exactly one row changed.
ClassMethod MarkApplied(table As %String, sceneId As %String, run As %Integer, from As %String, to As %String = "applied", message As %String = "") As %Status [ Private ]
{
    If message '= "" {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store." _ table _ " SET Status = ?, Message = ? WHERE SceneId = ? AND Run = ? AND Status = ?", to, message, sceneId, run, from)
    } Else {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store." _ table _ " SET Status = ? WHERE SceneId = ? AND Run = ? AND Status = ?", to, sceneId, run, from)
    }
    If tRS.%SQLCODE < 0 Return $$$ERROR($$$GeneralError, "The " _ $ZConvert(table, "L") _ " of " _ sceneId _ " was not marked " _ to _ ": SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    If tRS.%ROWCOUNT '= 1 Return $$$ERROR($$$GeneralError, "The " _ $ZConvert(table, "L") _ " of " _ sceneId _ " was not marked " _ to _ ": the statement changed " _ tRS.%ROWCOUNT _ " rows, not 1.")
    Return $$$OK
}

}
