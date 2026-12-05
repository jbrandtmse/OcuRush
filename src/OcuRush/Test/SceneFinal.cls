/// Pins that every scene reaches a final state and that no day blocks for good (AD-16, AD-3, AD-2; Story 3.0b) with real HTTP on an installed
/// instance whose active season is <b>fixture-3day</b>, sent with no credentials to the instance's web server, so that the routes consume
/// <class>OcuRush.Engine.Turn</class>, <class>OcuRush.Engine.Advance</class>, <class>OcuRush.Engine.Choice</class>, the scene process and the product.
/// The tests show a day whose issue the product never raises (the KPI's condition matches no event): the advance answers 200, the scene stays
/// <b>raising</b> and the next advance is refused <b>day-in-play</b> until 10 seconds after the day began, when <b>GET /state</b> shows the scene
/// <b>failed</b> with its plain message and the next advance answers 200 at day 2; a <b>ready</b> scene whose issue the product no longer holds, which the
/// advance fails; and a scene whose choice cannot be carried out twice, which fails with its decision after the second choice, so that the advance answers
/// 200. Each test reads its engine log rows and shows that none holds the service password. The first test changes the KPI definition of the product
/// and puts it back; <method>OnAfterOneTest</method> puts every definition back after any test. It resets and starts games, so it runs only on a throwaway stack.
Class OcuRush.Test.SceneFinal Extends OcuRush.Test.ApiCase
{

/// The KPI condition that matches no event of a game.
Parameter NOCONDITION = "[Kind].[H1].[Kind].&[none]";

/// The seconds that a wait for a scene to fail is allowed after the scene time (the engine's own 10 seconds) has begun.
Parameter WAITSECONDS = 15;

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
        Set tIter = ##class(OcuRush.Install.KpiDefinitions).List().kpis.%GetIterator()
        While tIter.%GetNext(, .tEntry) {
            Set tOne = ##class(OcuRush.Product.Issues).EnsureKpiDefinition(tEntry.definition, .tChange)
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

/// The engine log rows of the test whose source is <var>source</var> and whose code is <var>code</var>, as a dynamic array.
Method RowsOf(source As %String, code As %String) As %DynamicArray
{
    Set tRows = [], tIter = ..LogRows(source).%GetIterator()
    While tIter.%GetNext(, .tRow) {
        If tRow.code = code Do tRows.%Push(tRow)
    }
    Return tRows
}

/// A day whose issue the product never raises: the expiry KPI's condition is made one that matches no event, so that the product's call answers OK and
/// raises nothing. <b>POST /day/advance</b> answers 200 for day 1, and the state shows the scene <b>raising</b> in the phase <b>dayStart</b>; another
/// advance answers 409 <b>day-in-play</b>. Within 10 seconds of the day's start plus a margin (read every 0.5 second) the state shows the scene
/// <b>failed</b> with the plain message <parameter>OcuRush.Engine.Advance.NOISSUETEXT</parameter> in the phase <b>outcome</b>, and the engine log holds
/// one <b>scene-not-raised</b> row of the scene. With the KPI put back the next advance answers 200 for day 2. No route answers 500.
Method TestADayWhoseIssueTheProductNeverRaisesGoesOn()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = "OCR-" _ tRun _ "-D1-expiry-1"
    Set tDefinition = {}.%FromJSON(##class(OcuRush.Install.KpiDefinitions).ForKind("expiry").%ToJSON())
    Do tDefinition.deepseeKpiSpec.%Set("kpiConditions", [(..#NOCONDITION)])
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).EnsureKpiDefinition(tDefinition, .tChange), "the KPI is made to match no event")
    Do $$$AssertEquals(tChange, "updated", "the product updated the definition")
    Do $$$AssertEquals(..AdvanceDay(.tAdvance), 200, "the advance answers 200")
    Do $$$AssertEquals(tAdvance.game.day, 1, "for day 1")
    Do ..Read(.tState)
    Do $$$AssertEquals(tState.game.phase _ "|" _ tState.scenes.%Size() _ "|" _ tState.scenes.%Get(0).status, "dayStart|1|raising", "the state shows the scene raising, in the phase dayStart")
    Set tStatus = ..Post("/day/advance", .tBody)
    Do $$$AssertEquals(tStatus _ "|" _ tBody.error.code, "409|day-in-play", "another advance is refused day-in-play")
    Set tFailed = 0, tAnswered = 1
    For i = 1:1:(..#WAITSECONDS * 2) {
        Hang 0.5
        Set tStatus = ..Read(.tState)
        If tStatus '= 200 Set tAnswered = 0
        If (tStatus = 200) && $IsObject(tState.scenes) && (tState.scenes.%Size() > 0) && (tState.scenes.%Get(0).status '= "raising") Set tFailed = 1
        If tFailed Quit
    }
    Do $$$AssertTrue(tAnswered, "every read of the state was answered, not a 500")
    Do $$$AssertTrue(tFailed, "the scene left raising within " _ ..#WAITSECONDS _ " seconds")
    Set tScene = tState.scenes.%Get(0)
    Do $$$AssertEquals(tScene.status _ "|" _ tScene.message _ "|" _ tState.game.phase, "failed|" _ ##class(OcuRush.Engine.Advance).#NOISSUETEXT _ "|outcome", "the scene is failed with the plain message, in the phase outcome")
    Set tRows = ..RowsOf(##class(OcuRush.Engine.Advance).#SETTLESOURCE, "scene-not-raised")
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one scene-not-raised row")
    If tRows.%Size() = 1 Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).run _ "|" _ tRows.%Get(0).day _ "|" _ tRows.%Get(0).subject, "failure|" _ tRun _ "|1|" _ tUid, "it is a failure of the scene, with the run and the day")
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
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("issues", tIssue), "the scene's issue is deleted")
    Do ..Read(.tMid)
    Do $$$AssertEquals(tMid.scenes.%Get(0).status, "ready", "a read of the state leaves the scene ready: only an advance fails it")
    Do $$$AssertEquals(..AdvanceDay(.tAdvance), 200, "the advance answers 200")
    Do $$$AssertEquals(tAdvance.game.day, 2, "for day 2")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status || '|' || Message FROM OcuRush_Store.Scene WHERE SceneId = ?", tUid), "failed|" _ ##class(OcuRush.Engine.Advance).#GONETEXT, "the day-1 scene is failed with the plain message")
    Set tRows = ..RowsOf(##class(OcuRush.Engine.Advance).#SETTLESOURCE, "scene-issue-gone")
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
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).InsertLedger(tUid _ "-L1", tRun, 1, tState.game.date, tUid, tOption, "sell-lot", "stock", -1, "", "{}"), "a ledger line under the uid of the choice's first line is written")
    Do $$$AssertEquals(..Choose(tUid, tOption, .tBody), 202, "the first choice is accepted")
    Do $$$AssertTrue(..ReadUntilApplied(.tFirst, , "failed", , 34, 0.5), "its decision reads failed within 17 seconds")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status || '|' || ApplyErrors FROM OcuRush_Store.Scene WHERE SceneId = ?", tUid), "ready|1", "the scene is still ready, with one error counted")
    Set tErrors = ..RowsOf("OcuRush.Engine.Choice:Apply", "error")
    Do $$$AssertEquals(tErrors.%Size(), 1, "the engine log holds one error row of Apply: " _ tErrors.%Size())
    Do $$$AssertEquals(..Choose(tUid, tOption, .tAgain), 202, "the second choice is accepted")
    Set tDone = 0
    For i = 1:1:60 {
        Do ..Read(.tState)
        If $IsObject(tState.scenes) && (tState.scenes.%Size() > 0) && (tState.scenes.%Get(0).status = "failed") Set tDone = 1
        If tDone Quit
        Hang 0.25
    }
    Do $$$AssertTrue(tDone, "the scene reads failed within 15 seconds of the second choice")
    If tDone {
        Set tScene = tState.scenes.%Get(0)
        Do $$$AssertEquals(tScene.status _ "|" _ tScene.message _ "|" _ tScene.decision.status, "failed|" _ ##class(OcuRush.Engine.Choice).#NOTCARRIEDTEXT _ "|failed", "the scene is failed with the plain message, and so is its decision")
    }
    Set tRows = ..RowsOf("OcuRush.Engine.Choice:Apply", "scene-not-carried-out")
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one scene-not-carried-out row")
    If tRows.%Size() = 1 Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).run _ "|" _ tRows.%Get(0).day _ "|" _ tRows.%Get(0).subject, "failure|" _ tRun _ "|1|" _ tUid, "it is a failure of the scene, with the run and the day")
    Do $$$AssertEquals(..AdvanceDay(.tAdvance), 200, "the advance answers 200")
    Do $$$AssertEquals(tAdvance.game.day, 2, "for day 2")
    Do ..AssertKpisRestored()
    Do ..AssertLogHoldsNoPassword()
}

}
