/// Pins the advance's repair of an earlier choice's product status (AD-3, AD-1 (f), AD-13, AD-17; Story 2.6c) with real HTTP on an installed
/// instance whose active season is <b>fixture-3day</b>, sent with no credentials to the instance's web server, so that
/// <b>POST /day/advance</b> consumes <class>OcuRush.Engine.Turn</class>, <method>OcuRush.Engine.Advance.Repair</method>, the decision's
/// product status and the issue cache that <b>OcuRush Choice</b> wrote, and <method>OcuRush.Product.Analysis.ReportAction</method>, which has the
/// product close the issue. Each test stages a carried-out choice whose issue the product never closes (the choice's first try fails, the
/// test then applies it itself, and nothing reports the action status) and waits for the confirmation to record <b>actionError</b>
/// (<method>StageActionError</method>). Then: an advance repairs it, and a day-2 choice still awaiting the product does not hold up the
/// advance to day 3; an issue the product has closed behind the game's back (the test reports the action status itself), which the cache still
/// shows as triggered, is read from the product and only marked <b>repaired</b>, with no report (no wait of about 25 seconds); and a repair that
/// cannot finish (the test deletes the issue) is tried on two advances, each with one <b>repair-error</b> row, and then left alone; an issue the product holds in
/// <b>workflow action error</b> is not reported and not marked, and counts one try. The
/// repair reads the issue from the product and never decides by the cache. The product is read only through <method>OcuRush.Product.Dataset.ListRecords</method>. A wait is a loop of <b>Hang</b>; the route's timings come from
/// <method>OcuRush.Test.ApiCase.Send</method>. It resets and starts games, so it runs only on a throwaway stack.
Class OcuRush.Test.ChoiceRepaired Extends OcuRush.Test.ApiCase
{

/// The fixture's day-2 scene's option that writes the lot off.
Parameter WRITEOFF = "short-dated-write-off";

/// The option of the fixture's late-truck scene that waits for the truck, with no effect.
Parameter WAIT = "late-truck-wait";

/// Stages a carried-out day-1 choice in <b>actionError</b>: a new game and its first ready scene <var>sceneId</var> (its issue <var>issue</var>, the
/// game's run <var>run</var>) are chosen as the markdown with a ledger line staged under the uid of the choice's second line, so that the first try
/// fails and nothing is reported. Once the completion has answered, the test removes that line and carries the choice out itself with
/// <method>OcuRush.Engine.Choice.Apply</method>, which reports nothing, so the decision is <b>applied</b>, and within 28 seconds of the click the
/// confirmation records <b>actionError</b>, the cache and the product's list saying <b>workflow action triggered</b>. The day's humidity scene is chosen too (wait), so the day can advance.
Method StageActionError(Output run As %Integer, Output sceneId As %String, Output issue As %String)
{
    Set run = ##class(OcuRush.Engine.Reset).Run()
    Set sceneId = ..ReadyScene(.tState), issue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(sceneId).IssueId
    Do $$$AssertStatusOK(##class(OcuRush.Test.ChoiceConfirmed).StageApplyError(sceneId, tState.game.date), "a ledger line under the uid of the choice's second line is written")
    Do $$$AssertEquals(..Choose(sceneId, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, .tBody), 202, "the choice is accepted")
    Set tDamp = ..ChooseDamp()
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitCompleted(sceneId), "the product's completion has answered and the scene process has ended")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitCompleted(tDamp, 70), "and so have the completion and the scene process of the day's humidity scene")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("rushledgers", sceneId _ "-L2", {"run": (run)}), "the staged line is removed")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Apply(sceneId, run, "A", .tResult), "the choice is carried out by the test")
    Do $$$AssertEquals(tResult.%ToJSON(), "{""applied"":1,""refusal"":""""}", "it applies, and reports nothing")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitConfirmed(sceneId, 110), "within 28 seconds of the click the confirmation has ended")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status || '|' || ProductStatus FROM OcuRush_Store.Decision WHERE SceneId = ?", sceneId), "applied|actionError", "the decision is applied, and an action error")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).CachedStatus(issue), "workflow action triggered", "the cache row says workflow action triggered")
    Do $$$AssertEquals(##class(OcuRush.Test.SceneResponse).IssueStatus(issue), "workflow action triggered", "and so does the product's list")
}

/// A staged carried-out day-1 choice in <b>actionError</b> (<method>StageActionError</method>). <b>POST /day/advance</b> then answers 200 for day 2
/// within 2 seconds: the decision reads <b>repaired</b>, the cache <b>closed</b> and the product's list <b>closed</b>. Day 2's scene is chosen
/// (the write-off) and its late-truck scene's (wait) and read <b>applied</b>; the advance to day 3 is sent while the store still says <b>awaiting</b> for that decision, and
/// answers 200 within 2 seconds; once that choice's completion has answered, that decision becomes <b>confirmed</b>.
Method TestTheNextAdvanceRepairsAnActionErrorAndDoesNotWaitOnAnAwaitingChoice()
{
    Do ..StageActionError(.tRun, .tUid, .tIssue)
    Do $$$AssertEquals(..AdvanceDay(.tAdvance, .tMs), 200, "the advance is answered 200")
    Do $$$AssertEquals(tAdvance.game.day, 2, "for day 2")
    Do $$$AssertTrue(tMs < 2000, "within 2 seconds: " _ tMs _ " ms")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).Product(tUid), "repaired", "the decision reads repaired")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).CachedStatus(tIssue), "closed", "the cache row reads closed")
    Do $$$AssertEquals(##class(OcuRush.Test.SceneResponse).IssueStatus(tIssue), "closed", "and the product's list says the issue is closed")
    Do ..ReadUntilScenes(.tDay2)
    Do $$$AssertEquals(tDay2.game.phase, "scenes", "day 2's scene is ready")
    Set tSecond = "OCR-" _ tRun _ "-D2-expiry-1"
    Set tTruck = "OCR-" _ tRun _ "-D2-supplier-1"
    Do $$$AssertEquals(..Choose(tSecond, ..#WRITEOFF, .tChosen), 202, "day 2's scene is chosen")
    Do $$$AssertEquals(..Choose(tTruck, ..#WAIT, .tWaited), 202, "day 2's late-truck scene is chosen")
    Do $$$AssertTrue(..ReadUntilApplied(.tApplied), "and the state shows the first scene applied")
    For i = 1:1:200 {
        Do ..Get("/state", .tBoth)
        Set tAppliedCount = 0, tIter = tBoth.scenes.%GetIterator()
        While tIter.%GetNext(, .tScene) {
            If $IsObject(tScene.decision) && (tScene.decision.status = "applied") Set tAppliedCount = tAppliedCount + 1
        }
        If tAppliedCount = 2 Quit
        Hang 0.05
    }
    Do $$$AssertEquals(tAppliedCount, 2, "and both scenes of the day applied")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).Product(tSecond), "awaiting", "its decision still awaits the product")
    Do $$$AssertEquals(..AdvanceDay(.tNext, .tNextMs), 200, "the advance to day 3 is answered 200")
    Do $$$AssertEquals(tNext.game.day, 3, "for day 3")
    Do $$$AssertTrue(tNextMs < 2000, "within 2 seconds, with no wait on the awaiting choice: " _ tNextMs _ " ms")
    For i = 1:1:100 {
        If ##class(OcuRush.Test.Choice).Completions(tSecond) && ##class(OcuRush.Test.Choice).Completions(tTruck) && (##class(OcuRush.Product.Analysis).WaitingProcessCount() = 2) Quit
        Hang 0.2
    }
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).Completions(tSecond) _ "|" _ ##class(OcuRush.Test.Choice).Completions(tTruck), "1|1", "day 2's completions have answered")
    Do $$$AssertEquals(##class(OcuRush.Product.Analysis).WaitingProcessCount(), 2, "and only day 3's two scene processes wait: day 2's have ended: " _ ##class(OcuRush.Product.Analysis).WaitingProcessCount())
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitConfirmed(tSecond) && ##class(OcuRush.Test.Choice).WaitConfirmed(tTruck), "day 2's decisions are then confirmed by the product")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).Product(tSecond), "confirmed", "it reads confirmed")
}

/// A staged carried-out day-1 choice in <b>actionError</b> (<method>StageActionError</method>) whose issue the product then closes behind the
/// game's back (the test reports the action status OK itself), so that the cache row still says <b>workflow action triggered</b>. <b>POST /day/advance</b>
/// answers 200 for day 2 within 2 seconds, so no report was made (a report of a closed issue blocks about 25 seconds): the repair read the issue
/// from the product's list once (one read of it among the scene's calls), found it <b>closed</b> and only marked the decision. The decision reads
/// <b>repaired</b>, the cache row reads <b>closed</b> (the status the repair read), the product's list still says <b>closed</b> and the engine log holds no
/// row of the repair.
Method TestTheRepairReadsAClosedIssueAndMarksItWithoutAReport()
{
    Do ..StageActionError(.tRun, .tUid, .tIssue)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Analysis).ReportAction(tIssue, $$$OK), "the test has the product close the issue")
    Do $$$AssertEquals(##class(OcuRush.Test.SceneResponse).IssueStatus(tIssue), "closed", "the product's list says the issue is closed")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).CachedStatus(tIssue), "workflow action triggered", "while the cache row still says workflow action triggered")
    Set tSkip = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    Do $$$AssertEquals(..AdvanceDay(.tAdvance, .tMs), 200, "the advance is answered 200")
    Do $$$AssertEquals(tAdvance.game.day, 2, "for day 2")
    Do $$$AssertTrue(tMs < 2000, "within 2 seconds, so it reported nothing: " _ tMs _ " ms")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceConfirmed).Letters(##class(OcuRush.Test.ChoiceConfirmed).Sequence(tRun, tUid, tIssue, tSkip), "L"), 1, "the repair read the issue from the product's list once")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).Product(tUid), "repaired", "the decision reads repaired")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).CachedStatus(tIssue), "closed", "the cache row reads closed: the status the repair read")
    Do $$$AssertEquals(##class(OcuRush.Test.SceneResponse).IssueStatus(tIssue), "closed", "and the issue is still closed")
    Do $$$AssertEquals(..LogRows(##class(OcuRush.Engine.Advance).#REPAIRSOURCE).%Size(), 0, "the engine log holds no row of the repair")
}

/// A staged carried-out day-1 choice in <b>actionError</b> (<method>StageActionError</method>) whose issue the test then deletes from the product, with
/// the game put at the fixture's last day (3), so that each <b>POST /day/advance</b> repairs, and is then refused 409 <b>season-over</b>. The first
/// and the second advance each read the issue once (the scene's calls hold one more read each: it is gone) and write one <b>repair-error</b> row, "attempt
/// 1 of 2" and "attempt 2 of 2", with the run, the decision's day and the scene; the decision's <b>Repairs</b> is 2 after them. The third advance reads
/// nothing and writes nothing. The decision stays <b>applied</b> and <b>actionError</b>, no answer is an error of the repair, and the log holds no password.
Method TestARepairThatCannotFinishIsTriedTwiceAndThenLeftAlone()
{
    Do ..StageActionError(.tRun, .tUid, .tIssue)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("issues", tIssue, {"run": (tRun)}), "the test deletes the issue from the product")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Set tGame.Day = 3
    Do $$$AssertStatusOK(tGame.%Save(), "the game is put at the season's last day")
    Set tSkip = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size(), tReads = ""
    For i = 1:1:3 {
        Do $$$AssertEquals(..Post("/day/advance", .tAdvance, .tMs), 409, "advance " _ i _ " is answered 409")
        Do $$$AssertEquals($Select($IsObject(tAdvance) && $IsObject(tAdvance.%Get("error")): tAdvance.error.code, 1: ""), "season-over", "season-over: the repair's errors are not returned")
        Do $$$AssertTrue(tMs < 2000, "within 2 seconds: " _ tMs _ " ms")
        Set tReads = tReads _ $Select(tReads = "": "", 1: ",") _ ##class(OcuRush.Test.ChoiceConfirmed).Letters(##class(OcuRush.Test.ChoiceConfirmed).Sequence(tRun, tUid, tIssue, tSkip), "L")
    }
    Do $$$AssertEquals(tReads, "1,2,2", "the issue was read after the first and the second advance and not after the third")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Repairs FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), 2, "the decision counts two repairs")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status || '|' || ProductStatus FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), "applied|actionError", "and stays applied and an action error")
    Set tRows = ..LogRows(##class(OcuRush.Engine.Advance).#REPAIRSOURCE)
    Do $$$AssertEquals(tRows.%Size(), 2, "the engine log holds two rows of the repair: " _ ..RowCodes(tRows))
    If tRows.%Size() = 2 {
        For i = 0:1:1 {
            Set tRow = tRows.%Get(i)
            Do $$$AssertEquals(tRow.kind _ "|" _ tRow.code _ "|" _ tRow.run _ "|" _ tRow.day _ "|" _ tRow.subject, "failure|repair-error|" _ tRun _ "|1|" _ tUid, "row " _ (i + 1) _ " is a repair-error with the run, the decision's day and the scene")
            Do $$$AssertTrue(tRow.text [ ("attempt " _ (i + 1) _ " of 2"), "row " _ (i + 1) _ " says attempt " _ (i + 1) _ " of 2")
        }
    }
    Do ..AssertLogHoldsNoPassword()
}

/// A staged carried-out day-1 choice in <b>actionError</b> (<method>StageActionError</method>) whose issue the test then puts in <b>workflow action
/// error</b> (<method>OcuRush.Product.Analysis.ReportAction</method> with an error status, as the product itself would), a status the repair leaves as
/// it is (ledger DW-118; the failing report is pinned by <class>OcuRush.Test.AdvanceRepair</class>). <b>POST /day/advance</b> answers 200 for day 2
/// within 2 seconds, so no report was made, reads the issue once, and the decision stays <b>applied</b> and <b>actionError</b> with one repair
/// counted, one <b>repair-error</b> row of the run, the decision's day and the scene, and the cache and the product's list saying <b>workflow action
/// error</b>. The log holds no password.
Method TestAnIssueInWorkflowActionErrorIsLeftAsItIsByTheAdvance()
{
    Do ..StageActionError(.tRun, .tUid, .tIssue)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Analysis).ReportAction(tIssue, $$$ERROR($$$GeneralError, "Reported as an error by the test.")), "the action status is reported as an error")
    Do $$$AssertEquals(##class(OcuRush.Test.SceneResponse).IssueStatus(tIssue), "workflow action error", "the product's list says workflow action error")
    Set tSkip = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    Do $$$AssertEquals(..AdvanceDay(.tAdvance, .tMs), 200, "the advance is answered 200")
    Do $$$AssertEquals(tAdvance.game.day, 2, "for day 2")
    Do $$$AssertTrue(tMs < 2000, "within 2 seconds, so it reported nothing: " _ tMs _ " ms")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceConfirmed).Letters(##class(OcuRush.Test.ChoiceConfirmed).Sequence(tRun, tUid, tIssue, tSkip), "L"), 1, "the repair read the issue from the product's list once")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT Repairs || '|' || Status || '|' || ProductStatus FROM OcuRush_Store.Decision WHERE SceneId = ?", tUid), "1|applied|actionError", "one repair is counted and the decision stays applied and an action error")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).CachedStatus(tIssue), "workflow action error", "the cache row holds the status the repair read")
    Do $$$AssertEquals(##class(OcuRush.Test.SceneResponse).IssueStatus(tIssue), "workflow action error", "and the issue is still in workflow action error")
    Set tRows = ..LogRows(##class(OcuRush.Engine.Advance).#REPAIRSOURCE)
    Do $$$AssertEquals(tRows.%Size(), 1, "the engine log holds one row of the repair")
    If tRows.%Size() = 1 {
        Set tRow = tRows.%Get(0)
        Do $$$AssertEquals(tRow.kind _ "|" _ tRow.code _ "|" _ tRow.run _ "|" _ tRow.day _ "|" _ tRow.subject, "failure|repair-error|" _ tRun _ "|1|" _ tUid, "it is a repair-error with the run, the decision's day and the scene")
    }
    Do ..AssertLogHoldsNoPassword()
}

}
