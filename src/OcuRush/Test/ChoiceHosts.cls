/// Pins the parts of Story 2.6's send path that <class>OcuRush.Test.Choice</class> reaches only through the whole poll (AD-3, AD-5): the
/// claim of a decision row (<method>OcuRush.Store.Decision.Unsent</method> lists the unsent rows in id order and
/// <method>OcuRush.Store.Decision.Claim</method> takes each one once and gives the request's fields), the refusal of <b>OcuRush Choice</b>
/// (<method>OcuRush.Production.ChoiceOperation.Refuses</method>: while a reset is in progress, and for a request of another run) and the one
/// input <b>OcuRush Entry</b> takes (<method>OcuRush.Production.EntryService.Takes</method>). It calls those class methods and makes no host
/// object, so no production code runs in the test's process. A test that reads or claims decision rows marks the game <b>resetting</b> first,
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

/// The unsent decisions are listed in id order and only they; each is claimed once: the claim answers 1 with the run, the day, the scene, the
/// issue and the letter of the row, then 0 for the same row, 0 for an id with no row, and the claimed row is no longer listed. The rows are deleted.
Method TestTheUnsentDecisionsAreListedInOrderAndEachIsClaimedOnce()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tPrefix = "OCR-" _ tRun _ "-D1-test-"
    Do $$$AssertTrue(..PausePoll(), "the game is marked resetting, so the polling job claims nothing")
    Do $$$AssertEquals(##class(OcuRush.Store.Decision).Unsent(), "", "no decision is unsent to begin with")
    Set tCodes = ..InsertDecision(tPrefix _ 1, tRun, "OCR-test-issue-1", "A", .tOne) _ ..InsertDecision(tPrefix _ 2, tRun, "OCR-test-issue-2", "B", .tTwo) _ ..InsertDecision(tPrefix _ 3, tRun, "OCR-test-issue-3", "C", .tThree)
    Do $$$AssertEquals(tCodes, "000", "three unsent decisions are inserted")
    Do $$$AssertEquals($ListToString(##class(OcuRush.Store.Decision).Unsent()), tOne _ "," _ tTwo _ "," _ tThree, "they are listed in id order")
    Do $$$AssertEquals(##class(OcuRush.Store.Decision).Claim(tTwo, .tRow), 1, "the second is claimed")
    Do $$$AssertEquals(tRow.%ToJSON(), {"run": (tRun), "day": 1, "sceneId": (tPrefix _ 2), "issueId": "OCR-test-issue-2", "letter": "B"}.%ToJSON(), "with the fields of the request")
    Do $$$AssertEquals(##class(OcuRush.Store.Decision).Claim(tTwo, .tAgain), 0, "claiming it again takes nothing")
    Do $$$AssertEquals(tAgain, "", "and gives no row")
    Do $$$AssertEquals(##class(OcuRush.Store.Decision).Claim(tThree + 1000, .tNone), 0, "an id with no row takes nothing")
    Do $$$AssertEquals($ListToString(##class(OcuRush.Store.Decision).Unsent()), tOne _ "," _ tThree, "the claimed row is no longer listed")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE Sent = 1"), 1, "and it is the only one marked sent")
    Do ..DeleteDecisions(tPrefix)
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision"), 0, "the rows are deleted")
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

/// <b>OcuRush Entry</b> takes only a choice request: not a text, and not an object of another class.
Method TestTheEntryServiceTakesOnlyAChoiceRequest()
{
    Set tClass = "OcuRush.Production.EntryService"
    Do $$$AssertEquals($ClassMethod(tClass, "Takes", ##class(OcuRush.Production.ChoiceRequest).%New()), 1, "a choice request is taken")
    Do $$$AssertEquals($ClassMethod(tClass, "Takes", "not a request"), 0, "a text is not")
    Do $$$AssertEquals($ClassMethod(tClass, "Takes", ##class(OcuRush.Store.Decision).%New()), 0, "nor an object that is not a choice request")
}

}
