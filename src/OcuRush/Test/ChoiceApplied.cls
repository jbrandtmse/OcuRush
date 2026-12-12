/// Pins what a choice does to the warehouse (AD-3, AD-5, AD-1 letters (e) and (f), AD-16) with real HTTP on an installed instance whose
/// active season is <b>fixture-3day</b>, sent with no credentials to the instance's web server, plus direct calls of
/// <method>OcuRush.Engine.Choice.Apply</method>: a choice of the first option is carried out within 2 seconds of the click (the scene and the
/// decision <b>applied</b>, the lot at 0 and the two ledger lines in the product) and the product's workflow is closed by the scene process
/// within 8 seconds; the next day reflects a choice (the lot, the ledger line, the day let go); and work that is stale, is for a game being
/// reset or does not match its decision changes nothing, and the same call with the current run then applies. The product is read through the
/// data API (<method>OcuRush.Product.Dataset.GetRecord</method> and <method>OcuRush.Product.Dataset.ListRecords</method>), since a test may
/// not use SQL on the product's tables. A wait is a loop of <b>Hang</b>, the route's timings come from
/// <method>OcuRush.Test.ApiCase.Send</method>, and every test that makes a real choice ends only once its scene process has ended
/// (<method>OcuRush.Test.Choice.WaitCompleted</method>). A completion that errors on the scene's own decision twice fails the scene and its decision; one
/// with another letter, of another run or during a reset counts for nothing, and so does a late one with the decision's letter while the decision is
/// not completing, refused before it reads anything from the product; an error after the decision was read is still counted. The choice path's warm
/// (<method>OcuRush.Engine.Choice.Warm</method>) changes nothing the game keeps and runs at each new game. It resets and starts
/// games, so it runs only on a throwaway stack.
Class OcuRush.Test.ChoiceApplied Extends OcuRush.Test.ApiCase
{

/// The first option of the fixture's scene <b>expiry-whole-lot</b> (letter A): <b>sell-lot</b> of the whole lot.
Parameter MARKDOWN = "whole-lot-markdown";

/// The second option of the fixture's scene <b>expiry-whole-lot</b> (letter B): <b>donate-lot</b> of half the lot.
Parameter DONATE = "whole-lot-donate";

/// The uid of the lot of the scene <var>sceneId</var>, from the payload of its event row in the product.
ClassMethod LotOf(sceneId As %String) As %String
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).GetRecord("rushevents", sceneId, .tEvent))
    Return {}.%FromJSON(tEvent.payload).lot
}

/// The quantity the product holds for the lot <var>lot</var>.
ClassMethod LotQuantity(lot As %String) As %Integer
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).GetRecord("productinventories", lot, .tRecord))
    Return +tRecord.quantity
}

/// The ledger rows of the scene <var>sceneId</var> in the product, as a dynamic array in the order of their uids.
ClassMethod LedgerRows(sceneId As %String) As %DynamicArray
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("rushledgers", .tRows, 1000, , {"sceneId": (sceneId)}))
    Kill tByUid
    Set tIter = tRows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tByUid(tRow.uid) = tRow
    }
    Set tSorted = [], tUid = ""
    For {
        Set tUid = $Order(tByUid(tUid))
        If tUid = "" Quit
        Do tSorted.%Push(tByUid(tUid))
    }
    Return tSorted
}

/// The line of a ledger row <var>row</var> as <b>uid|account|units|amount</b> ("" for a units value that is none).
ClassMethod Line(row As %DynamicObject) As %String
{
    Return row.uid _ "|" _ row.account _ "|" _ row.%Get("units") _ "|" _ +row.amount
}

/// What a carried-out choice changes, as <b>lot quantity|ledger lines|decision status|scene status</b>, for the scene <var>sceneId</var> and its
/// lot <var>lot</var>.
ClassMethod Frozen(sceneId As %String, lot As %String) As %String
{
    Return ..LotQuantity(lot) _ "|" _ ..LedgerRows(sceneId).%Size() _ "|" _ ..Text("SELECT Status FROM OcuRush_Store.Decision WHERE SceneId = ?", sceneId) _ "|" _ ..Text("SELECT Status FROM OcuRush_Store.Scene WHERE SceneId = ?", sceneId)
}

/// The first column of the first row of the SQL <var>sql</var> over the store, with the argument <var>arg</var>; "" when there is no row.
ClassMethod Text(sql As %String, arg As %String) As %String
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, sql, arg)
    Return $Select(tRS.%Next(): tRS.%GetData(1), 1: "")
}

/// The first option of the first ready scene chosen through the route: the answer is 202, and within 2 seconds of the click <b>GET /state</b>
/// shows the scene <b>applied</b>, the decision <b>applied</b> and still <b>awaiting</b> the product, with the outcome text of the option, and
/// the phase <b>outcome</b>, each read fitting the shape file. The product holds the lot at 0, and the ledger holds a <b>stock</b> line (-1,804
/// units, -9922.00) and a <b>sales</b> line (no units, +5953.20) with the run, the day, the game date, the scene, the option and the verb.
/// Within 8 seconds of the click the product's completion has answered 200 and the scene process has ended, and the product's list says the issue
/// is <b>closed</b>; the product's confirmation then ends.
Method TestAChoiceIsCarriedOutAndShownAppliedWithinTwoSeconds()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState)
    Set tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId, tLot = ..LotOf(tUid)
    Do $$$AssertEquals(..LotQuantity(tLot), 1804, "the lot holds 1,804 units before the choice")
    Do $$$AssertEquals(..Choose(tUid, ..#MARKDOWN, .tBody, .tMs), 202, "the choice is accepted")
    Set tDamp = ..ChooseDamp()
    Do $$$AssertTrue(..ReadUntilAllApplied(.tApplied, .tReadMs), "the state shows the day's two scenes applied")
    Set tTotal = tMs + tReadMs
    Do $$$AssertTrue(tTotal < 2000, "within 2 seconds of the click: " _ tTotal _ " ms")
    If '$IsObject(tApplied) Return
    Set tScene = tApplied.scenes.%Get(0)
    Do $$$AssertEquals(tScene.status, "applied", "the scene is applied")
    Do $$$AssertEquals(tScene.decision.%ToJSON(), {"status": "applied", "productStatus": "awaiting", "outcome": "The whole lot is sold at a lower price.", "option": {"id": (..#MARKDOWN), "letter": "A"}}.%ToJSON(), "the decision is applied, awaits the product and shows its outcome")
    Do $$$AssertEquals(tApplied.game.phase, "outcome", "the phase is outcome")
    Do $$$AssertEquals(tScene.real.issue.%ToJSON(), {"uid": (tIssue), "status": "workflow", "kpi": "OcuRushExpiry"}.%ToJSON(), "the issue is the cached copy")
    Do $$$AssertEquals(..LedgerRows(tDamp).%Size(), 0, "the humidity scene's choice, to wait, writes no ledger line")
    Do $$$AssertEquals(..LotQuantity(tLot), 0, "the product holds the lot at 0")
    Set tRows = ..LedgerRows(tUid)
    Do $$$AssertEquals(tRows.%Size(), 2, "the ledger holds two lines of the scene")
    Do $$$AssertEquals(..Line(tRows.%Get(0)), tUid _ "-L1|stock|-1804|-9922", "the first is the stock line, -1,804 units and -9922.00")
    Do $$$AssertEquals(..Line(tRows.%Get(1)), tUid _ "-L2|sales||5953.2", "the second is the sales line, no units and +5953.20")
    Set tIter = tRows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Do $$$AssertEquals(tRow.run _ "|" _ tRow.day _ "|" _ tRow.sceneId _ "|" _ tRow.optionId _ "|" _ tRow.verb, tRun _ "|1|" _ tUid _ "|" _ ..#MARKDOWN _ "|sell-lot", tRow.account _ " line: the run, the day, the scene, the option and the verb")
        Do $$$AssertEquals(+tRow.gameDate, $ZDateH(tApplied.game.date, 3), tRow.account _ " line: the game date")
        Do $$$AssertEquals({}.%FromJSON(tRow.payload).%ToJSON(), {"lot": (tLot), "item": "PART010", "share": 100, "price": 60}.%ToJSON(), tRow.account _ " line: the payload")
    }
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitCompleted(tUid), "within 8 seconds the completion has answered and the scene process has ended")
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).Completions(tUid), 1, "the completion was sent once")
    Set tFound = 0
    Do ..Read(.tAfter)
    Set tIter = tAfter.scenes.%Get(0).real.calls.%GetIterator()
    While tIter.%GetNext(, .tCall) {
        If (tCall.method = "POST") && (tCall.path = (##class(OcuRush.Test.Choice).#COMPLETION _ tIssue)) Set tFound = tCall.status
    }
    Do $$$AssertEquals(tFound, 200, "the completion answered 200")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("issues", .tIssues, 1000, , {"uid": (tIssue)}), "the product is asked for the issue")
    Do $$$AssertEquals(tIssues.%Get(0).status, "closed", "the product's list says the issue is closed")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitConfirmed(tUid), "and the product's confirmation has ended")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitCompleted(tDamp, 70) && ##class(OcuRush.Test.Choice).WaitConfirmed(tDamp), "so has the humidity scene's")
    Do $$$AssertEquals(##class(OcuRush.Product.Analysis).WaitingProcessCount(), 0, "no scene process waits")
}

/// The second option of the first ready scene chosen through the route and applied: <b>POST /day/advance</b> answers 200 for day 2, also while
/// the product's completion is under way, and the product's lot holds 902 units, not 1,804, on day 2 and the day-1 ledger line (-902 units,
/// -4961.00) is listed by the scene.
Method TestTheNextDayReflectsTheChoice()
{
    Set tUid = ..ReadyScene(.tState), tLot = ..LotOf(tUid)
    Do $$$AssertEquals(..Choose(tUid, ..#DONATE, .tBody), 202, "the choice is accepted")
    Set tDamp = ..ChooseDamp()
    Do $$$AssertTrue(..ReadUntilAllApplied(.tApplied), "the state shows the day's two scenes applied")
    Do $$$AssertEquals(##class(OcuRush.Product.Analysis).WaitingProcessCount(), 2, "the two scene processes still wait for the product's completion")
    Do ..AdvanceDay(.tAdvance, .tMs)
    Do $$$AssertEquals(tAdvance.game.day, 2, "the advance is to day 2")
    Do $$$AssertTrue(tMs < 2000, "within 2 seconds: " _ tMs _ " ms")
    Do ..ReadUntilScenes(.tDay2)
    Do $$$AssertEquals(tDay2.game.phase, "scenes", "day 2's two scenes are ready, so their scene processes wait for choices that this test does not make")
    For i = 1:1:40 {
        If ##class(OcuRush.Test.Choice).Completions(tUid) && (##class(OcuRush.Product.Analysis).WaitingProcessCount() = 2) Quit
        Hang 0.2
    }
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).Completions(tUid), 1, "the day-1 completion has answered")
    Do $$$AssertEquals(##class(OcuRush.Product.Analysis).WaitingProcessCount(), 2, "and only day 2's two scene processes wait: the day-1 process has ended")
    Do $$$AssertEquals(..LotQuantity(tLot), 902, "on day 2 the product's lot holds 902 units")
    Set tRows = ..LedgerRows(tUid)
    Do $$$AssertEquals(tRows.%Size(), 1, "the ledger lists one line of the day-1 scene")
    Do $$$AssertEquals(..Line(tRows.%Get(0)), tUid _ "-L1|stock|-902|-4961", "the stock line, -902 units and -4961.00")
    Do $$$AssertEquals(tRows.%Get(0).verb _ "|" _ tRows.%Get(0).day, "donate-lot|1", "of the verb donate-lot and day 1")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitConfirmed(tUid) && ##class(OcuRush.Test.Choice).WaitConfirmed(tDamp), "and the product's confirmations have ended")
}

/// A pending decision of the first option that nothing completes (it is stored marked sent), for the ready scene: <method>OcuRush.Engine.Choice.Apply</method>
/// of an earlier run is refused <b>stale-run</b>, one while the game is <b>resetting</b> is refused <b>resetting</b>, and each leaves the lot, the
/// ledger, the decision and the scene as they were, and so does work for a scene that is not <b>ready</b> or for a game on another day
/// (<b>not-ready</b>), each also with the decision aged 15 seconds, since the refusal <b>expired</b> comes after them; a letter that is not the decision's is the
/// refusal <b>stale-completion</b>, not an error, and writes nothing; and the same call with the current run then applies (the lot at 0, two ledger
/// lines, the scene and the decision applied). After each call this process holds no world lock (<method>OcuRush.Engine.WorldLock.Held</method>).
/// Each refused call is one row of the engine log with its code.
Method TestEffectWorkThatIsStaleResettingOrMismatchedChangesNothing()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tLot = ..LotOf(tUid), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "A", .tId, ..#MARKDOWN, 1), 0, "a decision of the first option is stored, marked sent")
    Set tBefore = ..Frozen(tUid, tLot)
    Do $$$AssertEquals(tBefore, "1804|0|pending|ready", "the lot, the ledger, the decision and the scene before")
    Do $$$AssertEquals(..AgeDecision(tUid), 1, "the decision is aged 15 seconds, so that each refusal below is shown to come before the refusal expired")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun - 1, "A", .tStale), "work of an earlier run is returned OK")
    Do $$$AssertEquals(tStale.%ToJSON(), "{""applied"":0,""refusal"":""stale-run""}", "it is refused stale-run")
    Do $$$AssertEquals(..Frozen(tUid, tLot), tBefore, "and nothing changed")
    Do $$$AssertNotTrue(##class(OcuRush.Engine.WorldLock).Held(), "and this process holds no world lock")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is marked resetting")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun, "A", .tResetting), "work during a reset is returned OK")
    Do $$$AssertEquals(tResetting.%ToJSON(), "{""applied"":0,""refusal"":""resetting""}", "it is refused resetting")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'open'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is open again")
    Do $$$AssertEquals(..Frozen(tUid, tLot), tBefore, "and nothing changed")
    Do $$$AssertNotTrue(##class(OcuRush.Engine.WorldLock).Held(), "and this process holds no world lock")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun, "C", .tWrong), "a letter that is not the decision's is returned OK")
    Do $$$AssertEquals(tWrong.%ToJSON(), "{""applied"":0,""refusal"":""stale-completion""}", "it is refused stale-completion")
    Do $$$AssertEquals(..Frozen(tUid, tLot), tBefore, "and nothing changed")
    Do $$$AssertNotTrue(##class(OcuRush.Engine.WorldLock).Held(), "and this process holds no world lock")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'failed' WHERE SceneId = ?", tUid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the scene is marked failed")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun, "A", .tFailed), "work for a scene that is not ready is returned OK")
    Do $$$AssertEquals(tFailed.%ToJSON(), "{""applied"":0,""refusal"":""not-ready""}", "it is refused not-ready")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'ready' WHERE SceneId = ?", tUid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the scene is ready again")
    Do $$$AssertEquals(..Frozen(tUid, tLot), tBefore, "and nothing changed")
    Do $$$AssertNotTrue(##class(OcuRush.Engine.WorldLock).Held(), "and this process holds no world lock")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Day FROM OcuRush_Store.Game")
    Do tRS.%Next()
    Set tDay = tRS.%GetData(1)
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Day = Day + 1")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is on another day")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun, "A", .tMoved), "work of an earlier day is returned OK")
    Do $$$AssertEquals(tMoved.%ToJSON(), "{""applied"":0,""refusal"":""not-ready""}", "it is refused not-ready")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Day = ?", tDay)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is back on its day")
    Do $$$AssertEquals(..Frozen(tUid, tLot), tBefore, "and nothing changed")
    Do $$$AssertNotTrue(##class(OcuRush.Engine.WorldLock).Held(), "and this process holds no world lock")
    Do $$$AssertEquals(..AgeDecision(tUid, -15), 1, "the decision is as fresh as it was")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun, "A", .tApplied), "the same call with the current run is returned OK")
    Do $$$AssertEquals(tApplied.%ToJSON(), "{""applied"":1,""refusal"":""""}", "it applies")
    Do $$$AssertEquals(..Frozen(tUid, tLot), "0|2|applied|applied", "the lot is at 0, two ledger lines are written and the decision and the scene are applied")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun, "A", .tAgain), "the work again is returned OK")
    Do $$$AssertEquals(tAgain.%ToJSON(), "{""applied"":0,""refusal"":""no-decision""}", "it is refused no-decision: the decision is no longer pending")
    Do $$$AssertEquals(..Frozen(tUid, tLot), "0|2|applied|applied", "and nothing changed")
    Do $$$AssertNotTrue(##class(OcuRush.Engine.WorldLock).Held(), "and this process holds no world lock after applying or refusing")
    Set tRows = ..LogRows("OcuRush.Engine.Choice:Apply"), tCodes = "", tRuns = "", tIter = tRows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tCodes = tCodes _ $Select(tCodes = "": "", 1: ",") _ tRow.kind _ ":" _ tRow.code
        Set tRuns = tRuns _ $Select(tRuns = "": "", 1: ",") _ tRow.run
        Do $$$AssertEquals(tRow.subject, tUid, "the row " _ tRow.code _ " names the scene")
        If tRow.code '= "no-decision" Do $$$AssertEquals(tRow.day, 1, "the row " _ tRow.code _ " names the scene's day, 1")
    }
    Do ..AssertLogHoldsNoPassword("every refusal and the failure: ")
    Do $$$AssertEquals(tRuns, (tRun - 1) _ "," _ tRun _ "," _ tRun _ "," _ tRun _ "," _ tRun _ "," _ tRun, "and the run the work belonged to: the first call was of the run before")
    Do $$$AssertEquals(tCodes, "refusal:stale-run,refusal:resetting,refusal:stale-completion,refusal:not-ready,refusal:not-ready,refusal:no-decision", "the engine log holds one row for each call that was refused, in order")
    Do $$$AssertTrue((tRows.%Get(2).text [ "not its decision's own") && ($Extract(tRows.%Get(2).text, 1, 7) '= "ERROR #"), "the stale completion's row says why, with no prefix")
}

/// A pending decision of the first option that nothing completes, for the ready scene, applied through
/// <class>OcuRush.Test.ChoiceStepDouble</class> whose second ledger line fails: <method>OcuRush.Engine.Choice.Apply</method> returns the
/// error, and the lot, the ledger, the decision and the scene are as they were (the lot and the first ledger line are rolled back), no
/// transaction is left open and this process holds no world lock (<method>OcuRush.Engine.WorldLock.Held</method>).
Method TestAnErrorPartWayThroughTheEffectsRollsEverythingBack()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tLot = ..LotOf(tUid), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "A", .tId, ..#MARKDOWN, 1), 0, "a decision of the first option is stored, marked sent")
    Set tBefore = ..Frozen(tUid, tLot), tLevel = $TLevel
    Do $$$AssertEquals(tBefore, "1804|0|pending|ready", "the lot, the ledger, the decision and the scene before")
    Set tSC = ##class(OcuRush.Test.ChoiceStepDouble).Apply(tUid, tRun, "A", .tResult)
    Do $$$AssertStatusNotOK(tSC, "the effects fail on the second ledger line")
    Do $$$AssertTrue($System.Status.GetErrorText(tSC) [ ##class(OcuRush.Test.LedgerGatewayDouble).#FAILURE, "the error is the double's: " _ $System.Status.GetErrorText(tSC))
    Do $$$AssertEquals(..Frozen(tUid, tLot), tBefore, "the lot, the ledger, the decision and the scene are as they were")
    Do $$$AssertEquals($TLevel, tLevel, "no transaction is left open")
    Do $$$AssertNotTrue(##class(OcuRush.Engine.WorldLock).Held(), "the world lock was released: this process holds none")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun, "A", .tApplied), "the real class applies the same work")
    Do $$$AssertEquals(..Frozen(tUid, tLot), "0|2|applied|applied", "and the lot is at 0 with two ledger lines")
}

/// A pending decision of the letter <b>A</b> that nothing completes, for the ready scene, and a ledger line the test wrote under the uid the first line of
/// the choice takes, so that every <method>OcuRush.Engine.Choice.Apply</method> of the decision's own completion errors. Two completions with the letter <b>C</b> are
/// refused as stale and count nothing (<b>ApplyErrors</b> stays 0); neither does one of the run before or one while the game is <b>resetting</b>, whether the call is refused or, through
/// <class>OcuRush.Test.ChoiceWorkDouble</class>, returns an error. The first
/// error with the letter <b>A</b> counts 1: the scene stays <b>ready</b>, the decision <b>pending</b> and no <b>scene-not-carried-out</b> row is written. The second
/// fails the scene with <parameter>OcuRush.Engine.Choice.NOTCARRIEDTEXT</parameter> and the decision, writes one <b>scene-not-carried-out</b> row, leaves the lot
/// and the ledger (the test's line alone) as they were and holds no world lock; every call returns its error.
Method TestAnApplyThatErrorsOnEveryAttemptFailsTheScene()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tLot = ..LotOf(tUid), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "A", .tId, ..#MARKDOWN, 1), 0, "a decision of the first option is stored, marked sent")
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).InsertLedger(tUid _ "-L1", tRun, 1, tState.game.date, tUid, ..#MARKDOWN, "sell-lot", "stock", -1, "", "{}"), "a ledger line under the uid of the choice's first line is written")
    Set tBefore = ..Frozen(tUid, tLot)
    Do $$$AssertEquals(tBefore, "1804|1|pending|ready", "the lot, the ledger (that line), the decision and the scene before")
    Set tErrors = "SELECT ApplyErrors FROM OcuRush_Store.Scene WHERE SceneId = ?"
    For i = 1:1:2 {
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun, "C", .tWrong), "a completion with the letter C is refused")
        Do $$$AssertEquals(tWrong.refusal, "stale-completion", "as a stale completion")
        Do $$$AssertEquals(+..Text(tErrors, tUid), 0, "it counts nothing")
    }
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun - 1, "A", .tStale), "work of the run before is refused")
    Do $$$AssertEquals(+..Text(tErrors, tUid), 0, "a refusal returns no error, so nothing is counted")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is marked resetting")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun, "A", .tResetting), "work during a reset is refused")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'open'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is open again")
    Do $$$AssertEquals(+..Text(tErrors, tUid), 0, "a refusal returns no error, so nothing is counted")
    Do $$$AssertEquals(..Frozen(tUid, tLot), tBefore, "and nothing changed")
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.ChoiceWorkDouble).Apply(tUid, tRun - 1, "A", .tOtherRun), "an error of the run before is returned")
    Do $$$AssertEquals(+..Text(tErrors, tUid), 0, "it counts nothing")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is marked resetting")
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.ChoiceWorkDouble).Apply(tUid, tRun, "A", .tDuringReset), "an error during a reset is returned")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'open'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is open again")
    Do $$$AssertEquals(+..Text(tErrors, tUid), 0, "it counts nothing")
    Do $$$AssertEquals(..Frozen(tUid, tLot), tBefore, "and nothing changed")
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun, "A", .tFirst), "the first completion with the letter A errors")
    Do $$$AssertEquals(+..Text(tErrors, tUid), 1, "it counts 1")
    Do $$$AssertEquals(..Frozen(tUid, tLot), tBefore, "the scene stays ready, the decision pending, the lot and the ledger as they were")
    Do $$$AssertEquals(..LogRows("OcuRush.Engine.Choice:Apply", "scene-not-carried-out").%Size(), 0, "no row says the scene was not carried out")
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun, "A", .tSecond), "the second completion with the letter A errors")
    Do $$$AssertEquals(+..Text(tErrors, tUid), 2, "it counts 2")
    Do $$$AssertEquals(..Frozen(tUid, tLot), "1804|1|failed|failed", "the scene and the decision are failed, the lot and the ledger as they were")
    Do $$$AssertEquals(..Text("SELECT Message FROM OcuRush_Store.Scene WHERE SceneId = ?", tUid), ##class(OcuRush.Engine.Choice).#NOTCARRIEDTEXT, "the scene says in plain words that its choice could not be carried out")
    Do $$$AssertEquals(..LogRows("OcuRush.Engine.Choice:Apply", "scene-not-carried-out").%Size(), 1, "one row says the scene was not carried out")
    Set tRows = ..LogRows("OcuRush.Engine.Choice:Apply")
    Set tRow = tRows.%Get(tRows.%Size() - 1)
    Do $$$AssertEquals(tRow.kind _ "|" _ tRow.code _ "|" _ tRow.run _ "|" _ tRow.day _ "|" _ tRow.subject, "failure|scene-not-carried-out|" _ tRun _ "|1|" _ tUid, "it is the last row, a failure with the run, the day and the scene")
    Do ..AssertLogHoldsNoPassword()
    Do $$$AssertNotTrue(##class(OcuRush.Engine.WorldLock).Held(), "and this process holds no world lock")
}

/// A pending decision of the letter <b>A</b> for the ready scene whose <b>Completing</b> is 0 (the decision's own completion is not under way: a completion
/// of an expired decision of the same option, which the decision replaced), and a ledger line under the uid the first line of the choice takes, so
/// that the decision's own completion errors. <method>OcuRush.Engine.Choice.Apply</method> with the letter <b>A</b> is returned OK as the refusal
/// <b>stale-completion</b> before anything could error: <b>ApplyErrors</b> stays 0, the lot, the ledger, the decision and the scene are as they were and
/// one refusal row is written, and no fact of the choice is read from the product. With <b>Completing</b> 1 again the same call reads the facts, errors
/// and counts 1.
Method TestALateCompletionWithTheDecisionsLetterIsRefusedBeforeItCounts()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tLot = ..LotOf(tUid), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "A", .tId, ..#MARKDOWN, 1), 0, "a decision of the first option is stored, marked sent")
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).InsertLedger(tUid _ "-L1", tRun, 1, tState.game.date, tUid, ..#MARKDOWN, "sell-lot", "stock", -1, "", "{}"), "a ledger line under the uid of the choice's first line is written")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET Completing = 0 WHERE SceneId = ?", tUid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the decision is not completing")
    Set tBefore = ..Frozen(tUid, tLot), tErrors = "SELECT ApplyErrors FROM OcuRush_Store.Scene WHERE SceneId = ?"
    Do $$$AssertEquals(tBefore, "1804|1|pending|ready", "the lot, the ledger (that line), the decision and the scene before")
    Set tSkip = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun, "A", .tLate), "a completion with the decision's letter, while the decision is not completing, is returned OK")
    Do $$$AssertEquals(tLate.%ToJSON(), "{""applied"":0,""refusal"":""stale-completion""}", "it is refused stale-completion")
    Do $$$AssertEquals(+..Text(tErrors, tUid), 0, "nothing is counted")
    Do $$$AssertEquals(..Frozen(tUid, tLot), tBefore, "and nothing is written")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceConfirmed).Letters(##class(OcuRush.Test.ChoiceConfirmed).Sequence(tRun, tUid, tIssue, tSkip), "F"), 0, "it is refused before any fact of the choice is read from the product")
    Set tRows = ..LogRows("OcuRush.Engine.Choice:Apply")
    Do $$$AssertEquals(tRows.%Size() _ "|" _ tRows.%Get(0).kind _ "|" _ tRows.%Get(0).code, "1|refusal|stale-completion", "one refusal row is written")
    Do $$$AssertEquals(tRows.%Get(0).run _ "|" _ tRows.%Get(0).day _ "|" _ tRows.%Get(0).subject, tRun _ "|1|" _ tUid, "with the run, the scene's day and the scene")
    Do ..AssertLogHoldsNoPassword()
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET Completing = 1 WHERE SceneId = ?", tUid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the decision is completing again")
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun, "A", .tOwn), "the decision's own completion errors")
    Do $$$AssertEquals(+..Text(tErrors, tUid), 1, "and counts 1")
    Do $$$AssertTrue(##class(OcuRush.Test.ChoiceConfirmed).Letters(##class(OcuRush.Test.ChoiceConfirmed).Sequence(tRun, tUid, tIssue, tSkip), "F") > 0, "it read the facts of the choice from the product first, so the call log shows such reads")
    Do $$$AssertEquals(..Frozen(tUid, tLot), tBefore, "the scene stays ready and the decision pending")
    Do $$$AssertNotTrue(##class(OcuRush.Engine.WorldLock).Held(), "and this process holds no world lock")
}

/// A pending, completing decision of the letter <b>A</b> whose option the season's scene does not have: <method>OcuRush.Engine.Choice.Apply</method> errors
/// after it read the decision, and the error of the decision's own completion is counted all the same (<b>ApplyErrors</b> 1), the scene staying <b>ready</b>.
Method TestAnErrorAfterTheDecisionWasReadIsStillCounted()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tLot = ..LotOf(tUid), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "A", .tId, "OCR-no-such-option", 1), 0, "a decision of an option the scene does not have is stored, marked sent")
    Set tBefore = ..Frozen(tUid, tLot), tErrors = "SELECT ApplyErrors FROM OcuRush_Store.Scene WHERE SceneId = ?"
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun, "A", .tResult), "the completion errors once it has read the decision")
    Do $$$AssertEquals(+..Text(tErrors, tUid), 1, "and the error is counted")
    Do $$$AssertEquals(..Frozen(tUid, tLot), tBefore, "nothing else changed")
    Do $$$AssertNotTrue(##class(OcuRush.Engine.WorldLock).Held(), "and this process holds no world lock")
}

/// The row count of each table of the store, as <b>table=count</b> words in table order, <b>CallLog</b> left out (a read of the product writes a row there).
ClassMethod StoreCounts() As %String
{
    Set tText = "", tTables = ""
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT TABLE_NAME FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'OcuRush_Store' AND TABLE_TYPE = 'BASE TABLE' ORDER BY TABLE_NAME")
    While tRS.%Next() {
        Set tTables = tTables _ $ListBuild(tRS.%GetData(1))
    }
    Set tPointer = 0
    While $ListNext(tTables, tPointer, tTable) {
        If tTable = "CallLog" Continue
        Set tCount = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store." _ tTable)
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tTable _ "=" _ $Select(tCount.%Next(): tCount.%GetData(1), 1: "?")
    }
    Return tText
}

/// The number of rows of the call log.
ClassMethod CallLogCount() As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.CallLog")
    Return $Select(tRS.%Next(): +tRS.%GetData(1), 1: 0)
}

/// <method>OcuRush.Engine.Choice.Warm</method> at day 0 returns OK and changes nothing the game keeps: the row count of every store table but the call log is as it was, the
/// call log gained one row (the warm's one product read), and the fingerprint and the product's option count are as they were. A new game
/// (<method>OcuRush.Engine.Reset.NewGame</method>) runs it once more, which the process counter <b>^||OcuRush.Warmed</b> shows, and no <b>warm-error</b> row is in the engine log.
/// The default of the entry item's <b>PollSeconds</b> is at most 0.02 s.
Method TestTheChoicePathIsWarmedWithNoChange()
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tBefore), "the fingerprint is read before")
    Set tOptions = ##class(OcuRush.Product.Issues).OptionCount(), tCounts = ..StoreCounts(), tCalls = ..CallLogCount()
    Do $$$AssertTrue((tCounts [ "Decision=") && (tCounts [ "Scene=") && '(tCounts [ "=?"), "every store table is counted: " _ tCounts)
    Set tWarmed = +$Get(^||OcuRush.Warmed)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Warm(), "the warm returns OK")
    Do $$$AssertEquals(+$Get(^||OcuRush.Warmed), tWarmed + 1, "and counts itself once")
    Do $$$AssertEquals(..StoreCounts(), tCounts, "no store table but the call log gained or lost a row")
    Do $$$AssertEquals(..CallLogCount() - tCalls, 1, "the call log gained one row, the warm's one product read")
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).OptionCount(), tOptions, "the product's option count is as it was")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tAfter), "the fingerprint is read after")
    Do $$$AssertEquals(tAfter.%ToJSON(), tBefore.%ToJSON(), "the fingerprint is as it was")
    Set tWarmed = +$Get(^||OcuRush.Warmed)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).NewGame(.tRun), "a new game starts")
    Do $$$AssertEquals(+$Get(^||OcuRush.Warmed), tWarmed + 1, "and warms the choice path once")
    Do $$$AssertEquals(..LogRows("OcuRush.Engine.Choice:Apply", "warm-error").%Size(), 0, "no warm-error row is in the engine log")
    Do $$$AssertTrue(+##class(%Dictionary.CompiledProperty).%OpenId("OcuRush.Production.DecisionAdapter||PollSeconds").InitialExpression <= 0.02, "the entry item's poll waits at most 0.02 s between passes")
}

}
