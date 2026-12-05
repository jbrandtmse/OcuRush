/// Pins the advance's repair of an earlier choice's product status (AD-3, AD-1 (f), AD-13, AD-17; Story 2.6c) with real HTTP on an installed
/// instance whose active season is <b>fixture-3day</b>, sent with no credentials to the instance's web server, so that
/// <b>POST /day/advance</b> consumes <class>OcuRush.Engine.Turn</class>, <method>OcuRush.Engine.Advance.Repair</method>, the decision's
/// product status and the issue cache that <b>OcuRush Choice</b> wrote, and <method>OcuRush.Product.Analysis.ReportAction</method>, which has the
/// product close the issue. Each test stages a carried-out choice whose issue the product never closes (the choice's first try fails, the
/// test then applies it itself, and nothing reports the action status) and waits for the confirmation to record <b>actionError</b>
/// (<method>StageActionError</method>). Then: an advance repairs it, and a day-2 choice still awaiting the product does not hold up the
/// advance to day 3; a cache row that says <b>closed</b> is only marked <b>repaired</b>, with no product call, by an advance that is then
/// refused <b>season-over</b>; and a report the product refuses (the test closed the issue behind the game's back) leaves the
/// <b>actionError</b> and does not stop the advance. The product is read only through <method>OcuRush.Product.Dataset.ListRecords</method>, and
/// the test reports the action status itself in the last test. A wait is a loop of <b>Hang</b>; the route's timings come from
/// <method>OcuRush.Test.ApiCase.Send</method>. It resets and starts games, so it runs only on a throwaway stack.
Class OcuRush.Test.ChoiceRepaired Extends OcuRush.Test.ApiCase
{

/// The fixture's day-2 scene's option that writes the lot off.
Parameter WRITEOFF = "short-dated-write-off";

/// Stages a carried-out day-1 choice in <b>actionError</b>: a new game and its first ready scene <var>sceneId</var> (its issue <var>issue</var>, the
/// game's run <var>run</var>) are chosen as the markdown with a ledger line staged under the uid of the choice's second line, so that the first try
/// fails and nothing is reported. Once the completion has answered, the test removes that line and carries the choice out itself with
/// <method>OcuRush.Engine.Choice.Apply</method>, which reports nothing, so the decision is <b>applied</b>, and within 28 seconds of the click the
/// confirmation records <b>actionError</b>, the cache and the product's list saying <b>workflow action triggered</b>.
Method StageActionError(Output run As %Integer, Output sceneId As %String, Output issue As %String)
{
    Set run = ##class(OcuRush.Engine.Reset).Run()
    Set sceneId = ..ReadyScene(.tState), issue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(sceneId).IssueId
    Do $$$AssertStatusOK(##class(OcuRush.Test.ChoiceConfirmed).StageApplyError(sceneId, tState.game.date), "a ledger line under the uid of the choice's second line is written")
    Do $$$AssertEquals(..Choose(sceneId, ##class(OcuRush.Test.ChoiceApplied).#MARKDOWN, .tBody), 202, "the choice is accepted")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitCompleted(sceneId), "the product's completion has answered and the scene process has ended")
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
/// (the write-off) and read <b>applied</b>; the advance to day 3 is sent while the store still says <b>awaiting</b> for that decision, and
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
    Do $$$AssertEquals(..Choose(tSecond, ..#WRITEOFF, .tChosen), 202, "day 2's scene is chosen")
    Do $$$AssertTrue(..ReadUntilApplied(.tApplied), "and the state shows it applied")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).Product(tSecond), "awaiting", "its decision still awaits the product")
    Do $$$AssertEquals(..AdvanceDay(.tNext, .tNextMs), 200, "the advance to day 3 is answered 200")
    Do $$$AssertEquals(tNext.game.day, 3, "for day 3")
    Do $$$AssertTrue(tNextMs < 2000, "within 2 seconds, with no wait on the awaiting choice: " _ tNextMs _ " ms")
    For i = 1:1:40 {
        If ##class(OcuRush.Test.Choice).Completions(tSecond) && (##class(OcuRush.Product.Analysis).WaitingProcessCount() = 1) Quit
        Hang 0.2
    }
    Do $$$AssertEquals(##class(OcuRush.Test.Choice).Completions(tSecond), 1, "day 2's completion has answered")
    Do $$$AssertEquals(##class(OcuRush.Product.Analysis).WaitingProcessCount(), 1, "and only day 3's scene process waits: day 2's has ended")
    Do $$$AssertTrue(##class(OcuRush.Test.Choice).WaitConfirmed(tSecond), "day 2's decision is then confirmed by the product")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).Product(tSecond), "confirmed", "it reads confirmed")
}

/// A staged carried-out day-1 choice in <b>actionError</b> (<method>StageActionError</method>) whose cache row is then set to <b>closed</b>, as a
/// late report of the scene process leaves it, while the product's list still says <b>workflow action triggered</b>, so that a report, which
/// would close the issue, shows there. The game is then put at the fixture's last day (3), as <class>OcuRush.Test.Routes</class> does.
/// <b>POST /day/advance</b> answers 409 <b>season-over</b> within 2 seconds, and the repair has run before that refusal: the decision reads
/// <b>repaired</b>, the cache row stays <b>closed</b>, the product's list still says <b>workflow action triggered</b> and the scene's calls did
/// not grow, so the repair marked the decision with no call to the product.
Method TestTheRepairMarksADecisionWhoseCacheRowIsClosedWithoutCallingTheProduct()
{
    Do ..StageActionError(.tRun, .tUid, .tIssue)
    Do $$$AssertEquals(##class(OcuRush.Store.IssueCache).Note(tIssue, tRun, ##class(OcuRush.Store.IssueCache).#CLOSED), 1, "the cache row is set to closed")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).Product(tUid), "actionError", "the decision is still an action error")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Set tGame.Day = 3
    Do $$$AssertStatusOK(tGame.%Save(), "the game is put at the season's last day")
    Set tCalls = {}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size()
    Do $$$AssertEquals(..Post("/day/advance", .tAdvance, .tMs), 409, "the advance is answered 409")
    Do $$$AssertEquals($Select($IsObject(tAdvance) && $IsObject(tAdvance.%Get("error")): tAdvance.error.code, 1: ""), "season-over", "season-over: the season's last day has been played")
    Do $$$AssertTrue(tMs < 2000, "within 2 seconds: " _ tMs _ " ms")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).Product(tUid), "repaired", "the repair ran before the refusal: the decision reads repaired")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).CachedStatus(tIssue), "closed", "the cache row still reads closed")
    Do $$$AssertEquals(##class(OcuRush.Test.SceneResponse).IssueStatus(tIssue), "workflow action triggered", "the product's list still says workflow action triggered: nothing was reported")
    Do $$$AssertEquals({}.%FromJSON(..CallRows(tRun, 1, tUid)).%Size(), tCalls, "and the scene's calls did not grow: nothing was read for it")
}

/// A staged carried-out day-1 choice in <b>actionError</b> (<method>StageActionError</method>) whose issue the product then closes behind the
/// game's back (the test reports the action status OK itself), so that the cache row still says <b>workflow action triggered</b>: the repair
/// reports the action status, which the product refuses after about 25 seconds for a closed issue. <b>POST /day/advance</b>, sent with a wait of
/// 60 seconds for its answer, still answers 200 for day 2 after more than 20 seconds (a failed report does not stop the advance, and the time
/// shows the report was made), and the decision stays <b>actionError</b> and the cache row <b>workflow action triggered</b>: nothing is marked
/// after a failed report.
Method TestAFailedReportOfTheRepairLeavesTheActionErrorAndDoesNotStopTheAdvance()
{
    Do ..StageActionError(.tRun, .tUid, .tIssue)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Analysis).ReportAction(tIssue, $$$OK), "the test has the product close the issue")
    Do $$$AssertEquals(##class(OcuRush.Test.SceneResponse).IssueStatus(tIssue), "closed", "the product's list says the issue is closed")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).CachedStatus(tIssue), "workflow action triggered", "while the cache row still says workflow action triggered")
    Do $$$AssertEquals(..AdvanceDay(.tAdvance, .tMs, 60), 200, "the advance is answered 200 although the report failed")
    Do $$$AssertEquals(tAdvance.game.day, 2, "for day 2")
    Do $$$AssertTrue(tMs > 20000, "after the product's refusal of the report, which takes about 25 seconds: " _ tMs _ " ms")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).Product(tUid), "actionError", "the decision stays an action error")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceHosts).CachedStatus(tIssue), "workflow action triggered", "and the cache row stays workflow action triggered")
    Do $$$AssertEquals(##class(OcuRush.Test.SceneResponse).IssueStatus(tIssue), "closed", "the issue stays closed")
}

}
