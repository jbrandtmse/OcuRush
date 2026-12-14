/// Pins the branches of the advance's repair of an <b>actionError</b> choice (<method>OcuRush.Engine.Advance.RepairOne</method>, AD-3, Story 3.0c,
/// ledger DW-118) that the tests of <class>OcuRush.Test.ChoiceRepaired</class> do not reach with a real product: a report of the action status that
/// fails, an issue the product holds at a status the repair leaves as it is, and a read of the issue that fails. A decision is stored <b>applied</b> and <b>actionError</b> by
/// SQL, and <class>OcuRush.Test.AdvanceRepairDouble</class> gives the status of its issue (the read of the product is its only step that is not
/// the engine's own, or it throws an error as a failed read would), so a report that is made is the real call, on an issue the product does not
/// hold, which fails at once. Each attempt that does
/// not end <b>repaired</b> counts one in the decision's <b>Repairs</b> and is one <b>repair-error</b> row of the engine log with the run, the
/// decision's day and the scene; the decision stays <b>applied</b> and <b>actionError</b>, and after two attempts nothing is tried again. A test
/// asserts on codes and counts, never on the text of a row. It resets the game, so it runs only on a throwaway stack.
Class OcuRush.Test.AdvanceRepair Extends OcuRush.Test.GameCase
{

/// The double of the engine.
Parameter DOUBLE = "OcuRush.Test.AdvanceRepairDouble";

/// The uid of the issue the product does not hold.
Parameter ISSUE = "OCR-qa-repair-no-such-issue";

/// The scene of the stored decision.
Parameter SCENE = "OCR-qa-repair-D1-expiry-1";

/// Stores the decision of <parameter>SCENE</parameter> for the current run, <b>applied</b> and <b>actionError</b>, and gives the run.
Method StageDecision() As %Integer
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertEquals(..InsertDecision(..#SCENE, tRun, ..#ISSUE, "A", .tId, "test", 1), 0, "a decision is stored")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET Status = 'applied', ProductStatus = 'actionError' WHERE SceneId = ?", ..#SCENE)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "it is applied and an action error")
    Do $$$AssertEquals(..InsertCache(..#ISSUE, tRun, "workflow action triggered"), 0, "the issue cache holds the issue as the choice left it")
    Do $$$AssertTrue($IsObject(##class(OcuRush.Store.Game).Current()), "the game row is there")
    Return tRun
}

/// The decision's <b>Repairs</b>, its status and its product status as one text.
ClassMethod State() As %String
{
    Return ##class(OcuRush.Test.ChoiceApplied).Text("SELECT COALESCE(Repairs, 0) || '|' || Status || '|' || ProductStatus FROM OcuRush_Store.Decision WHERE SceneId = ?", ..#SCENE)
}

/// Runs the repair three times with the issue read at <var>status</var> and asserts that the decision is tried twice and then left alone: after each
/// try it is <b>applied</b> and <b>actionError</b> with <b>Repairs</b> 1, 2, 2, the log holds 1, 2, 2 rows of the repair, every one a <b>failure</b>
/// <b>repair-error</b> of the run, day 1 and the scene, and the issue cache holds <var>cached</var> (by default the status the repair read; never
/// <b>closed</b>).
Method AssertTriedTwiceAndLeftAlone(status As %String, cached As %String = "")
{
    If cached = "" Set cached = status
    Set tRun = ..StageDecision()
    Do ##class(OcuRush.Test.AdvanceRepairDouble).ReadAs(status)
    For i = 1:1:3 {
        Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceRepairDouble).RepairAll(), "the repair " _ i _ " returns OK: its errors are not returned")
        Set tTries = $Case(i, 1: 1, : 2)
        Do $$$AssertEquals(..State(), tTries _ "|applied|actionError", "after the repair " _ i _ " the decision counts " _ tTries _ " and is still applied and an action error")
        Set tRows = ..LogRows(##class(OcuRush.Engine.Advance).#REPAIRSOURCE)
        Do $$$AssertEquals(tRows.%Size(), tTries, "the log holds " _ tTries _ " row(s) of the repair")
        Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).CachedStatus(..#ISSUE), cached, "the cache holds " _ cached _ ", and never says closed")
    }
    Do ##class(OcuRush.Test.AdvanceRepairDouble).ReadAs("")
    Set tIter = ..LogRows(##class(OcuRush.Engine.Advance).#REPAIRSOURCE).%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Do $$$AssertEquals(tRow.kind _ "|" _ tRow.code _ "|" _ tRow.run _ "|" _ tRow.day _ "|" _ tRow.subject, "failure|repair-error|" _ tRun _ "|1|" _ ..#SCENE, "a row is a repair-error with the run, the decision's day and the scene")
    }
    Do ..AssertLogHoldsNoPassword()
    Do ..DeleteDecisions(..#SCENE)
}

/// A decision whose issue the product reads at <b>workflow action triggered</b> but whose report fails (the product holds no such issue, so the
/// real report returns an error at once): the repair does not mark it <b>repaired</b> after the failed report. It is tried twice, each with one
/// <b>repair-error</b> row, and then left alone. A mutation that marks <b>repaired</b> after a failed report is red here.
Method TestAReportThatFailsLeavesTheChoiceAnActionErrorAndCountsTheTry()
{
    Do ..AssertTriedTwiceAndLeftAlone("workflow action triggered")
}

/// A decision whose issue the product holds at <b>workflow action error</b>, a status the repair leaves as it is: no report, no mark. It is tried
/// twice, each with one <b>repair-error</b> row, and then left alone.
Method TestAnIssueInWorkflowActionErrorIsLeftAsItIsAndCountsTheTry()
{
    Do ..AssertTriedTwiceAndLeftAlone("workflow action error")
}

/// A decision whose issue cannot be read (the read throws an error, as when the product's list cannot be reached): the repair turns the error into
/// words, so it is not returned and the advance goes on, and the issue cache stays as the choice left it. It is tried twice, each with one
/// <b>repair-error</b> row, and then left alone.
Method TestAReadThatFailsIsCountedAndNotReturned()
{
    Do ..AssertTriedTwiceAndLeftAlone(##class(OcuRush.Test.AdvanceRepairDouble).#THROW, "workflow action triggered")
}

/// A decision whose issue the product reads at <b>closed</b> is marked <b>repaired</b> with no report (a report of the double's issue would fail), the
/// cache says <b>closed</b>, and the log holds no row of the repair: the success branch with the same staging as the failing ones.
Method TestAClosedIssueIsMarkedRepairedWithNoRowOfTheRepair()
{
    Do ..StageDecision()
    Do ##class(OcuRush.Test.AdvanceRepairDouble).ReadAs("closed")
    Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceRepairDouble).RepairAll(), "the repair returns OK")
    Do ##class(OcuRush.Test.AdvanceRepairDouble).ReadAs("")
    Do $$$AssertEquals(..State(), "0|applied|repaired", "the decision reads repaired and counts no repair")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).CachedStatus(..#ISSUE), ##class(OcuRush.Store.IssueCache).#CLOSED, "the cache reads closed: the status the repair read")
    Do $$$AssertEquals(..LogRows(##class(OcuRush.Engine.Advance).#REPAIRSOURCE).%Size(), 0, "the log holds no row of the repair")
    Do ..DeleteDecisions(..#SCENE)
}

/// Gives the engine's own read of an issue back and removes the decision, also after a test that stopped early.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Test.AdvanceRepairDouble).ReadAs("")
    Do ..DeleteDecisions(..#SCENE)
    Do ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.IssueCache WHERE IssueId = ?", ..#ISSUE)
    Return ##super(testname)
}

}
