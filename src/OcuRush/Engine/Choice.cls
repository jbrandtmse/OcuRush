/// A player's choice of an option of a scene (AD-3), under the turn that <class>OcuRush.Engine.Turn</class> holds: <method>Accept</method>
/// checks the choice, reads the scene's issue once and records the decision, and sends nothing. The decision reaches the product through
/// <b>OcuRush Entry</b>'s poll of <class>OcuRush.Store.Decision</class> (<class>OcuRush.Production.DecisionAdapter</class>), so the answer
/// does not wait for the product. The class makes no <b>Ens</b> call and takes the world lock only for the one transaction of
/// <method>Record</method>, in which no product call is made.
Class OcuRush.Engine.Choice Extends %RegisteredObject
{

/// The class whose <b>Now</b> is the elapsed-time counter (AD-19): the one reading of time that a decision keeps.
Parameter COUNTER = "OcuRush.Engine.Advance";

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
/// through the gateway, outside the lock, after which a scene whose issue the product no longer holds is <b>not-ready</b>; and
/// <method>Record</method>, whose own check under the world lock is the authoritative one. A refusal is returned with the status OK.
ClassMethod Accept(sceneId As %String, optionId As %String, Output result As %DynamicObject) As %Status
{
    Set result = {"refusal": "", "message": "", "decision": ""}
    Try {
        $$$ThrowOnError(##class(OcuRush.Engine.Advance).Raise())
        $$$ThrowOnError(##class(OcuRush.Engine.Advance).Settle())
        Set tLook = ..Look(sceneId, optionId)
        If ..Answer(tLook, result) Return $$$OK
        Set tRun = ##class(OcuRush.Engine.Reset).Run()
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("issues", .tFound, 1000, {"run": (tRun), "day": (tLook.day), "eventUid": (sceneId)}, {"uid": (tLook.issueId)}))
        If tFound.%Size() = 0 {
            Do ..Refuse(result, "not-ready")
            Return $$$OK
        }
        $$$ThrowOnError(..Record(sceneId, optionId, tFound.%Get(0), .result))
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The verdict on a choice, "" to record it, <b>same</b> when the scene's decision is for the same option, else the code of a refusal.
/// <var>gameStatus</var> is the game row's status ("" when there is no row), <var>sceneStatus</var> the status of the scene of the
/// current run and the game's day ("" when there is none), <var>decision</var> the option id of the scene's decision ("" when there is
/// none), <var>optionId</var> the option chosen and <var>options</var> the ids of the scene's options as a <b>$List</b>. The first that
/// holds, in order: <b>no-game</b>; <b>not-found</b>; <b>not-ready</b> (a game that is not <b>open</b> or a scene that is not
/// <b>ready</b>); <b>no-such-option</b>; <b>same</b>; <b>choice-made</b>. Pure.
ClassMethod Verdict(gameStatus As %String, sceneStatus As %String, decision As %String, optionId As %String, options As %List) As %String
{
    If gameStatus = "" Return "no-game"
    If sceneStatus = "" Return "not-found"
    If (gameStatus '= "open") || (sceneStatus '= "ready") Return "not-ready"
    If '$ListFind(options, optionId) Return "no-such-option"
    If decision = "" Return ""
    Return $Select(decision = optionId: "same", 1: "choice-made")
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
        Set result.decision = ##class(OcuRush.Engine.State).DecisionView(look.stored.%Get("status"), look.stored.%Get("productStatus"), look.stored.%Get("optionId"), look.stored.%Get("letter"))
    } Else {
        Do ..Refuse(result, look.verdict)
    }
    Return 1
}

/// What the store holds for a choice of <var>optionId</var> on the scene <var>sceneId</var>, read by SQL with no lock, as <b>{verdict,
/// day, issueId, letter, stored}</b>: the <method>Verdict</method>; the game's day; the scene's issue uid; the letter of the option
/// chosen ("" when the scene has no such option); and the scene's decision as <b>{optionId, letter, status, productStatus}</b>, or "".
ClassMethod Look(sceneId As %String, optionId As %String) As %DynamicObject [ Private ]
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tGameStatus = "", tDay = "", tSceneStatus = "", tIssueId = "", tOptions = "", tLetter = "", tStored = "", tDecision = ""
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
                    If tOption.%Get("id") = optionId Set tLetter = tOption.%Get("letter")
                }
            }
        }
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT OptionId, Letter, Status, ProductStatus FROM OcuRush_Store.Decision WHERE SceneId = ?", sceneId)
        If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the decision of the scene " _ sceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        If tRS.%Next() {
            Set tStored = {"optionId": (tRS.%GetData(1)), "letter": (tRS.%GetData(2)), "status": (tRS.%GetData(3)), "productStatus": (tRS.%GetData(4))}
            Set tDecision = tRS.%GetData(1)
        }
    }
    Return {"verdict": (..Verdict(tGameStatus, tSceneStatus, tDecision, optionId, tOptions)), "day": (tDay), "issueId": (tIssueId), "letter": (tLetter), "stored": (tStored)}
}

/// Records the choice under the world lock, in one transaction: it looks again (<method>Look</method>), and that verdict is the
/// authoritative one. On "" it writes the <class>OcuRush.Store.IssueCache</class> row of the issue (<var>issue</var>, the record the
/// product's list gave: its status and raising KPI, and the run), then the <class>OcuRush.Store.Decision</class> as the transaction's
/// last write (<b>pending</b>, <b>awaiting</b>, not sent, with the run, the day, the option's id and letter, the issue uid and the
/// elapsed-time counter <method>OcuRush.Engine.Advance.Now</method>). The decision is sent by the poll, not here. <var>result</var>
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
            Set tCache = ##class(OcuRush.Store.IssueCache).IssueIdIdxOpen(tLook.issueId)
            If '$IsObject(tCache) Set tCache = ##class(OcuRush.Store.IssueCache).%New(), tCache.IssueId = tLook.issueId
            Set tCache.Run = tRun, tCache.Status = issue.%Get("status"), tCache.Kpi = issue.%Get("triggerObjectId")
            $$$ThrowOnError(tCache.%Save())
            Set tDecision = ##class(OcuRush.Store.Decision).%New()
            Set tDecision.SceneId = sceneId, tDecision.Run = tRun, tDecision.Day = tLook.day, tDecision.OptionId = optionId, tDecision.Letter = tLook.letter
            Set tDecision.IssueId = tLook.issueId, tDecision.Status = "pending", tDecision.ProductStatus = "awaiting", tDecision.Sent = 0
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

}
