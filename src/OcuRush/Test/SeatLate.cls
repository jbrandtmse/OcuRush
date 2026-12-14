/// Pins that no issue analysis arrives late from the game that ended (DW-163, AD-5, AD-10) over real HTTP as the unprivileged web user: a new game 1 second after an advance leaves the product
/// with no analysis and no option, and the starting fingerprint, 15 seconds later; and an analysis that is still <b>created</b> when the reset runs, because the product's analysis queue
/// polls only every 30 seconds, is gone after the reset, which took at least <parameter>SETTLEMIN</parameter> and at most the gate's limit plus <parameter>OcuRush.Engine.Reset.ANALYSISWAIT</parameter> seconds (DW-169), and none arrives within 15 seconds of the queue polling every second again. The case holds the seat of the visitor
/// <b>A</b>, whose <b>POST /game</b> is the reset. A reset whose wait for the product's analyses runs out writes one <b>settle-wait-expired</b> row to the engine log, one that
/// the analysis settles partway through writes none, and an analysis started after the reset's first deletion is gone when it ends (DW-178).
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
    Set tRows = ..LogRows("OcuRush.Engine.Reset:SettleAnalyses", "settle-wait-expired")
    Do $$$AssertEquals(tRows.%Size(), 1, "the wait that ran out wrote one settle-wait-expired row: " _ ..RowCodes(tRows))
    If tRows.%Size() = 1 {
        Set tRow = tRows.%Get(0)
        Set tText = tRow.text
        Set tSeconds = $Piece($Piece(tText, "The reset waited ", 2), " s, its limit", 1)
        Set tLeft = $Piece($Piece(tText, "to settle, and ", 2), " were still", 1)
        Do $$$AssertEquals(tRow.kind _ "|" _ tRow.run _ "|" _ tRow.day _ "|" _ tRow.subject, "failure|" _ ##class(OcuRush.Engine.Reset).Run() _ "||", "the row is a failure of the new run, with no day and no subject")
        Set tSecondsRead = (tSeconds ? 1.N1"."1N), tLeftRead = (tLeft ? 1.N)
        Do $$$AssertTrue(tSecondsRead, "the row gives the seconds waited as a number with one decimal")
        Do $$$AssertTrue(tSecondsRead && (tSeconds >= ##class(OcuRush.Engine.Reset).#ANALYSISWAIT) && (tSeconds <= (tMaxMs / 1000)), "the row gives the seconds waited, from the limit to the limit plus the gate's reset limit: " _ $Select(tSecondsRead: tSeconds, 1: "not a number"))
        Do $$$AssertTrue(tLeftRead && (tLeft >= 1), "the row gives the number of analyses still unfinished: " _ $Select(tLeftRead: tLeft, 1: "not a number"))
        Set tWanted = "The reset waited " _ tSeconds _ " s, its limit, for the product's issue analyses to settle, and " _ tLeft _ " were still queued or running. It went on and deleted the game's analyses without them."
        Do $$$AssertTrue(tText = tWanted, "the row's text is the sentence built from those seconds and that count")
    }
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), .tChanges), "the queue polls every second again")
    Hang ..#WAIT
    Set tLeft = ..Leftovers()
    Do $$$AssertEquals(tLeft, "", "after " _ ..#WAIT _ " seconds the product holds nothing of the old game: " _ tLeft)
}

/// With the analysis queue polling every 30 seconds, the play-through's reset (<method>OcuRush.Engine.PlayThrough.Reset</method>, which runs <method>OcuRush.Engine.Turn.NewGame</method> in this process)
/// waits for the analysis the product holds: it reports that wait as <b>settleSeconds</b>, at least <parameter>SETTLEMIN</parameter>, and leaves it out of <b>resetSeconds</b>, which stays below the wait and within the gate's reset limit (AD-17).
Method TestThePlayThroughsResetLeavesOutTheSettleWait()
{
    Do ..HoldAnalysisQueue()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Turn).Advance(.tAdvance), "a day is advanced in this process")
    Hang 1
    Do $$$AssertTrue(##class(OcuRush.Product.Issues).UnsettledAnalysisCount() > 0, "an analysis is waiting in the product when the new game starts")
    Set tRecord = {"run": "", "resetSeconds": "", "settleSeconds": "", "differences": ""}
    Set tFault = ##class(OcuRush.Engine.PlayThrough).Reset(tRecord)
    Do $$$AssertEquals(tFault, "", "the play-through's new game finds the starting fingerprint")
    Do $$$AssertTrue(tRecord.settleSeconds >= ..#SETTLEMIN, "the wait for the product's analysis is reported: " _ tRecord.settleSeconds _ " s")
    Do $$$AssertTrue(tRecord.resetSeconds < tRecord.settleSeconds, "the reset's seconds leave it out: " _ tRecord.resetSeconds _ " s against " _ tRecord.settleSeconds _ " s")
    Set tLimit = ##class(OcuRush.Engine.PlayThrough).#RESETTARGET * ##class(OcuRush.Engine.PlayThrough).#LIMITFACTOR
    Do $$$AssertTrue(tRecord.resetSeconds <= tLimit, "and are within the gate's reset limit of " _ tLimit _ " s: " _ tRecord.resetSeconds _ " s")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), .tChanges), "the queue polls every second again")
}

/// Plays day 1 and waits until the product's analyses of the day have settled, then clears the work the scenes left and the game's analyses, so that the product holds no analysis.
Method PlayDayAndClearAnalyses()
{
    Do ..AdvanceDay(.tAdvance)
    Do $$$AssertTrue(..AnalysesStarted(), "within 10 s the product holds none of the day's analyses queued or running")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Analysis).ClearSceneWork(), "the work the scenes left is cleared")
    Do $$$AssertStatusOK(##class(OcuRush.Test.ResetLateDouble).DeleteAnalyses(), "the game's analyses are deleted")
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).AnalysisCount(), 0, "the product holds no analysis")
}

/// An analysis the product settles about a second into the reset's wait (a process that does not exist) ends the wait early: the new game answers within the wait plus the
/// timing gate's limit, writes no <b>settle-wait-expired</b> row, and leaves no analysis and the starting fingerprint. The seconds the reset took are in the assertion's words.
Method TestASettleWaitThatEndsPartwayIsNotLogged()
{
    Do ..PlayDayAndClearAnalyses()
    Do $$$AssertStatusOK(##class(OcuRush.Test.ResetLateDouble).StartOnAGameIssue({"run": (##class(OcuRush.Engine.Reset).Run())}, .tHttp), "an analysis with a process that does not exist is started on a game issue")
    Do $$$AssertEquals(tHttp, 201, "the product accepts it")
    Do $$$AssertTrue(##class(OcuRush.Product.Issues).UnsettledAnalysisCount() > 0, "the product holds it unfinished when the new game starts")
    Set tStart = $ZHorolog
    Set tSC = ##class(OcuRush.Engine.Reset).NewGame()
    Set tSeconds = $ZHorolog - tStart
    Do $$$AssertStatusOK(tSC, "the new game starts")
    Set tMax = ##class(OcuRush.Engine.Reset).#ANALYSISWAIT + (##class(OcuRush.Engine.PlayThrough).#RESETTARGET * ##class(OcuRush.Engine.PlayThrough).#LIMITFACTOR)
    Do $$$AssertTrue(tSeconds <= tMax, "the reset took at most the wait plus the gate's limit, " _ tMax _ " s: " _ $FNumber(tSeconds, "", 2) _ " s")
    Set tRows = ..LogRows("OcuRush.Engine.Reset:SettleAnalyses", "settle-wait-expired")
    Do $$$AssertEquals(tRows.%Size(), 0, "the wait ended with the analysis, so no settle-wait-expired row was written: " _ ..RowCodes(tRows))
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).AnalysisCount(), 0, "the reset left no analysis")
    Do $$$AssertEquals(..Leftovers(), "", "the world reads the starting fingerprint and the product holds no analysis and no option")
}

/// The partway wait, shown however long the reset's earlier steps take: <class>OcuRush.Test.ResetSettleDouble</class> starts the analysis right before the engine's wait, so the product holds
/// it unfinished when the wait begins, and the wait ends early, before <parameter>OcuRush.Engine.Reset.ANALYSISWAIT</parameter> seconds, because the analysis settled (none is unfinished when it ends),
/// not because its limit ran out. No <b>settle-wait-expired</b> row is written, no analysis is left and the world reads the starting fingerprint.
Method TestAWaitThatEndsPartwayRanItsLoopUntilTheAnalysisSettled()
{
    Do ..PlayDayAndClearAnalyses()
    Do ##class(OcuRush.Test.ResetSettleDouble).Clear()
    Set tSC = ##class(OcuRush.Test.ResetSettleDouble).NewGame()
    Set tStarted = ##class(OcuRush.Test.ResetSettleDouble).Started()
    Set tBefore = ##class(OcuRush.Test.ResetSettleDouble).Before()
    Set tAfter = ##class(OcuRush.Test.ResetSettleDouble).After()
    Set tWait = ##class(OcuRush.Test.ResetSettleDouble).Seconds()
    Do ##class(OcuRush.Test.ResetSettleDouble).Clear()
    Do $$$AssertStatusOK(tSC, "the new game starts")
    Do $$$AssertEquals(tStarted, 201, "the analysis with a process that does not exist was started on a game issue and accepted by the product")
    Do $$$AssertTrue(tBefore > 0, "the product held it unfinished when the engine's wait began: " _ tBefore)
    Do $$$AssertEquals(tAfter, 0, "none was unfinished when the engine's wait ended, so the wait ran until the analysis settled: " _ tAfter)
    Do $$$AssertTrue((tWait >= 0) && (tWait < ##class(OcuRush.Engine.Reset).#ANALYSISWAIT), "the engine's wait ended early, before its limit of " _ ##class(OcuRush.Engine.Reset).#ANALYSISWAIT _ " s: " _ $FNumber(tWait, "", 2) _ " s")
    Set tRows = ..LogRows("OcuRush.Engine.Reset:SettleAnalyses", "settle-wait-expired")
    Do $$$AssertEquals(tRows.%Size(), 0, "the wait ended with the analysis, so no settle-wait-expired row was written: " _ ..RowCodes(tRows))
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).AnalysisCount(), 0, "the reset left no analysis")
    Do $$$AssertEquals(..Leftovers(), "", "the world reads the starting fingerprint and the product holds no analysis and no option")
}

/// A reset while the product holds no analysis waits for nothing and writes no <b>settle-wait-expired</b> row; it leaves no analysis and the starting fingerprint.
Method TestAQuietResetWritesNoSettleRow()
{
    Do ..PlayDayAndClearAnalyses()
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).UnsettledAnalysisCount(), 0, "the product holds no analysis queued or running when the new game starts")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).NewGame(), "the new game starts")
    Set tRows = ..LogRows("OcuRush.Engine.Reset:SettleAnalyses", "settle-wait-expired")
    Do $$$AssertEquals(tRows.%Size(), 0, "a reset with nothing to wait for wrote no settle-wait-expired row: " _ ..RowCodes(tRows))
    Do $$$AssertEquals(..Leftovers(), "", "the world reads the starting fingerprint and the product holds no analysis and no option")
}

/// An analysis started after the reset's first deletion of the game's analyses and before it deletes the game's issues
/// (<class>OcuRush.Test.ResetLateDouble</class>) is gone when the reset ends: the second deletion takes it, and the world reads the starting fingerprint.
Method TestALateAnalysisIsDeletedByTheSecondDeletion()
{
    Do ..PlayDayAndClearAnalyses()
    Do ##class(OcuRush.Test.ResetLateDouble).Clear()
    Set tSC = ##class(OcuRush.Test.ResetLateDouble).Reset()
    Set tStarted = ##class(OcuRush.Test.ResetLateDouble).Started()
    Do ##class(OcuRush.Test.ResetLateDouble).Clear()
    Do $$$AssertStatusOK(tSC, "the reset succeeds")
    Do $$$AssertEquals(tStarted, 201, "the late analysis was started on a game issue and accepted by the product")
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).AnalysisCount(), 0, "the reset left no analysis")
    Do $$$AssertEquals(..Leftovers(), "", "the world reads the starting fingerprint and the product holds no analysis and no option")
}

}
