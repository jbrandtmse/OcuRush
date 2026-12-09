/// Pins that no issue analysis arrives late from the game that ended (DW-163, AD-5, AD-10) over real HTTP as the unprivileged web user: a new game 1 second after an advance leaves the product
/// with no analysis and no option, and the starting fingerprint, 15 seconds later; and an analysis that is still <b>created</b> when the reset runs, because the product's analysis queue
/// polls only every 30 seconds, is gone after the reset, which took at least <parameter>SETTLEMIN</parameter> and at most the gate's limit plus <parameter>OcuRush.Engine.Reset.ANALYSISWAIT</parameter> seconds (DW-169), and none arrives within 15 seconds of the queue polling every second again. The case holds the seat of the visitor
/// <b>A</b>, whose <b>POST /game</b> is the reset.
Class OcuRush.Test.SeatLate Extends OcuRush.Test.ApiCase
{

/// The seconds a late analysis is given to arrive.
Parameter WAIT = 15;

/// The fewest seconds a reset takes while the product holds an analysis it does not start: the reset waits for it, at most <parameter>OcuRush.Engine.Reset.ANALYSISWAIT</parameter> seconds, and on top of that
/// stays within the timing gate's limit, so the most it takes is the limit plus <parameter>OcuRush.Engine.Reset.ANALYSISWAIT</parameter>.
Parameter SETTLEMIN = 2.5;

/// Makes the product's analysis queue poll every 30 seconds in the running production and returns when its host runs a job that started after the change (at most 10 seconds), so that an
/// analysis raised from then on stays <b>created</b>. <method>OnAfterOneTest</method> of the base class puts the interval back.
Method HoldAnalysisQueue()
{
    Set tBefore = ##class(OcuRush.Product.Production).HostJobs("Queue Issue Analysis")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftQueueAnalysisInterval(1), "the analysis queue is made to poll every 30 seconds")
    For i = 1:1:100 {
        Set tJobs = ##class(OcuRush.Product.Production).HostJobs("Queue Issue Analysis")
        If (tJobs '= "") && (tJobs '= tBefore) Quit
        Hang 0.1
    }
    Do $$$AssertTrue((tJobs '= "") && (tJobs '= tBefore), "the queue's host runs a new job")
}

/// The analyses and options the product holds and what the fingerprint differs by, as one word list, "" when the product holds none and the world reads the starting fingerprint.
Method Leftovers() As %String
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tNow), "the fingerprint is read")
    Set tText = ##class(OcuRush.Engine.Snapshot).Differences(tNow, ##class(OcuRush.Engine.Snapshot).Starting())
    If ##class(OcuRush.Product.Issues).AnalysisCount() Set tText = tText _ " analyses " _ ##class(OcuRush.Product.Issues).AnalysisCount()
    If ##class(OcuRush.Product.Issues).OptionCount() Set tText = tText _ " options " _ ##class(OcuRush.Product.Issues).OptionCount()
    Return $ZStrip(tText, "<>W")
}

/// A new game 1 second after an advance (the product is still starting the day's analyses) is answered 200, and 15 seconds later the product holds no analysis and no option and the
/// world reads the starting fingerprint.
Method TestANewGameASecondAfterAnAdvanceLeavesNoLateAnalysis()
{
    Do ..AdvanceDay(.tAdvance)
    Hang 1
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game a second after the advance is answered 200")
    Hang ..#WAIT
    Set tLeft = ..Leftovers()
    Do $$$AssertEquals(tLeft, "", "after " _ ..#WAIT _ " seconds the product holds nothing of the old game: " _ tLeft)
}

/// With the analysis queue polling every 30 seconds, the day's analyses are still <b>created</b> when a new game is made. The reset waits for them (at least <parameter>SETTLEMIN</parameter> seconds, at most the gate's limit plus the wait for the product), deletes them, and when the queue polls every
/// second again, none arrives within 15 seconds: the product holds no analysis and no option, and the world reads the starting fingerprint.
Method TestAnAnalysisLeftCreatedAcrossAResetIsGone()
{
    Do ..HoldAnalysisQueue()
    Do ..AdvanceDay(.tAdvance)
    Hang 1
    Do $$$AssertTrue(##class(OcuRush.Product.Issues).UnsettledAnalysisCount() > 0, "an analysis is waiting in the product when the new game starts")
    Do $$$AssertEquals(..AnalysesStarted(3), 0, "the wait for the product's analyses gives up while the product holds one")
    Do $$$AssertEquals(..Post("/game", .tNew, .tMs, , 60), 200, "a new game is answered 200")
    Do $$$AssertTrue(tMs >= (..#SETTLEMIN * 1000), "the reset waited for the analysis the product holds: " _ tMs _ " ms")
    Set tMaxMs = ((##class(OcuRush.Engine.PlayThrough).#RESETTARGET * ##class(OcuRush.Engine.PlayThrough).#LIMITFACTOR) + ##class(OcuRush.Engine.Reset).#ANALYSISWAIT) * 1000
    Do $$$AssertTrue(tMs <= tMaxMs, "the reset took at most the gate's limit plus the wait for the product, " _ tMaxMs _ " ms: " _ tMs _ " ms")
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).AnalysisCount(), 0, "the reset left no analysis")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), .tChanges), "the queue polls every second again")
    Hang ..#WAIT
    Set tLeft = ..Leftovers()
    Do $$$AssertEquals(tLeft, "", "after " _ ..#WAIT _ " seconds the product holds nothing of the old game: " _ tLeft)
}

}
