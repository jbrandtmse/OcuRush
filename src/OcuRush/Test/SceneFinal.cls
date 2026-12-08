/// Pins that a scene the product never raises, does not take up, or no longer holds, and a scene whose choice cannot be carried out twice, each reach
/// <b>failed</b> and do not block the day (AD-16, AD-3, AD-2; Story 3.0b), with real HTTP on an installed instance whose active season is
/// <b>fixture-3day</b>, sent with no credentials to the instance's web server, so that the routes consume <class>OcuRush.Engine.Turn</class>,
/// <class>OcuRush.Engine.Advance</class>, <class>OcuRush.Engine.Choice</class>, the scene process and the product. The tests show:
/// <ul><li>a day whose issue the product never raises (the KPI's condition matches no event): the advance answers 200, the scene stays
/// <b>raising</b> and the next advance is refused <b>day-in-play</b> until 10 seconds after the day began, when <b>GET /state</b> shows the scene
/// <b>failed</b> with its plain message and the next advance answers 200 at day 2;</li>
/// <li>a scene whose issue stays <b>open</b>, which <b>GET /state</b> fails after 10 seconds;</li>
/// <li>a <b>ready</b> scene whose issue the product no longer holds, which the advance fails;</li>
/// <li>a scene whose choice cannot be carried out twice, which fails with its decision after the second choice, so that the advance answers 200;</li>
/// <li>a new game while a scene is <b>raising</b>, and after each of the failures above, which leaves the starting fingerprint.</li></ul>
/// Each test reads its engine log rows and shows that none holds the service password. Three tests make the expiry KPI match no event
/// (<method>MatchNoEvent</method>); <method>OnBeforeOneTest</method> and <method>OnAfterOneTest</method> put every KPI definition back before and
/// after any test. It resets and starts games, so it runs only on a throwaway stack.
Class OcuRush.Test.SceneFinal Extends OcuRush.Test.ApiCase
{

/// The KPI condition that matches no event of a game.
Parameter NOCONDITION = "[Kind].[H1].[Kind].&[none]";

/// The condition that matches no humidity reading: no reading peaks at 0.
Parameter NOREADING = "[PeakHumidity].&[0]";

/// The seconds that a wait for a scene to fail is allowed after the scene time (the engine's own 10 seconds) has begun.
Parameter WAITSECONDS = 15;

/// Puts every definition of <class>OcuRush.Install.KpiDefinitions</class> back as the list gives it, so that a test starts from them also after
/// a run that stopped before <method>OnAfterOneTest</method>, then the base class's start.
Method OnBeforeOneTest(testname As %String) As %Status
{
    Set tSC = ..RestoreKpis()
    Return $$$ADDSC(tSC, ##super(testname))
}

/// Puts every definition of <class>OcuRush.Install.KpiDefinitions</class> back as the list gives it, then the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    Set tSC = ..RestoreKpis()
    Return $$$ADDSC(tSC, ##super(testname))
}

/// Makes each definition of <class>OcuRush.Install.KpiDefinitions</class> exist as the list gives it
/// (<method>OcuRush.Product.Issues.EnsureKpiDefinition</method>); <var>changes</var> returns each answer, <b>updated</b>, <b>unchanged</b> or <b>created</b>,
/// joined by commas. Returns the first error.
Method RestoreKpis(Output changes As %String) As %Status
{
    Set changes = "", tSC = $$$OK
    Try {
        $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
        Set tIter = ##class(OcuRush.Install.KpiDefinitions).List().kpis.%GetIterator()
        While tIter.%GetNext(, .tEntry) {
            Set tOne = ##class(OcuRush.Product.Issues).EnsureKpiDefinition(##class(OcuRush.Install.KpiDefinitions).ForKind(tEntry.kind, tSeason.rules), .tChange)
            Set changes = changes _ $Select(changes = "": "", 1: ",") _ tChange
            If $$$ISOK(tSC) Set tSC = tOne
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

/// Puts the KPI definitions back (<method>RestoreKpis</method>) and asserts that each answered <b>updated</b> or <b>unchanged</b>.
Method AssertKpisRestored()
{
    Set tSC = ..RestoreKpis(.tChanges)
    Do $$$AssertStatusOK(tSC, "the KPI definitions are put back")
    Set tOk = 1
    For i = 1:1:$Length(tChanges, ",") {
        If ($Piece(tChanges, ",", i) '= "updated") && ($Piece(tChanges, ",", i) '= "unchanged") Set tOk = 0
    }
    Do $$$AssertTrue(tOk && (tChanges '= ""), "each definition answered updated or unchanged: " _ tChanges)
}

/// A day whose issues the product never raises: the expiry and humidity KPIs' conditions are made ones that match nothing, so that the product's calls answer OK and
/// raise nothing. <b>POST /day/advance</b> answers 200 for day 1, and the state shows the scene <b>raising</b> in the phase <b>dayStart</b>; another
/// advance answers 409 <b>day-in-play</b>. Within 10 seconds of the day's start plus a margin (read every 0.5 second) the state shows the scene
/// <b>failed</b> with the plain message <parameter>OcuRush.Engine.Advance.NOISSUETEXT</parameter> in the phase <b>outcome</b>, and the engine log holds
/// one <b>scene-not-raised</b> row of the scene. With the KPI put back the next advance answers 200 for day 2. No route answers 500.
Method TestADayWhoseIssueTheProductNeverRaisesGoesOn()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = "OCR-" _ tRun _ "-D1-expiry-1"
    Do ..MatchNoEvent()
    Do $$$AssertEquals(..AdvanceDay(.tAdvance), 200, "the advance answers 200")
    Do $$$AssertEquals(tAdvance.game.day, 1, "for day 1")
    Do ..Read(.tState)
    Do $$$AssertEquals(tState.game.phase _ "|" _ tState.scenes.%Size() _ "|" _ tState.scenes.%Get(0).status _ "|" _ tState.scenes.%Get(1).status, "dayStart|2|raising|raising", "the state shows both scenes raising, in the phase dayStart")
    Set tStatus = ..Post("/day/advance", .tBody)
    Do $$$AssertEquals(tStatus _ "|" _ tBody.error.code, "409|day-in-play", "another advance is refused day-in-play")
    Set tFailed = ..WaitForStatus("failed", .tState, .tAnswered)
    Do $$$AssertTrue(tAnswered, "every read of the state was answered, not a 500")
    Do $$$AssertTrue(tFailed, "the scene failed within " _ ..#WAITSECONDS _ " seconds")
    If tFailed {
        Set tScene = tState.scenes.%Get(0)
        Do $$$AssertEquals(tScene.status _ "|" _ tScene.message _ "|" _ tState.game.phase, "failed|" _ ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#NOISSUETEXT) _ "|outcome", "the scene is failed with the plain message, in the phase outcome")
    }
    Set tRows = ..LogRows(##class(OcuRush.Engine.Advance).#SETTLESOURCE, "scene-not-raised")
    Do $$$AssertEquals(tRows.%Size(), 2, "the engine log holds one scene-not-raised row for each of the day's two scenes")
    If tRows.%Size() = 2 {
        Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).run _ "|" _ tRows.%Get(0).day _ "|" _ tRows.%Get(1).kind _ "|" _ tRows.%Get(1).run _ "|" _ tRows.%Get(1).day, "failure|" _ tRun _ "|1|failure|" _ tRun _ "|1", "each is a failure of a scene, with the run and the day")
        Do $$$AssertEquals(##class(OcuRush.Test.Scene).Sorted(tRows.%Get(0).subject, tRows.%Get(1).subject), ##class(OcuRush.Test.Scene).Sorted(tUid, $Replace(tUid, "-expiry-", "-humidity-")), "one of the expiry scene and one of the humidity scene")
    }
    Do ..AssertKpisRestored()
    Do $$$AssertEquals(..AdvanceDay(.tNext), 200, "the next advance answers 200")
    Do $$$AssertEquals(tNext.game.day, 2, "for day 2")
    Do ..AssertLogHoldsNoPassword()
}

/// A <b>ready</b> scene with no choice, whose issue is deleted from the product: <b>POST /day/advance</b> answers 200 for day 2, the day-1 scene is
/// <b>failed</b> with <parameter>OcuRush.Engine.Advance.GONETEXT</parameter>, and the engine log holds one <b>scene-issue-gone</b> row of it. The state of
/// day 2 fits the shape file.
Method TestAnAdvanceFailsAReadySceneWhoseIssueIsGone()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = ..ReadyScene(.tState)
    Set tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId
    Do ..FailDamp(tUid)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("issues", tIssue), "the scene's issue is deleted")
    Do ..Read(.tMid)
    Do $$$AssertEquals(tMid.scenes.%Get(0).status, "ready", "a read of the state leaves the scene ready: only an advance fails it")
    Do $$$AssertEquals(..AdvanceDay(.tAdvance), 200, "the advance answers 200")
    Do $$$AssertEquals(tAdvance.game.day, 2, "for day 2")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status || '|' || Message FROM OcuRush_Store.Scene WHERE SceneId = ?", tUid), "failed|" _ ##class(OcuRush.Engine.Advance).#GONETEXT, "the day-1 scene is failed with the plain message")
    Set tRows = ..LogRows(##class(OcuRush.Engine.Advance).#SETTLESOURCE, "scene-issue-gone")
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one scene-issue-gone row")
    If tRows.%Size() = 1 Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).run _ "|" _ tRows.%Get(0).day _ "|" _ tRows.%Get(0).subject, "failure|" _ tRun _ "|1|" _ tUid, "it is a failure of the scene, with the run and the day")
    Do ..Read(.tDay2)
    Do ..AssertFits(tDay2)
    Do $$$AssertEquals(tDay2.game.day, 2, "the state is of day 2")
    Do ..AssertKpisRestored()
    Do ..AssertLogHoldsNoPassword()
}

/// A scene whose choice cannot be carried out (a ledger line under the uid of the choice's first line is written first): the first choice is
/// accepted (202), its decision reads <b>failed</b> within 17 seconds, and the engine log holds one <b>error</b> row of <b>Apply</b>; the scene stays
/// <b>ready</b>. The second choice (202) leads, within 15 seconds, to the scene <b>failed</b> with
/// <parameter>OcuRush.Engine.Choice.NOTCARRIEDTEXT</parameter> and its decision <b>failed</b>, one <b>scene-not-carried-out</b> row, and
/// <b>POST /day/advance</b> answers 200 for day 2.
Method TestASceneWhoseChoiceCannotBeCarriedOutTwiceGoesOn()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tOption = ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN
    Set tUid = ..ReadyScene(.tState)
    Do ..FailDamp(tUid)
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).InsertLedger(tUid _ "-L1", tRun, 1, tState.game.date, tUid, tOption, "sell-lot", "stock", -1, "", "{}"), "a ledger line under the uid of the choice's first line is written")
    Do $$$AssertEquals(..Choose(tUid, tOption, .tBody), 202, "the first choice is accepted")
    Do $$$AssertTrue(..ReadUntilApplied(.tFirst, , "failed", , 34, 0.5), "its decision reads failed within 17 seconds")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status || '|' || ApplyErrors FROM OcuRush_Store.Scene WHERE SceneId = ?", tUid), "ready|1", "the scene is still ready, with one error counted")
    Set tErrors = ..LogRows("OcuRush.Engine.Choice:Apply", "error")
    Do $$$AssertEquals(tErrors.%Size(), 1, "the engine log holds one error row of Apply: " _ tErrors.%Size())
    Do $$$AssertEquals(..Choose(tUid, tOption, .tAgain), 202, "the second choice is accepted")
    Set tDone = ..WaitForStatus("failed", .tState, .tAnswered)
    Do $$$AssertTrue(tAnswered, "every read of the state was answered, not a 500")
    Do $$$AssertTrue(tDone, "the scene reads failed within " _ ..#WAITSECONDS _ " seconds of the second choice")
    If tDone {
        Set tScene = tState.scenes.%Get(0)
        Do $$$AssertEquals(tScene.status _ "|" _ tScene.message _ "|" _ tScene.decision.status, "failed|" _ ##class(OcuRush.Engine.Choice).#NOTCARRIEDTEXT _ "|failed", "the scene is failed with the plain message, and so is its decision")
    }
    Set tRows = ..LogRows("OcuRush.Engine.Choice:Apply", "scene-not-carried-out")
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one scene-not-carried-out row")
    If tRows.%Size() = 1 Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).run _ "|" _ tRows.%Get(0).day _ "|" _ tRows.%Get(0).subject, "failure|" _ tRun _ "|1|" _ tUid, "it is a failure of the scene, with the run and the day")
    Do $$$AssertEquals(..AdvanceDay(.tAdvance), 200, "the advance answers 200")
    Do $$$AssertEquals(tAdvance.game.day, 2, "for day 2")
    Do ..AssertKpisRestored()
    Do ..AssertLogHoldsNoPassword()
}

/// Makes the expiry KPI's condition one that matches no event (<parameter>NOCONDITION</parameter>) and the humidity KPI's one that matches no reading
/// (<parameter>NOREADING</parameter>), so that the product's calls answer OK and raise nothing; asserts that the product answered <b>updated</b> each time.
/// <method>OnAfterOneTest</method> puts the definitions back.
Method MatchNoEvent()
{
    For tKind = "expiry", "humidity" {
        Set tDefinition = {}.%FromJSON(##class(OcuRush.Install.KpiDefinitions).ForKind(tKind).%ToJSON())
        Do tDefinition.deepseeKpiSpec.%Set("kpiConditions", [($Select(tKind = "humidity": ..#NOREADING, 1: ..#NOCONDITION))])
        Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).EnsureKpiDefinition(tDefinition, .tChange), "the " _ tKind _ " KPI is made to match nothing")
        Do $$$AssertEquals(tChange, "updated", "the product updated the " _ tKind _ " definition")
    }
}

/// Reads <b>GET /state</b> every 0.5 second, at most <parameter>WAITSECONDS</parameter> seconds, until the first scene's status is <var>status</var>;
/// <var>body</var> returns the last answer and <var>answered</var> is 0 when a read was not answered 200. Returns 1 when the status was read.
Method WaitForStatus(status As %String, Output body, Output answered As %Boolean) As %Boolean
{
    Set answered = 1
    For i = 1:1:(..#WAITSECONDS * 2) {
        Hang 0.5
        Set tCode = ..Get("/state", .body)
        If tCode '= 200 {
            Set answered = 0
            Return 0
        }
        If $IsObject(body.scenes) && (body.scenes.%Size() > 0) && (body.scenes.%Get(0).status = status) Return 1
    }
    Return 0
}

/// A new game (<b>POST /game</b>) is answered 200 and leaves the starting fingerprint (<method>OcuRush.Test.GameCase.Unclean</method> is "": no
/// scene, decision or cache row, no option, no issue or analysis, the game at day 0 and <b>ready</b>) within 10 seconds, and 2 seconds later too; the
/// state is at day 0 with no scene, and the store holds no row of the scene <var>uid</var> of the run the new game ended.
Method AssertNewGameIsClean(uid As %String)
{
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200")
    Set tUnclean = "not read"
    For i = 1:1:20 {
        Set tUnclean = ..Unclean()
        If tUnclean = "" Quit
        Hang 0.5
    }
    Do $$$AssertEquals(tUnclean, "", "the start is the starting fingerprint: " _ tUnclean)
    Do ..Read(.tState)
    Do $$$AssertEquals(tState.game.day _ "|" _ tState.scenes.%Size(), "0|0", "the state is at day 0 with no scene")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Scene WHERE SceneId = ?", uid), 0, "no row of the old scene remains")
    Hang 2
    Do $$$AssertEquals(..Unclean(), "", "and the start is still clean 2 seconds later")
}

/// A new game while a scene is <b>raising</b> (the product never raises its issue): the new game is answered 200 and leaves the starting fingerprint.
/// With the KPI put back, the next advance answers 200 for day 1.
Method TestANewGameWhileASceneIsRaisingLeavesTheStartingFingerprint()
{
    Set tUid = "OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-D1-expiry-1"
    Do ..MatchNoEvent()
    Do $$$AssertEquals(..AdvanceDay(.tAdvance), 200, "the advance answers 200")
    Do ..Read(.tState)
    Do $$$AssertEquals(tState.game.phase _ "|" _ tState.scenes.%Get(0).status, "dayStart|raising", "the scene is raising")
    Do ..AssertNewGameIsClean(tUid)
    Do ..AssertKpisRestored()
    Do $$$AssertEquals(..AdvanceDay(.tNext), 200, "the next advance answers 200")
    Do $$$AssertEquals(tNext.game.day, 1, "for day 1")
    Do ..AssertLogHoldsNoPassword()
}

/// A new game after a scene failed as <b>scene-not-raised</b> (the product never raised its issue): the new game leaves the starting fingerprint.
Method TestANewGameAfterASceneWasNotRaisedLeavesTheStartingFingerprint()
{
    Set tUid = "OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-D1-expiry-1"
    Do ..MatchNoEvent()
    Do $$$AssertEquals(..AdvanceDay(.tAdvance), 200, "the advance answers 200")
    Set tFailed = ..WaitForStatus("failed", .tState, .tAnswered)
    Do $$$AssertTrue(tAnswered, "every read of the state was answered, not a 500")
    Do $$$AssertTrue(tFailed, "the scene failed within " _ ..#WAITSECONDS _ " seconds")
    Do $$$AssertEquals(tState.scenes.%Get(0).message, ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#NOISSUETEXT), "with the plain message")
    Do ..AssertNewGameIsClean(tUid)
    Do ..AssertKpisRestored()
    Do ..AssertLogHoldsNoPassword()
}

/// A new game after an advance failed a <b>ready</b> scene whose issue was gone (<b>scene-issue-gone</b>): the new game leaves the starting fingerprint.
Method TestANewGameAfterASceneIssueWasGoneLeavesTheStartingFingerprint()
{
    Set tUid = ..ReadyScene(.tState)
    Do ..FailDamp(tUid)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("issues", ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tUid).IssueId), "the scene's issue is deleted")
    Do $$$AssertEquals(..AdvanceDay(.tAdvance), 200, "the advance answers 200")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status || '|' || Message FROM OcuRush_Store.Scene WHERE SceneId = ?", tUid), "failed|" _ ##class(OcuRush.Engine.Advance).#GONETEXT, "the day-1 scene is failed with the plain message")
    Do ..AssertNewGameIsClean(tUid)
    Do ..AssertLogHoldsNoPassword()
}

/// A new game after a scene and its decision failed as <b>scene-not-carried-out</b> (two choices whose <b>Apply</b> errors): the new game leaves the
/// starting fingerprint, with no decision row.
Method TestANewGameAfterAChoiceCouldNotBeCarriedOutTwiceLeavesTheStartingFingerprint()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tOption = ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN
    Set tUid = ..ReadyScene(.tState)
    Do ..FailDamp(tUid)
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).InsertLedger(tUid _ "-L1", tRun, 1, tState.game.date, tUid, tOption, "sell-lot", "stock", -1, "", "{}"), "a ledger line under the uid of the choice's first line is written")
    Do $$$AssertEquals(..Choose(tUid, tOption, .tBody), 202, "the first choice is accepted")
    Do $$$AssertTrue(..ReadUntilApplied(.tFirst, , "failed", , 34, 0.5), "its decision reads failed within 17 seconds")
    Do $$$AssertEquals(..Choose(tUid, tOption, .tAgain), 202, "the second choice is accepted")
    Set tFailed = ..WaitForStatus("failed", .tNow, .tAnswered)
    Do $$$AssertTrue(tAnswered, "every read of the state was answered, not a 500")
    Do $$$AssertTrue(tFailed, "the scene failed within " _ ..#WAITSECONDS _ " seconds")
    Do $$$AssertEquals(tNow.scenes.%Get(0).message _ "|" _ tNow.scenes.%Get(0).decision.status, ##class(OcuRush.Engine.Choice).#NOTCARRIEDTEXT _ "|failed", "the scene and its decision are failed")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), 1, "the store holds the failed decision")
    Do ..AssertNewGameIsClean(tUid)
    Do ..AssertLogHoldsNoPassword()
}

/// A scene whose issue stays <b>open</b> (the scene item is disabled, so the issue does not reach the workflow): 10 seconds after phase 2 the state shows
/// the scene <b>failed</b> with <parameter>OcuRush.Engine.Advance.FAILEDTEXT</parameter>, the engine log holds one <b>scene-not-taken-up</b> row with the
/// run, day 1 and the scene, and the next advance answers 200 for day 2.
Method TestASceneWhoseIssueIsNotTakenUpGoesOn()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = "OCR-" _ tRun _ "-D1-expiry-1"
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftSceneItem("", "", 0, 1), "the scene item is disabled in the running production")
    Do $$$AssertEquals(..AdvanceDay(.tAdvance), 200, "the advance answers 200")
    Set tFailed = ..WaitForStatus("failed", .tState, .tAnswered)
    Do $$$AssertTrue(tAnswered, "every read of the state was answered, not a 500")
    Do $$$AssertTrue(tFailed, "the scene failed within " _ ..#WAITSECONDS _ " seconds")
    Do $$$AssertEquals(tState.scenes.%Get(0).message _ "|" _ tState.scenes.%Get(1).message _ "|" _ tState.game.phase, ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#FAILEDTEXT) _ "|" _ ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#FAILEDTEXT) _ "|outcome", "with the plain message on both scenes, in the phase outcome")
    Set tRows = ..LogRows(##class(OcuRush.Engine.Advance).#SETTLESOURCE, "scene-not-taken-up")
    Do $$$AssertEquals(tRows.%Size(), 2, "the engine log holds one scene-not-taken-up row for each of the day's two scenes")
    If tRows.%Size() = 2 {
        Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).run _ "|" _ tRows.%Get(0).day _ "|" _ tRows.%Get(1).kind _ "|" _ tRows.%Get(1).run _ "|" _ tRows.%Get(1).day, "failure|" _ tRun _ "|1|failure|" _ tRun _ "|1", "each is a failure of a scene, with the run and the day")
        Do $$$AssertEquals(##class(OcuRush.Test.Scene).Sorted(tRows.%Get(0).subject, tRows.%Get(1).subject), ##class(OcuRush.Test.Scene).Sorted(tUid, $Replace(tUid, "-expiry-", "-humidity-")), "one of the expiry scene and one of the humidity scene")
    }
    Do $$$AssertEquals(..AdvanceDay(.tNext), 200, "the next advance answers 200")
    Do $$$AssertEquals(tNext.game.day, 2, "for day 2")
    Do ..AssertLogHoldsNoPassword()
}

}
