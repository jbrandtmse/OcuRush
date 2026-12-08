/// Pins the parts of Story 2.6's send path and Story 2.6c's confirmation that <class>OcuRush.Test.Choice</class> and
/// <class>OcuRush.Test.ChoiceConfirmed</class> reach only through the whole poll (AD-3, AD-5): the
/// claim of a decision row (<method>OcuRush.Store.Decision.Unsent</method> lists the unsent rows in id order and
/// <method>OcuRush.Store.Decision.Claim</method> takes each one once and gives the request's fields, <b>chosenAt</b> among them), the refusal of <b>OcuRush Choice</b>
/// (<method>OcuRush.Production.ChoiceOperation.Refuses</method>: while a reset is in progress, and for a request of another run), the product
/// status each issue status gives (<method>OcuRush.Production.ChoiceOperation.ProductStatusOf</method>), the answer that says a task was
/// completed before (<method>OcuRush.Production.ChoiceOperation.CompletedBefore</method>), the two writes that change a
/// product status or a cached issue status only from what the row holds (<method>OcuRush.Store.Decision.MarkProduct</method> and
/// <method>OcuRush.Store.IssueCache.Note</method>), the decision known by when it was chosen
/// (<method>OcuRush.Store.Decision.ChosenAtOf</method> and <method>OcuRush.Store.Decision.StatusOf</method>), the completion mark that holds only for the
/// decision of its <b>ChosenAt</b> (<method>OcuRush.Store.Decision.MarkCompleting</method>) and the one input <b>OcuRush Entry</b> takes
/// (<method>OcuRush.Production.EntryService.Takes</method>), and the same listing and claim of the weather calls (<method>OcuRush.Store.WeatherCall.Unsent</method> and
/// <method>OcuRush.Store.WeatherCall.Claim</method>), both queues' methods being <class>OcuRush.Store.Queue</class>'s (Story 4.0). It calls those class methods and makes no host
/// object, so no production code runs in the test's process. A test that reads or claims decision or weather-call rows marks the game <b>resetting</b> first,
/// so that the polling job of <b>OcuRush Entry</b> does not claim them, and deletes its rows. It sends no choice and makes no product call. It
/// resets games, so it runs only on a throwaway stack.
Class OcuRush.Test.ChoiceHosts Extends OcuRush.Test.GameCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// Marks the game <b>resetting</b>, which stops the polling job of <b>OcuRush Entry</b> from claiming, and waits for a pass that began before
/// the mark to finish. Returns 1 when the game row was marked.
ClassMethod PausePoll() As %Boolean
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    Hang 0.4
    Return (tRS.%ROWCOUNT = 1)
}

/// The class that a method of <var>class</var> comes from, as the compiler knows it ("" when the class has no such method).
ClassMethod Origin(class As %String, method As %String) As %String
{
    Set tMethod = ##class(%Dictionary.CompiledMethod).%OpenId(class _ "||" _ method)
    Return $Select($IsObject(tMethod): tMethod.Origin, 1: "")
}

/// The unsent decisions are listed in id order and only they; each is claimed once: the claim answers 1 with the run, the day, the scene, the
/// issue and the letter of the row, then 0 for the same row, 0 for an id with no row, and the claimed row is no longer listed. The rows are deleted. <b>Unsent</b> and <b>Claim</b> are
/// <class>OcuRush.Store.Queue</class>'s, which the weather calls share.
Method TestTheUnsentDecisionsAreListedInOrderAndEachIsClaimedOnce()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tPrefix = "OCR-" _ tRun _ "-D1-test-"
    Do $$$AssertTrue(..PausePoll(), "the game is marked resetting, so the polling job claims nothing")
    Do $$$AssertEquals(##class(OcuRush.Store.Decision).Unsent(), "", "no decision is unsent to begin with")
    Set tCodes = ..InsertDecision(tPrefix _ 1, tRun, "OCR-test-issue-1", "A", .tOne) _ ..InsertDecision(tPrefix _ 2, tRun, "OCR-test-issue-2", "B", .tTwo) _ ..InsertDecision(tPrefix _ 3, tRun, "OCR-test-issue-3", "C", .tThree)
    Do $$$AssertEquals(tCodes, "000", "three unsent decisions are inserted")
    Do $$$AssertEquals($ListToString(##class(OcuRush.Store.Decision).Unsent()), tOne _ "," _ tTwo _ "," _ tThree, "they are listed in id order")
    Do $$$AssertEquals(##class(OcuRush.Store.Decision).Claim(tTwo, .tRow), 1, "the second is claimed")
    Do $$$AssertEquals(tRow.%ToJSON(), {"run": (tRun), "day": 1, "sceneId": (tPrefix _ 2), "issueId": "OCR-test-issue-2", "letter": "B", "chosenAt": 0}.%ToJSON(), "with the fields of the request, and the row's ChosenAt")
    Do $$$AssertEquals(##class(OcuRush.Store.Decision).Claim(tTwo, .tAgain), 0, "claiming it again takes nothing")
    Do $$$AssertEquals(tAgain, "", "and gives no row")
    Do $$$AssertEquals(##class(OcuRush.Store.Decision).Claim(tThree + 1000, .tNone), 0, "an id with no row takes nothing")
    Do $$$AssertEquals($ListToString(##class(OcuRush.Store.Decision).Unsent()), tOne _ "," _ tThree, "the claimed row is no longer listed")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE Sent = 1"), 1, "and it is the only one marked sent")
    Do $$$AssertEquals(##class(OcuRush.Store.Decision).Claim(tOne, .tFirst) _ ##class(OcuRush.Store.Decision).Claim(tThree, .tLast), 11, "the other two are claimed once each")
    Do $$$AssertEquals(tFirst.sceneId _ "|" _ tLast.sceneId, tPrefix _ "1|" _ tPrefix _ "3", "each with its own row")
    Do $$$AssertEquals(##class(OcuRush.Store.Decision).Unsent(), "", "and none is listed any more")
    Do $$$AssertEquals(..Origin("OcuRush.Store.Decision", "Unsent") _ "|" _ ..Origin("OcuRush.Store.Decision", "Claim"), "OcuRush.Store.Queue|OcuRush.Store.Queue", "the listing and the claim are the queue's, not the decision's own")
    Do ..DeleteDecisions(tPrefix)
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision"), 0, "the rows are deleted")
}

/// The unsent weather calls are listed in id order and only they; each is claimed once: the claim answers 1 with the id, run, day, game date, mode, sample and kind of the row, then 0 for the same
/// row, 0 for an id with no row, and the claimed row is no longer listed. The rows are deleted. <b>Unsent</b> and <b>Claim</b> are <class>OcuRush.Store.Queue</class>'s, which the decisions share.
Method TestTheUnsentWeatherCallsAreListedInOrderAndEachIsClaimedOnce()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tClass = "OcuRush.Store.WeatherCall"
    Do $$$AssertTrue(..PausePoll(), "the game is marked resetting, so the polling job claims nothing")
    Do $$$AssertEquals($ClassMethod(tClass, "Unsent"), "", "no weather call is unsent to begin with")
    Set tOne = $ClassMethod(tClass, "Arm", tRun, 1, "2026-12-14", "recorded", "sample-1")
    Set tTwo = $ClassMethod(tClass, "Arm", tRun, 2, "2026-12-15", "recorded", "sample-2")
    Set tThree = $ClassMethod(tClass, "Arm", tRun, 3, "2026-12-16", "recorded", "sample-3")
    Do $$$AssertEquals($ListToString($ClassMethod(tClass, "Unsent")), tOne _ "," _ tTwo _ "," _ tThree, "three unsent weather calls are listed in id order")
    Do $$$AssertEquals($ClassMethod(tClass, "Claim", tTwo, .tRow), 1, "the second is claimed")
    Do $$$AssertEquals(tRow.%ToJSON(), {"id": (+tTwo), "run": (tRun), "day": 2, "gameDate": "2026-12-15", "mode": "recorded", "sample": "sample-2", "kind": "reading"}.%ToJSON(), "with the fields of the call")
    Do $$$AssertEquals($ClassMethod(tClass, "Claim", tTwo, .tAgain), 0, "claiming it again takes nothing")
    Do $$$AssertEquals(tAgain, "", "and gives no row")
    Do $$$AssertEquals($ClassMethod(tClass, "Claim", tThree + 1000, .tNone), 0, "an id with no row takes nothing")
    Do $$$AssertEquals($ListToString($ClassMethod(tClass, "Unsent")), tOne _ "," _ tThree, "the claimed row is no longer listed")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.WeatherCall WHERE Sent = 1"), 1, "and it is the only one marked sent")
    Do $$$AssertEquals($ClassMethod(tClass, "Claim", tOne, .tFirst) _ $ClassMethod(tClass, "Claim", tThree, .tLast), 11, "the other two are claimed once each")
    Do $$$AssertEquals(tFirst.day _ "|" _ tLast.day, "1|3", "each with its own row")
    Do $$$AssertEquals($ClassMethod(tClass, "Unsent"), "", "and none is listed any more")
    Do $$$AssertEquals(..Origin(tClass, "Unsent") _ "|" _ ..Origin(tClass, "Claim"), "OcuRush.Store.Queue|OcuRush.Store.Queue", "the listing and the claim are the queue's, not the weather call's own")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.WeatherCall WHERE Run = ?", tRun)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 3, "the three rows are deleted")
}

/// <b>OcuRush Choice</b> takes a request of the current run while no reset is in progress, and refuses one of the current run while a reset is
/// in progress and one of an earlier or a later run when none is. The game row is put back as it was.
Method TestAChoiceRequestIsRefusedDuringAResetAndForAnotherRun()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tClass = "OcuRush.Production.ChoiceOperation"
    Do $$$AssertEquals($ClassMethod(tClass, "Refuses", tRun), 0, "a request of the current run is taken while no reset is in progress")
    Do $$$AssertTrue(..PausePoll(), "the game is marked resetting")
    Do $$$AssertEquals($ClassMethod(tClass, "Refuses", tRun), 1, "a request of the current run is refused while a reset is in progress")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'ready'")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 0, "the game is no longer resetting")
    Do $$$AssertEquals($ClassMethod(tClass, "Refuses", tRun - 1), 1, "a request of an earlier run is refused")
    Do $$$AssertEquals($ClassMethod(tClass, "Refuses", tRun + 1), 1, "and one of a later run")
}

/// A decision of the run before the current one, claimed by the poll of <b>OcuRush Entry</b>, is sent to <b>OcuRush Choice</b>, which refuses it
/// (AD-5): within 2 seconds of the claim the engine log holds one refusal row, <b>stale-run</b>, from <b>Complete</b>, with the old run and the
/// scene it names. The decision row is deleted after.
Method TestAChoiceRequestOfAnotherRunIsRefusedAndLogged()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run() - 1, tScene = "OCR-" _ tRun _ "-D1-test-1"
    Do $$$AssertEquals(..InsertDecision(tScene, tRun, "OCR-test-issue-1", "A", .tId), 0, "a decision of the run before the current one is inserted, unsent")
    For i = 1:1:100 {
        If ..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE SceneId = ? AND Sent = 1", tScene) Quit
        Hang 0.1
    }
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE SceneId = ? AND Sent = 1", tScene), 1, "the poll claimed it")
    For i = 1:1:20 {
        If ..LogRows("OcuRush.Production.ChoiceOperation:Complete").%Size() Quit
        Hang 0.1
    }
    Set tRows = ..LogRows("OcuRush.Production.ChoiceOperation:Complete")
    Do $$$AssertEquals(tRows.%Size(), 1, "within 2 seconds of the claim the engine log holds one row from Complete: " _ ..RowCodes(tRows))
    Set tRow = tRows.%Get(0)
    Do $$$AssertEquals(tRow.kind _ "|" _ tRow.code _ "|" _ tRow.run _ "|" _ tRow.subject, "refusal|stale-run|" _ tRun _ "|" _ tScene, "it is a refusal stale-run that names the old run and the scene")
    Do $$$AssertEquals(tRow.day, 1, "and the day of the request")
    Do ..AssertLogHoldsNoPassword()
    Do ..DeleteDecisions(tScene)
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE SceneId = ?", tScene), 0, "the decision row is deleted")
}

/// <b>OcuRush Entry</b> takes a choice request or a weather request: not a text, and not an object of another class.
Method TestTheEntryServiceTakesAChoiceOrAWeatherRequest()
{
    Set tClass = "OcuRush.Production.EntryService"
    Do $$$AssertEquals($ClassMethod(tClass, "Takes", ##class(OcuRush.Production.ChoiceRequest).%New()), 1, "a choice request is taken")
    Do $$$AssertEquals($ClassMethod(tClass, "Takes", ##class(OcuRush.Production.WeatherRequest).%New()), 1, "a weather request is taken")
    Do $$$AssertEquals($ClassMethod(tClass, "Takes", "not a request"), 0, "a text is not")
    Do $$$AssertEquals($ClassMethod(tClass, "Takes", ##class(OcuRush.Store.Decision).%New()), 0, "nor an object that is neither a choice request nor a weather request")
}

/// The product status the confirmation records for an issue status: <b>confirmed</b> for <b>closed</b> (in any letter case),
/// <b>actionError</b> for <b>workflow action error</b> (in any letter case), and nothing ("", so the confirmation goes on) for <b>workflow action
/// triggered</b>, <b>workflow</b>, <b>open</b> and no status.
Method TestTheProductStatusOfEachIssueStatus()
{
    Set tClass = "OcuRush.Production.ChoiceOperation"
    Do $$$AssertEquals($ClassMethod(tClass, "ProductStatusOf", "closed"), "confirmed", "a closed issue is confirmed")
    Do $$$AssertEquals($ClassMethod(tClass, "ProductStatusOf", "Closed"), "confirmed", "in any letter case")
    Do $$$AssertEquals($ClassMethod(tClass, "ProductStatusOf", "workflow action error"), "actionError", "an issue in workflow action error is an action error")
    Do $$$AssertEquals($ClassMethod(tClass, "ProductStatusOf", "Workflow Action Error"), "actionError", "in any letter case")
    Do $$$AssertEquals($ClassMethod(tClass, "ProductStatusOf", "workflow action triggered"), "", "an issue the product still waits to hear about is not final")
    Do $$$AssertEquals($ClassMethod(tClass, "ProductStatusOf", "workflow"), "", "nor is one at workflow")
    Do $$$AssertEquals($ClassMethod(tClass, "ProductStatusOf", "open"), "", "nor one that is open")
    Do $$$AssertEquals($ClassMethod(tClass, "ProductStatusOf", ""), "", "nor one with no status")
}

/// <method>OcuRush.Store.Decision.MarkProduct</method> changes the product status of the scene's decision in the run only from the status it
/// names: 1 row from <b>awaiting</b> to <b>confirmed</b>, then 0 for the same call again, 0 for another run and 0 for a scene with no row; and
/// <b>actionError</b> to <b>repaired</b> the same way. <method>OcuRush.Store.IssueCache.Note</method> changes the status of the issue's row in the
/// run (1 row, the other columns as they were), changes nothing for another run, and inserts no row for an issue the cache does not hold. The
/// rows belong to the run before the current one, with the game marked <b>resetting</b> so that the polling job claims none, and are deleted.
Method TestTheProductStatusAndTheCacheChangeOnlyFromWhatTheyHold()
{
    Set tEarlier = ##class(OcuRush.Engine.Reset).Run() - 1, tPrefix = "OCR-" _ tEarlier _ "-D1-test-"
    Set tDecision = "OcuRush.Store.Decision", tCache = "OcuRush.Store.IssueCache"
    Do $$$AssertTrue(..PausePoll(), "the game is marked resetting, so the polling job claims nothing")
    Do $$$AssertEquals(..InsertDecision(tPrefix _ 1, tEarlier, "OCR-test-issue-1", "A", .tId), 0, "a decision is inserted, awaiting the product")
    Do $$$AssertEquals(..Product(tPrefix _ 1), "awaiting", "its product status is awaiting")
    Do $$$AssertEquals($ClassMethod(tDecision, "MarkProduct", tPrefix _ 1, tEarlier + 1, "awaiting", "confirmed"), 0, "another run's call changes nothing")
    Do $$$AssertEquals($ClassMethod(tDecision, "MarkProduct", tPrefix _ 9, tEarlier, "awaiting", "confirmed"), 0, "nor does a call for a scene with no row")
    Do $$$AssertEquals($ClassMethod(tDecision, "MarkProduct", tPrefix _ 1, tEarlier, "actionError", "repaired"), 0, "nor does a call from a status the row does not hold")
    Do $$$AssertEquals(..Product(tPrefix _ 1), "awaiting", "so the row is as it was")
    Do $$$AssertEquals($ClassMethod(tDecision, "MarkProduct", tPrefix _ 1, tEarlier, "awaiting", "confirmed"), 1, "the call of the row's run from awaiting changes one row")
    Do $$$AssertEquals(..Product(tPrefix _ 1), "confirmed", "to confirmed")
    Do $$$AssertEquals($ClassMethod(tDecision, "MarkProduct", tPrefix _ 1, tEarlier, "awaiting", "actionError"), 0, "the same call again changes nothing: the row no longer awaits")
    Do $$$AssertEquals(..Product(tPrefix _ 1), "confirmed", "and a final status stays")
    Do $$$AssertEquals(..InsertDecision(tPrefix _ 2, tEarlier, "OCR-test-issue-2", "A"), 0, "a second decision is inserted")
    Do $$$AssertEquals($ClassMethod(tDecision, "MarkProduct", tPrefix _ 2, tEarlier, "awaiting", "actionError"), 1, "it is marked an action error from awaiting")
    Do $$$AssertEquals($ClassMethod(tDecision, "MarkProduct", tPrefix _ 2, tEarlier, "actionError", "repaired"), 1, "and repaired from an action error")
    Do $$$AssertEquals(..Product(tPrefix _ 2) _ "|" _ ..Product(tPrefix _ 1), "repaired|confirmed", "each row holds its own status")
    Do ..DeleteDecisions(tPrefix)
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision"), 0, "the decision rows are deleted")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO OcuRush_Store.IssueCache (IssueId, Run, Status, Kpi) VALUES (?, ?, 'workflow', 'OcuRushExpiry')", "OCR-test-issue-3", tEarlier)
    Do $$$AssertEquals(tRS.%SQLCODE, 0, "a cache row is inserted")
    Do $$$AssertEquals($ClassMethod(tCache, "Note", "OCR-test-issue-3", tEarlier + 1, "closed"), 0, "a note for another run changes nothing")
    Do $$$AssertEquals(..CachedStatus("OCR-test-issue-3"), "workflow", "so the row is as it was")
    Do $$$AssertEquals($ClassMethod(tCache, "Note", "OCR-test-issue-3", tEarlier, "workflow action triggered"), 1, "a note for the row's run changes one row")
    Do $$$AssertEquals(..CachedStatus("OCR-test-issue-3"), "workflow action triggered", "to the status noted")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Kpi FROM OcuRush_Store.IssueCache WHERE IssueId = ?", "OCR-test-issue-3"), "OcuRushExpiry", "and the other columns are as they were")
    Do $$$AssertEquals($ClassMethod(tCache, "Note", "OCR-test-issue-4", tEarlier, "closed"), 0, "a note for an issue the cache does not hold changes nothing")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.IssueCache"), 1, "and inserts no row")
    Do ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.IssueCache WHERE IssueId = ?", "OCR-test-issue-3")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.IssueCache"), 0, "the cache row is deleted")
}

/// The answer of the product that says the task was completed before: HTTP 400 with the product's text "not in workflow status" is known; HTTP 400
/// with another text, and the same text with another HTTP status (200 or 500), are not.
Method TestACompletionOfACompletedTaskIsKnownByItsAnswer()
{
    Set tClass = "OcuRush.Production.ChoiceOperation"
    Set tText = "Issue with id [OCR-1-D1-expiry-1] is not in workflow status."
    Do $$$AssertEquals($ClassMethod(tClass, "CompletedBefore", 400, tText), 1, "a 400 with the product's text is known")
    Do $$$AssertEquals($ClassMethod(tClass, "CompletedBefore", 400, "ERROR #5001: POST /api/SC/scbi/v1/completeissueworkflow/x answered 400: " _ tText), 1, "also inside the error text of the call")
    Do $$$AssertEquals($ClassMethod(tClass, "CompletedBefore", 400, "Issue with id [x] is still running."), 0, "a 400 that says the issue is still running is not")
    Do $$$AssertEquals($ClassMethod(tClass, "CompletedBefore", 200, ""), 0, "a 200 is not")
    Do $$$AssertEquals($ClassMethod(tClass, "CompletedBefore", 500, tText), 0, "a 500 with the text is not")
    Do $$$AssertEquals($ClassMethod(tClass, "CompletedBefore", 0, ""), 0, "no answer is not")
}

/// The decision of a scene is known by when it was chosen: for rows of the run before the current one, with the game marked <b>resetting</b> so that
/// the polling job claims none, <b>ChosenAtOf</b> gives the row's <b>ChosenAt</b> and "" for another run and for another scene; <b>StatusOf</b> gives
/// the row's status for its <b>ChosenAt</b> and "" for another one and for "" (a replaced decision); and <b>MarkProduct</b> given a wrong
/// <b>chosenAt</b> changes 0 rows and given the right one 1. The rows are deleted.
Method TestTheDecisionIsKnownByWhenItWasChosen()
{
    Set tEarlier = ##class(OcuRush.Engine.Reset).Run() - 1, tPrefix = "OCR-" _ tEarlier _ "-D1-test-"
    Set tDecision = "OcuRush.Store.Decision"
    Do $$$AssertTrue(..PausePoll(), "the game is marked resetting, so the polling job claims nothing")
    Do $$$AssertEquals(..InsertDecision(tPrefix _ 1, tEarlier, "OCR-test-issue-1", "A"), 0, "a decision is inserted")
    Do $$$AssertEquals($ClassMethod(tDecision, "ChosenAtOf", tPrefix _ 1, tEarlier), 0, "its ChosenAt is 0, since the store holds no scene of it")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET ChosenAt = 123.456789 WHERE SceneId = ?", tPrefix _ 1)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "its ChosenAt is set to 123.456789")
    Do $$$AssertEquals($ClassMethod(tDecision, "ChosenAtOf", tPrefix _ 1, tEarlier), 123.456789, "ChosenAtOf gives it")
    Do $$$AssertEquals($ClassMethod(tDecision, "ChosenAtOf", tPrefix _ 1, tEarlier + 1), "", "ChosenAtOf gives nothing for another run")
    Do $$$AssertEquals($ClassMethod(tDecision, "ChosenAtOf", tPrefix _ 9, tEarlier), "", "and nothing for a scene with no row")
    Do $$$AssertEquals($ClassMethod(tDecision, "StatusOf", tPrefix _ 1, tEarlier, 123.456789), "pending", "StatusOf gives the status for the right ChosenAt")
    Do $$$AssertEquals($ClassMethod(tDecision, "StatusOf", tPrefix _ 1, tEarlier, 123), "", "and nothing for a wrong one")
    Do $$$AssertEquals($ClassMethod(tDecision, "StatusOf", tPrefix _ 1, tEarlier, ""), "", "and nothing for none")
    Do $$$AssertEquals($ClassMethod(tDecision, "StatusOf", tPrefix _ 1, tEarlier + 1, 123.456789), "", "nor for another run")
    Do $$$AssertEquals($ClassMethod(tDecision, "MarkProduct", tPrefix _ 1, tEarlier, "awaiting", "confirmed", 123), 0, "MarkProduct with a wrong chosenAt changes nothing")
    Do $$$AssertEquals(..Product(tPrefix _ 1), "awaiting", "so the row is as it was")
    Do $$$AssertEquals($ClassMethod(tDecision, "MarkProduct", tPrefix _ 1, tEarlier, "awaiting", "confirmed", 123.456789), 1, "with the right chosenAt it changes one row")
    Do $$$AssertEquals(..Product(tPrefix _ 1), "confirmed", "to confirmed")
    Do ..DeleteDecisions(tPrefix)
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision"), 0, "the rows are deleted")
}

/// <method>OcuRush.Store.Decision.MarkCompleting</method> sets <b>Completing</b> of the decision of the scene in the run only for the
/// <b>ChosenAt</b> it is given: 0 rows for another <b>ChosenAt</b>, for another run and for "" (the decision was replaced or is gone), 1 row for
/// the row's own values, after which <b>Completing</b> reads 1, and 1 row for <var>to</var> 0, which sets it back. The row belongs to the run before
/// the current one, with the game marked <b>resetting</b> so that the polling job claims none, and is deleted.
Method TestTheCompletionMarkHoldsOnlyForItsChosenAt()
{
    Set tEarlier = ##class(OcuRush.Engine.Reset).Run() - 1, tScene = "OCR-" _ tEarlier _ "-D1-test-1"
    Set tDecision = "OcuRush.Store.Decision"
    Do $$$AssertTrue(..PausePoll(), "the game is marked resetting, so the polling job claims nothing")
    Do $$$AssertEquals(..InsertDecision(tScene, tEarlier, "OCR-test-issue-1", "A"), 0, "a decision is inserted, not completing")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET ChosenAt = 123.456789 WHERE SceneId = ?", tScene)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "its ChosenAt is set to 123.456789")
    Do $$$AssertEquals(..Completing(tScene), 0, "it is not completing")
    Do $$$AssertEquals($ClassMethod(tDecision, "MarkCompleting", tScene, tEarlier, 123), 0, "another ChosenAt changes nothing")
    Do $$$AssertEquals($ClassMethod(tDecision, "MarkCompleting", tScene, tEarlier + 1, 123.456789), 0, "nor does another run")
    Do $$$AssertEquals($ClassMethod(tDecision, "MarkCompleting", tScene, tEarlier, ""), 0, "nor does an empty ChosenAt (the decision was replaced or is gone)")
    Do $$$AssertEquals($ClassMethod(tDecision, "MarkCompleting", tScene _ "9", tEarlier, 123.456789), 0, "nor does a scene with no row")
    Do $$$AssertEquals(..Completing(tScene), 0, "so the row is as it was")
    Do $$$AssertEquals($ClassMethod(tDecision, "MarkCompleting", tScene, tEarlier, 123.456789), 1, "the row's own values change one row")
    Do $$$AssertEquals(..Completing(tScene), 1, "which is now completing")
    Do $$$AssertEquals($ClassMethod(tDecision, "MarkCompleting", tScene, tEarlier, 123.456789, 0), 1, "and to 0 sets it back, one row")
    Do $$$AssertEquals(..Completing(tScene), 0, "it is not completing again")
    Do ..DeleteDecisions(tScene)
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision"), 0, "the row is deleted")
}

/// <b>Completing</b> of the decision of the scene <var>sceneId</var>, "" when there is no row.
ClassMethod Completing(sceneId As %String) As %String
{
    Return ##class(OcuRush.Test.ChoiceApplied).Text("SELECT Completing FROM OcuRush_Store.Decision WHERE SceneId = ?", sceneId)
}

/// The product status of the decision of the scene <var>sceneId</var>, "" when there is no row.
ClassMethod Product(sceneId As %String) As %String
{
    Return ##class(OcuRush.Test.ChoiceApplied).Text("SELECT ProductStatus FROM OcuRush_Store.Decision WHERE SceneId = ?", sceneId)
}

/// The status of the cache row of the issue <var>issueId</var>, "" when there is no row.
ClassMethod CachedStatus(issueId As %String) As %String
{
    Return ##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status FROM OcuRush_Store.IssueCache WHERE IssueId = ?", issueId)
}

}
