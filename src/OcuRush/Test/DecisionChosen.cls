/// Pins <method>OcuRush.Store.Decision.Chosen</method> (Story 5.2): the options a run's applied decisions took on days before a given day, and no others. The test writes its
/// own decision rows, under two run numbers that no game uses and scene ids of its own, marked as sent so that the production never takes them, and removes them before
/// and after each test.
Class OcuRush.Test.DecisionChosen Extends %UnitTest.TestCase
{

/// The run of the decisions the tests look at.
Parameter RUN = 9990001;

/// A run of another game, whose decision must never show.
Parameter OTHERRUN = 9990002;

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

Method OnBeforeOneTest(testname As %String) As %Status
{
    Do ..Clear()
    Return $$$OK
}

Method OnAfterOneTest(testname As %String) As %Status
{
    Do ..Clear()
    Return $$$OK
}

/// Removes the decisions of the two runs of this class.
ClassMethod Clear()
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.Decision WHERE Run IN (?, ?)", ..#RUN, ..#OTHERRUN)
}

/// Writes one decision row of run <var>run</var>, marked as sent, so that the production's poller (<class>OcuRush.Production.DecisionAdapter</class>, which takes every
/// row whose <b>Sent</b> is 0) never sends it.
ClassMethod Put(run As %Integer, sceneId As %String, day As %Integer, option As %String, status As %String)
{
    Set tDecision = ##class(OcuRush.Store.Decision).%New()
    Set tDecision.SceneId = sceneId, tDecision.Run = run, tDecision.Day = day, tDecision.OptionId = option, tDecision.Status = status, tDecision.Sent = 1
    $$$ThrowOnError(tDecision.%Save())
}

/// The options of the applied decisions of the run on days before the day asked for are returned, once each, and no others: a decision still <b>pending</b>, one that <b>failed</b>, one of
/// the day asked for or a later day, and one of another run take nothing; a run with no decision, and the first day, give none.
Method TestOnlyAnAppliedDecisionOfAnEarlierDayOfTheRunCounts()
{
    Do ..Put(..#RUN, "dct-a", 1, "o-applied-d1", "applied")
    Do ..Put(..#RUN, "dct-b", 2, "o-applied-d2", "applied")
    Do ..Put(..#RUN, "dct-c", 2, "o-failed", "failed")
    Do ..Put(..#RUN, "dct-d", 3, "o-pending", "pending")
    Do ..Put(..#RUN, "dct-e", 3, "o-applied-d3", "applied")
    Do ..Put(..#OTHERRUN, "dct-f", 1, "o-other-run", "applied")
    Do $$$AssertStatusOK(##class(OcuRush.Store.Decision).Chosen(..#RUN, 3, .tChosen), "the options are read")
    Do $$$AssertEquals(tChosen.%Size(), 2, "two options were taken before day 3")
    Do $$$AssertTrue(tChosen.%IsDefined("o-applied-d1") && tChosen.%IsDefined("o-applied-d2"), "the applied decisions of days 1 and 2")
    Do $$$AssertStatusOK(##class(OcuRush.Store.Decision).Chosen(..#RUN, 4, .tChosen), "the options are read for day 4")
    Do $$$AssertEquals(tChosen.%Size(), 3, "an applied decision of day 3 counts on day 4")
    Do $$$AssertTrue(tChosen.%IsDefined("o-applied-d3"), "it is the one of day 3")
    Do $$$AssertStatusOK(##class(OcuRush.Store.Decision).Chosen(..#RUN, 1, .tChosen), "the options are read for day 1")
    Do $$$AssertEquals(tChosen.%Size(), 0, "nothing was chosen before the first day")
    Do $$$AssertStatusOK(##class(OcuRush.Store.Decision).Chosen(..#OTHERRUN + 100, 9, .tChosen), "the options of a run with no decision are read")
    Do $$$AssertEquals(tChosen.%Size(), 0, "a run with no decision took no option")
}

}
