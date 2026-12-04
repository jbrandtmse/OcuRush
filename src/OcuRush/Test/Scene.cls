/// Pins the scene process and what it leaves (AD-2, AD-5, AD-8, AD-16, AD-17) on an installed instance whose active season is
/// <b>fixture-3day</b> and whose starting snapshot matches it, through the product itself: an advance raises the day's issue, the
/// product runs <b>OcuRush Scene</b> on it, and the scene appears in the issue's analysis (the content's texts filled from the product,
/// options A to C), in one workflow task of the role <b>OcuRush Workflow</b> and in one waiting process, and in the store as a view;
/// settling makes it <b>ready</b> within 2 seconds of the advance; the view holds a figure with its source for each slot and the call
/// log holds the scene's calls; a reset clears the process, the task and the options, and a reset right after an advance leaves no analysis
/// behind, so that a later game's analysis reaches the workflow; and a request for a scene whose row is gone, of another run or of a
/// game that is being reset writes nothing. It writes issues, analyses, tasks and processes and resets, so it runs only on a
/// throwaway stack. After each test the production is put back as the list gives it, then the base class resets the game.
Class OcuRush.Test.Scene Extends OcuRush.Test.GameCase
{

/// The class under test.
Parameter STEP = "OcuRush.Engine.Advance";

/// The status number of a message header that was processed to its end (the product's <b>Completed</b>).
Parameter COMPLETED = 9;

/// The seconds, from the elapsed-time counter, for the waits of this class (call timing).
ClassMethod Seconds() As %Numeric
{
    Return $ZHorolog
}

/// Puts the production back as the list gives it for the active season (a test may leave the poll interval of the analysis queue or the
/// scene item changed), then the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    Set tSC = ##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), .tChanges)
    Return $$$ADDSC(tSC, ##super(testname))
}

/// The scene row of the event <var>uid</var>, or "" when there is none.
ClassMethod SceneOf(uid As %String) As OcuRush.Store.Scene
{
    Return ##class(OcuRush.Store.Scene).SceneIdIdxOpen(uid)
}

/// The number in the first column of the first row of <var>sql</var> with the arguments <var>args</var>; -1 when it fails.
ClassMethod Number(sql As %String, args...) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, sql, args...)
    If (tRS.%SQLCODE < 0) || 'tRS.%Next() Return -1
    Return +tRS.%GetData(1)
}

/// Settles the game every 0.1 second until every scene of day <var>day</var> of the current run is <b>ready</b> or <var>limit</var>
/// seconds have passed since <var>start</var> (a reading of <method>Seconds</method>); returns the seconds since <var>start</var> at that
/// point. At least one scene must exist.
Method SettleUntilReady(start As %Numeric, limit As %Numeric, day As %Integer = 1) As %Numeric
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    For {
        Set tScenes = 0, tReady = 0, tIds = ##class(OcuRush.Store.Scene).ForDay(tRun, day).%GetIterator()
        While tIds.%GetNext(, .tId) {
            Set tScenes = tScenes + 1
            If ##class(OcuRush.Store.Scene).%OpenId(tId).Status = "ready" Set tReady = tReady + 1
        }
        If ((tScenes > 0) && (tReady = tScenes)) || (..Seconds() - start >= limit) Quit
        Hang 0.1
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Settle(), "settling succeeds")
    }
    Return ..Seconds() - start
}

/// Makes the product's analysis queue poll every 30 seconds in the running production and returns when the queue's host runs a job
/// that started after the change (at most 10 seconds), so that an analysis raised from then on stays <b>created</b> for the
/// test's duration. <method>OnAfterOneTest</method> puts the interval back.
Method HoldAnalysisQueue()
{
    Set tBefore = ##class(OcuRush.Product.Production).HostJobs("Queue Issue Analysis")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftQueueAnalysisInterval(1), "the analysis queue is made to poll every 30 seconds")
    Set tStart = ..Seconds()
    For {
        Set tJobs = ##class(OcuRush.Product.Production).HostJobs("Queue Issue Analysis")
        If (tJobs '= "") && (tJobs '= tBefore) Quit
        If ..Seconds() - tStart > 10 Quit
        Hang 0.1
    }
    Do $$$AssertTrue((tJobs '= "") && (tJobs '= tBefore), "the queue's host runs a new job: " _ tBefore _ " -> " _ tJobs)
}

/// The status of the latest analysis of the issue of the scene <var>uid</var>, as the product reports it ("" when it cannot be read).
Method AnalysisStatus(uid As %String) As %String
{
    Set tScene = ..SceneOf(uid)
    If '$IsObject(tScene) Return ""
    If $$$ISERR(##class(OcuRush.Product.Dataset).GetRecord("issues", tScene.IssueId, .tIssue)) Return ""
    Set tAnalysis = tIssue.latestAnalysis
    Return $Select($IsObject(tAnalysis): tAnalysis.status, 1: "")
}

/// Waits 2.5 seconds, longer than two polls of the analysis queue at its shipped 1 second, then checks that the analysis of the scene
/// <var>uid</var> is still <b>created</b>: nothing took it up, so the hold of <method>HoldAnalysisQueue</method> works. <var>label</var>
/// starts the assertion's description.
Method AssertHeld(uid As %String, label As %String)
{
    Hang 2.5
    Do $$$AssertEquals(..AnalysisStatus(uid), "created", label _ ": the analysis is still created after 2.5 s")
}

/// Advances day 1 with the engine's own class, then settles until its scene is ready (at most 6 seconds); returns the scene's id.
Method ReadyDayOne() As %String
{
    Set tUid = "OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-D1-expiry-1"
    Set tStart = ..Seconds()
    Do $$$AssertStatusOK($ClassMethod(..#STEP, "Advance"), "day 1 advances")
    Do ..SettleUntilReady(tStart, 6)
    Do $$$AssertEquals(..SceneOf(tUid).Status, "ready", "the scene of day 1 is ready")
    Return tUid
}

/// The content scene <var>id</var> of the active season.
ClassMethod Content(id As %String) As OcuRush.Content.Scene
{
    $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
    For i = 1:1:tSeason.sceneObjects.Count() {
        If tSeason.sceneObjects.GetAt(i).id = id Return tSeason.sceneObjects.GetAt(i)
    }
    Return ""
}

/// The unit cost of the part <var>item</var> as the test reads it from the product's purchase order lines: the total value over the
/// total quantity of the lines whose quantity is above 0.
ClassMethod UnitValue(item As %String, units As %Integer) As %Numeric
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("purchaseorderlines", .tLines, 1000, , {"productId": (item)}))
    Set tQuantity = 0, tValue = 0, tIter = tLines.%GetIterator()
    While tIter.%GetNext(, .tLine) {
        If +tLine.quantity > 0 Set tQuantity = tQuantity + tLine.quantity, tValue = tValue + tLine.value
    }
    Return $Number(units * tValue / tQuantity, 2)
}

/// Day 1 of a new game: the product runs <b>OcuRush Scene</b> on the day's issue, and the scene is in the issue's analysis (the
/// situation, stakes and recommendation of <b>expiry-whole-lot</b> filled from the product, options A, B and C with the content's labels and
/// outcomes, the supporting data), in one workflow task of the role <b>OcuRush Workflow</b> with the actions A,B,C, and in one waiting process
/// that keeps the issue, the scene and the run; once settled the issue is at the workflow and the scene is ready.
Method TestTheSceneProcessWritesTheSceneAndWaits()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyDayOne()
    Set tScene = ..SceneOf(tUid)
    If '$IsObject(tScene) Return
    Do $$$AssertEquals(tScene.ContentId, "expiry-whole-lot", "the scene is the content scene the row names")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("rushevents", tUid, .tEvent), "the event row is read")
    Set tPayload = {}.%FromJSON(tEvent.payload)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("productinventories", tPayload.lot, .tLot), "the lead lot is read")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("products", tPayload.item, .tProduct), "the lead part is read")
    Set tContent = ..Content("expiry-whole-lot")
    Set tSituation = "1,804 units of " _ tProduct.name _ " in lot " _ tLot.uid _ " must ship by January 3, 2027."
    Set tStakes = "That is $" _ $FNumber(..UnitValue(tPayload.item, tLot.quantity), ",", 2) _ " at cost if it ages out on the shelf."
    Do $$$AssertEquals(tProduct.name _ "|" _ tLot.quantity _ "|" _ $Extract(tLot.expirationDate, 1, 10), "Roasted Cinnamon Almonds (8 oz)|1804|2027-01-03", "day 1's lead lot is the one the content scene is about")
    Set tView = {}.%FromJSON(tScene.View)
    Do $$$AssertEquals(tView.situation, tSituation, "the view's situation is the content's, filled from the product")
    Do $$$AssertEquals(tView.stakes, tStakes, "the view's stakes are the content's, filled from the product")
    Set tSC = ##class(OcuRush.Product.Dataset).GetRecord("issues", tScene.IssueId, .tIssue)
    Do $$$AssertStatusOK(tSC, "the issue is read once the scene is ready")
    If $$$ISERR(tSC) Return
    Do $$$AssertEquals(tIssue.status _ "|" _ tIssue.latestAnalysis.status, "workflow|workflow", "the issue and its analysis are at the workflow")
    Set tAnalysis = tIssue.latestAnalysis
    Do $$$AssertEquals(tAnalysis.rootCauseAnalysis, tSituation, "the analysis holds the situation")
    Do $$$AssertEquals(tAnalysis.impactAnalysis, tStakes, "and the stakes")
    Do $$$AssertEquals(tAnalysis.recommendation, tContent.recommendation, "and the recommendation")
    Do $$$AssertEquals(tAnalysis.processName, "OcuRush Scene", "the analysis names the scene process")
    Set tSupporting = {"sceneId": (tUid), "run": (tRun), "art": "short-dated-shelf", "mood": "urgent"}
    Do $$$AssertEquals(tAnalysis.supportingData, tSupporting.%ToJSON(), "its supporting data names the scene, the run, the art and the mood")
    Set tHeld = $Select($IsObject(tAnalysis.%Get("scenarios")): tAnalysis.scenarios.%Size(), 1: 0)
    Do $$$AssertEquals(tHeld, tContent.options.Count(), "the analysis holds one option for each option of the content")
    For i = 1:1:$Select(tHeld = tContent.options.Count(): tHeld, 1: 0) {
        Set tOption = tAnalysis.scenarios.%Get(i - 1), tWanted = tContent.options.GetAt(i)
        Do $$$AssertEquals(tOption.optionNumber _ "|" _ tOption.optionName _ "|" _ tOption.description _ "|" _ tOption.feasibility _ "|" _ tOption.recommended, $Char(64 + i) _ "|" _ tWanted.label _ "|" _ tWanted.outcome _ "|1|0", "option " _ $Char(64 + i) _ " holds the content's label and outcome, feasible and not recommended")
    }
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).OptionCount(), 3, "the product holds the three options")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT %RoleName, %Actions, %Subject, %Message FROM EnsLib_Workflow.TaskResponse WHERE %RoleName = 'OcuRush Workflow'")
    Do $$$AssertTrue(tRS.%Next(), "the product holds a workflow task")
    Do $$$AssertEquals(tRS.%GetData(1) _ "|" _ tRS.%GetData(2) _ "|" _ tRS.%GetData(3) _ "|" _ tRS.%GetData(4), "OcuRush Workflow|A,B,C|" _ tUid _ "|" _ tSituation, "it is for the role OcuRush Workflow, offers A,B,C and names the scene")
    Do $$$AssertNotTrue(tRS.%Next(), "and it holds only one")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT %ConfigName, IssueUid, SceneId, Run FROM OcuRush_Production.SceneProcess WHERE %IsCompleted = 0")
    Do $$$AssertTrue(tRS.%Next(), "one process waits")
    Do $$$AssertEquals(tRS.%GetData(1) _ "|" _ tRS.%GetData(2) _ "|" _ tRS.%GetData(3) _ "|" _ tRS.%GetData(4), "OcuRush Scene|" _ tScene.IssueId _ "|" _ tUid _ "|" _ tRun, "it is OcuRush Scene and keeps the issue, the scene and the run")
    Do $$$AssertNotTrue(tRS.%Next(), "and it is the only one")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tFingerprint), "the fingerprint is read")
    Do $$$AssertEquals(tFingerprint.tasks _ "|" _ tFingerprint.processes _ "|" _ tFingerprint.analyses, "1|1|1", "it counts the task, the process and the analysis")
}

/// Every scene of day 1 is ready at most 2 seconds after the advance started, settling every 0.1 second (AD-17, a warm instance: a first
/// game, with its scene waited for, warms the instance before the timed one).
Method TestEverySceneIsReadyWithinTwoSeconds()
{
    Do ..ReadyDayOne()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the warming game is reset")
    Set tUid = "OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-D1-expiry-1"
    Set tStart = ..Seconds()
    Do $$$AssertStatusOK($ClassMethod(..#STEP, "Advance"), "day 1 advances")
    Set tSeconds = ..SettleUntilReady(tStart, 6)
    Do $$$AssertEquals(..SceneOf(tUid).Status, "ready", "the scene is ready")
    Do $$$AssertTrue(tSeconds <= 2, "it was ready " _ $Number(tSeconds, 2) _ " s after the advance started, at most 2 s")
}

/// The view the scene process kept holds a figure for each slot of the expiry kind, with its value, text and source: a record's method, path and
/// field, or a game rule's words and paths. Day 1's figures are the product's (1,804 units from the lot's quantity, the part's name,
/// the lot's expiry date) and the game rules' (20 days left, the dollar value, the game date), every slot in the texts has a figure, and
/// the call log holds the scene's calls with the run, the day and the event uid.
Method TestTheViewHoldsEveryFigureWithItsSource()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyDayOne()
    Set tScene = ..SceneOf(tUid)
    If '$IsObject(tScene) Return
    Set tView = {}.%FromJSON(tScene.View)
    Set tLotPath = "/api/SC/scdata/v1/productinventories/"
    Kill tBy
    Set tIter = tView.figures.%GetIterator()
    While tIter.%GetNext(, .tFigure) {
        Set tBy(tFigure.slot) = tFigure
        Set tCount(tFigure.slot) = $Get(tCount(tFigure.slot)) + 1
    }
    Set tSlots = ##class(OcuRush.Content.Vocabulary).Slots("expiry").%GetIterator()
    While tSlots.%GetNext(, .tSlot) {
        Do $$$AssertEquals($Get(tCount(tSlot)), 1, "the slot " _ tSlot _ " has one figure")
        If '$Data(tBy(tSlot)) Continue
        Set tFigure = tBy(tSlot), tSource = tFigure.source
        Do $$$AssertTrue((tFigure.value '= "") && (tFigure.text '= ""), "the figure of " _ tSlot _ " has a value and a text")
        If tSource.%IsDefined("rule") {
            Do $$$AssertTrue((tSource.rule '= "") && (tSource.%GetTypeOf("from") = "array"), "the figure of " _ tSlot _ " names its game rule and the paths it reads")
        } Else {
            Do $$$AssertEquals(tSource.method _ "|" _ ($Extract(tSource.path, 1, 17)) _ "|" _ (tSource.field '= ""), "GET|/api/SC/scdata/v1|1", "the figure of " _ tSlot _ " names the documented call and the field it reads")
        }
    }
    Do $$$AssertEquals(tBy("item").value _ "|" _ tBy("item").source.path _ "|" _ tBy("item").source.field, "Roasted Cinnamon Almonds (8 oz)|/api/SC/scdata/v1/products/PART010|name", "the item is the part's name from the product")
    Do $$$AssertEquals(tBy("units").value _ "|" _ tBy("units").text _ "|" _ tBy("units").source.path _ "|" _ tBy("units").source.field, "1804|1,804|" _ tLotPath _ tBy("lot").value _ "|quantity", "the units are the lot's quantity from the product")
    Do $$$AssertEquals(tBy("expiresOn").value _ "|" _ tBy("expiresOn").text _ "|" _ tBy("expiresOn").source.field, "2027-01-03|January 3, 2027|expirationDate", "the expiry date is the lot's, in date form")
    Do $$$AssertEquals(tBy("daysLeft").value _ "|" _ tBy("daysLeft").text, "20|20", "20 days are left (DW-50)")
    Do $$$AssertTrue(tBy("daysLeft").source.%IsDefined("rule"), "and that is a game rule")
    Do $$$AssertEquals(tBy("date").value _ "|" _ tBy("date").text _ "|" _ tBy("date").source.rule, "2026-12-14|December 14, 2026|the game date", "the date is the game date")
    Do $$$AssertEquals(tBy("value").value, ..UnitValue("PART010", 1804), "the value is the units times the unit cost of the part's purchase order lines")
    Do $$$AssertEquals(tBy("value").text, "$" _ $FNumber(tBy("value").value, ",", 2), "in dollar form")
    Do $$$AssertEquals(tBy("value").source.from.%Size(), 2, "the value's rule reads the lot and the purchase order lines")
    Set tContent = ..Content(tScene.ContentId), tTexts = tContent.situation _ tContent.stakes _ tContent.recommendation
    For i = 1:1:tContent.options.Count() {
        Set tTexts = tTexts _ tContent.options.GetAt(i).label _ tContent.options.GetAt(i).outcome
    }
    Set tMatcher = ##class(%Regex.Matcher).%New("\{([A-Za-z][A-Za-z0-9]*)\}", tTexts)
    Set tUsed = 0
    While tMatcher.Locate() {
        Set tUsed = tUsed + 1
        Do $$$AssertTrue($Data(tBy(tMatcher.Group(1))), "the slot " _ tMatcher.Group(1) _ " in the texts has a figure")
    }
    Do $$$AssertTrue(tUsed > 3, "the texts use slots: " _ tUsed)
    For tPath = "/api/SC/scdata/v1/rushevents/" _ tUid, "/api/SC/scdata/v1/products/PART010", tLotPath _ tBy("lot").value, "/api/SC/scdata/v1/purchaseorderlines?" {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Run = ? AND Day = 1 AND EventUid = ? AND Method = 'GET' AND Path %STARTSWITH ?", tRun, tUid, tPath)
        Do tRS.%Next()
        Do $$$AssertEquals(tRS.%GetData(1), 1, "the call log holds one call of " _ tPath _ " with the run, the day and the event uid")
    }
}

/// A scene that is ready, then a reset: the waiting process, the workflow task, the options and the analysis are gone and the
/// fingerprint, with its task and process counts, is the starting one, in at most a second; a second scene, then a new game, does the
/// same and starts the next run.
Method TestAResetClearsTheScenesWorkAndOptions()
{
    Do ..ReadyDayOne()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tBefore), "the fingerprint is read")
    Do $$$AssertEquals(tBefore.tasks _ "|" _ tBefore.processes _ "|" _ tBefore.analyses _ "|" _ ##class(OcuRush.Product.Issues).OptionCount(), "1|1|1|3", "a task, a process, an analysis and three options exist")
    Set tSeconds = ..Timed(.tSC)
    Do $$$AssertStatusOK(tSC, "the reset succeeds")
    Do $$$AssertTrue(tSeconds <= 1, "the reset takes at most 1 s: " _ tSeconds)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tAfter), "the fingerprint is read again")
    Do $$$AssertEquals(tAfter.tasks _ "|" _ tAfter.processes _ "|" _ tAfter.analyses _ "|" _ ##class(OcuRush.Product.Issues).OptionCount(), "0|0|0|0", "no task, process, analysis or option is left")
    Do $$$AssertEquals(tAfter.%ToJSON(), ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON(), "the fingerprint is the starting one")
    Do ..ReadyDayOne()
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).NewGame(.tNext), "a new game starts")
    Do $$$AssertEquals(tNext, tRun + 1, "with the next run")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tAfter), "the fingerprint is read after the new game")
    Do $$$AssertEquals(tAfter.%ToJSON() _ "|" _ ##class(OcuRush.Product.Issues).OptionCount(), ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON() _ "|0", "the fingerprint is the starting one and no option is left")
    Do $$$AssertEquals(..Unclean(), "", "the start is clean")
}

/// DW-73: with the product's analysis queue polling every 30 seconds, the analysis an advance starts is still <b>created</b> when a new game
/// starts, and the new game deletes it; with the interval back at 1 second the next game's analysis reaches the workflow within 3 seconds.
Method TestAResetRightAfterAnAdvanceLeavesNoOrphan()
{
    Do ..HoldAnalysisQueue()
    Do $$$AssertStatusOK($ClassMethod(..#STEP, "Advance"), "day 1 advances")
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).AnalysisCount(), 1, "the product holds the analysis the advance started")
    Do ..AssertHeld("OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-D1-expiry-1", "the advance's analysis")
    Do $$$AssertEquals(##class(OcuRush.Product.Analysis).TaskCount(), 0, "and no process has run on it")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).NewGame(), "a new game starts")
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).AnalysisCount(), 0, "no analysis is left")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tFingerprint), "the fingerprint is read")
    Do $$$AssertEquals(tFingerprint.%ToJSON(), ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON(), "the fingerprint is the starting one")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), .tChanges), "the production is put back")
    Do $$$AssertTrue(tChanges.%ToJSON() [ "Queue Issue Analysis Adapter CallInterval 30 -> 1", "the interval is back at 1 second: " _ tChanges.%ToJSON())
    Set tUid = "OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-D1-expiry-1"
    Set tStart = ..Seconds()
    Do $$$AssertStatusOK($ClassMethod(..#STEP, "Advance"), "day 1 of the next game advances")
    Set tSeconds = ..SettleUntilReady(tStart, 3)
    Do $$$AssertEquals(..SceneOf(tUid).Status, "ready", "the next game's scene is ready within 3 s: " _ $Number(tSeconds, 2))
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).AnalysisCount(), 1, "and it is the only analysis")
}

/// The advance's analysis held back (the analysis queue polls every 30 seconds), the scene is made stale, and the production is put back so that
/// the product runs <b>OcuRush Scene</b> on it. <var>mode</var> is <b>gone</b> (the scene row is deleted), <b>run</b> (the row belongs to
/// another run) or <b>resetting</b> (the game is being reset). Returns when the request completed, at most 12 seconds.
Method RunStale(mode As %String)
{
    Do ..HoldAnalysisQueue()
    Set tUid = "OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-D1-expiry-1"
    Do $$$AssertStatusOK($ClassMethod(..#STEP, "Advance"), mode _ ": day 1 advances")
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).AnalysisCount(), 1, mode _ ": the analysis waits")
    Do ..AssertHeld(tUid, mode)
    Set tBefore = ..Number("SELECT COUNT(*) FROM Ens.MessageHeader WHERE TargetConfigName = 'OcuRush Scene' AND Status = " _ ..#COMPLETED)
    If mode = "gone" {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.Scene WHERE SceneId = ?", tUid)
        Do $$$AssertTrue(tRS.%SQLCODE >= 0, mode _ ": the scene row is deleted")
    } ElseIf mode = "run" {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Run = Run + 1 WHERE SceneId = ?", tUid)
        Do $$$AssertTrue(tRS.%SQLCODE >= 0, mode _ ": the scene row is of another run")
    } Else {
        Set tGame = ##class(OcuRush.Store.Game).Current()
        Set tGame.Status = "resetting"
        Do $$$AssertStatusOK(tGame.%Save(), mode _ ": the game is being reset")
    }
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), .tChanges), mode _ ": the production is put back")
    Set tStart = ..Seconds()
    For {
        If ..Number("SELECT COUNT(*) FROM Ens.MessageHeader WHERE TargetConfigName = 'OcuRush Scene' AND Status = " _ ..#COMPLETED) > tBefore Quit
        If ..Seconds() - tStart > 12 Quit
        Hang 0.1
    }
    Do $$$AssertTrue(..Number("SELECT COUNT(*) FROM Ens.MessageHeader WHERE TargetConfigName = 'OcuRush Scene' AND Status = " _ ..#COMPLETED) > tBefore, mode _ ": the product ran the scene process on the analysis and it ended")
}

/// A request for a scene whose row is gone, of another run, or of a game that is being reset ends at once: the store keeps no view, the
/// analysis holds no option, no task is sent and no process waits.
Method TestAStaleOrResettingRequestWritesNothing()
{
    For tMode = "gone", "run", "resetting" {
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), tMode _ ": the game starts from the snapshot")
        Do ..RunStale(tMode)
        Do $$$AssertEquals(##class(OcuRush.Product.Analysis).TaskCount() _ "|" _ ##class(OcuRush.Product.Analysis).WaitingProcessCount() _ "|" _ ##class(OcuRush.Product.Issues).OptionCount(), "0|0|0", tMode _ ": no task was sent, no process waits and no option was written")
        Do $$$AssertEquals(..Number("SELECT COUNT(*) FROM OcuRush_Store.Scene WHERE ""View"" IS NOT NULL AND ""View"" <> ''"), 0, tMode _ ": the store keeps no view")
        Do $$$AssertEquals(##class(OcuRush.Product.Issues).AnalysisCount(), 1, tMode _ ": the analysis is still the one the advance started")
        If tMode = "resetting" Do $$$AssertTrue(##class(OcuRush.Engine.Reset).InProgress(), tMode _ ": the request did not touch the game")
    }
}

}
