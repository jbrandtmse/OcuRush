/// Pins that a choice that is not carried out schedules no consequence (Story 3.4, U-61; AD-2, AD-5), on an installed instance whose active season is <b>fixture-3day</b> and its
/// option <b>whole-lot-keep</b>, whose only effect is a later write-off (so the choice has nothing to write that day but its <class>OcuRush.Store.Consequence</class> row). A choice the route refuses,
/// and a completion that is stale, for a game being reset, for a scene that is not ready or a game on another day, that does not match its decision or that has expired, each leave the store with no
/// consequence row; a completion that is carried out stores exactly one, <b>scheduled</b> for the next day, and not a second when the work comes again; and a completion that fails after the row was
/// written (the decision cannot be marked <b>applied</b>) rolls the row back with the rest, and the choice then carried out stores it once. The assertions carry codes and counts only. It resets and starts games, so it runs only on a throwaway stack.
Class OcuRush.Test.LaterNotCarried Extends OcuRush.Test.ApiCase
{

/// The option of the fixture's expiry scene (letter C) whose only effect is a later write-off.
Parameter KEEP = "whole-lot-keep";

/// The number of consequence rows in the store.
ClassMethod Rows() As %Integer
{
    Return ..Count("SELECT COUNT(*) FROM OcuRush_Store.Consequence")
}

/// Asserts that the work <var>run</var> <var>letter</var> on the scene <var>uid</var> of the class <var>class</var> is returned OK and refused with the code <var>want</var>, and that nothing changed:
/// the lot, the ledger, the decision and the scene are as <var>before</var> gives them (<method>OcuRush.Test.ChoiceApplied.Frozen</method>), the store holds <var>rows</var> consequence rows (none by default) and this process holds no world lock.
Method AssertRefused(class As %String, uid As %String, run As %Integer, letter As %String, want As %String, lot As %String, before As %String, label As %String, rows As %Integer = 0)
{
    Do $$$AssertStatusOK($ClassMethod(class, "Apply", uid, run, letter, .tResult), label _ "the work is returned OK")
    Do $$$AssertEquals(tResult.applied _ "|" _ tResult.refusal, "0|" _ want, label _ "it is refused with its code")
    Do $$$AssertEquals(..Rows(), rows, label _ "the store holds " _ rows _ " consequence rows, as before")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Frozen(uid, lot), before, label _ "and the lot, the ledger, the decision and the scene are as they were")
    Do $$$AssertNotTrue(##class(OcuRush.Engine.WorldLock).Held(), label _ "and this process holds no world lock")
}

/// The refusals of the choice of the keep option, none of which stores a consequence. Over HTTP: an option the scene lacks (400), a scene that is none of today's (404) and a game being reset
/// (409), with no decision stored. Then, for a pending decision of the keep option marked sent and aged 15 seconds (so that every other refusal comes before <b>expired</b>): work of an earlier
/// run (<b>stale-run</b>), work during a reset (<b>resetting</b>), a letter that is not the decision's (<b>stale-completion</b>), a scene that is not ready and a game on another day (<b>not-ready</b>),
/// and, last, the same completion once it has expired (<b>expired</b>, the decision <b>failed</b>). After every one, the store holds no consequence row, and the lot and the ledger are untouched.
Method TestARefusedOrStaleChoiceSchedulesNothing()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tUid), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..Choose(tUid, "nosuch", .tBody), 400, "an option the scene lacks is answered 400")
    Do $$$AssertEquals(..Choose("OCR-x-D1-expiry-9", ..#KEEP, .tBody), 404, "a scene that is none of today's is answered 404")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is marked resetting")
    Do $$$AssertEquals(..Choose(tUid, ..#KEEP, .tBody), 409, "the keep option chosen during a reset is answered 409")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'open'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is open again")
    Do $$$AssertEquals(..Rows() _ "|" _ ..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision"), "0|0", "the three refused requests stored no decision and no consequence")
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "C", .tId, ..#KEEP, 1), 0, "a decision of the keep option is stored, marked sent")
    Set tBefore = ##class(OcuRush.Test.ChoiceApplied).Frozen(tUid, tLot)
    Do $$$AssertEquals(tBefore, "1804|0|pending|ready", "the lot, the ledger, the decision and the scene before")
    Do $$$AssertEquals(..AgeDecision(tUid), 1, "the decision is aged 15 seconds")
    Do ..AssertRefused("OcuRush.Engine.Choice", tUid, tRun - 1, "C", "stale-run", tLot, tBefore, "work of an earlier run: ")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is marked resetting again")
    Do ..AssertRefused("OcuRush.Engine.Choice", tUid, tRun, "C", "resetting", tLot, tBefore, "work during a reset: ")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'open'")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is open again")
    Do ..AssertRefused("OcuRush.Engine.Choice", tUid, tRun, "A", "stale-completion", tLot, tBefore, "a letter that is not the decision's: ")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'failed' WHERE SceneId = ?", tUid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the scene is marked failed")
    Set tFailedScene = ##class(OcuRush.Test.ChoiceApplied).Frozen(tUid, tLot)
    Do ..AssertRefused("OcuRush.Engine.Choice", tUid, tRun, "C", "not-ready", tLot, tFailedScene, "a scene that is not ready: ")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'ready' WHERE SceneId = ?", tUid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the scene is ready again")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Day FROM OcuRush_Store.Game")
    Do tRS.%Next()
    Set tDay = tRS.%GetData(1)
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Day = Day + 1")
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is on another day")
    Do ..AssertRefused("OcuRush.Engine.Choice", tUid, tRun, "C", "not-ready", tLot, tBefore, "a game on another day: ")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Day = ?", tDay)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the game is back on its day")
    Do ..AssertRefused("OcuRush.Engine.Choice", tUid, tRun, "C", "expired", tLot, "1804|0|failed|ready", "the completion of an expired decision: ")
}

/// The control of <method>TestARefusedOrStaleChoiceSchedulesNothing</method>: the same decision, fresh and with the right letter, is carried out, and the store then holds exactly one consequence row, for the
/// choice's scene, option and place 1, <b>scheduled</b> for day 2 with no entry. The lot and the ledger are untouched that day (the effect is a later one), the decision and the scene are <b>applied</b>, and the
/// work again is refused <b>no-decision</b> and stores no second row.
Method TestACarriedOutChoiceSchedulesItsConsequenceOnce()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tUid), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "C", .tId, ..#KEEP, 1), 0, "a decision of the keep option is stored, marked sent")
    Do $$$AssertEquals(..Rows(), 0, "the store holds no consequence row before")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun, "C", .tApplied), "the completion is returned OK")
    Do $$$AssertEquals(tApplied.applied _ "|" _ tApplied.refusal, "1|", "it is carried out")
    Do $$$AssertEquals(##class(OcuRush.Test.LaterScene).Rows(tRun), tUid _ "|1|whole-lot-keep|2|scheduled|0", "one consequence is stored, scheduled for day 2, with no entry")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Frozen(tUid, tLot), "1804|0|applied|applied", "the lot and the ledger are untouched that day, and the decision and the scene are applied")
    Do ..AssertRefused("OcuRush.Engine.Choice", tUid, tRun, "C", "no-decision", tLot, "1804|0|applied|applied", "the work again: ", 1)
}

/// A choice that fails after its later effect was stored: with <class>OcuRush.Test.ChoiceLaterDouble</class>, whose change of the decision to <b>applied</b>, the last write, is an error, the work is returned not OK. The store
/// then holds no consequence row, the lot, the ledger, the decision (still <b>pending</b>) and the scene are as they were, the transaction level is as it was and this process holds no world lock. The engine's own work
/// then carries the choice out, and the store holds its one row.
Method TestAChoiceThatFailsAfterSchedulingLeavesNoConsequence()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState), tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tUid), tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do $$$AssertEquals(..InsertDecision(tUid, tRun, tIssue, "C", .tId, ..#KEEP, 1), 0, "a decision of the keep option is stored, marked sent")
    Set tBefore = ##class(OcuRush.Test.ChoiceApplied).Frozen(tUid, tLot), tLevel = $TLevel
    Do $$$AssertEquals(tBefore, "1804|0|pending|ready", "the lot, the ledger, the decision and the scene before")
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.ChoiceLaterDouble).Apply(tUid, tRun, "C", .tFailed), "the work whose last write fails is returned not OK")
    Do $$$AssertEquals(..Rows(), 0, "the store holds no consequence row: it was rolled back with the rest")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Frozen(tUid, tLot), tBefore, "and the lot, the ledger, the decision and the scene are as they were")
    Do $$$AssertEquals($TLevel _ "|" _ ##class(OcuRush.Engine.WorldLock).Held(), tLevel _ "|0", "the transaction level is as it was and this process holds no world lock")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Apply(tUid, tRun, "C", .tApplied), "the engine's own work is returned OK")
    Do $$$AssertEquals(tApplied.applied _ "|" _ tApplied.refusal, "1|", "it carries the choice out")
    Do $$$AssertEquals(##class(OcuRush.Test.LaterScene).Rows(tRun), tUid _ "|1|whole-lot-keep|2|scheduled|0", "and the store holds its one consequence, scheduled for day 2")
}

}
