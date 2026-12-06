/// Pins the pure rules of a choice (AD-3, AD-9): <method>OcuRush.Engine.Choice.Verdict</method> gives, for each game status, scene status,
/// existing decision and option, the code that decides whether the choice is recorded, answered as made already, or refused, and
/// <method>OcuRush.Api.Game.RefusalStatus</method> gives each code the route answers its HTTP status, and
/// <method>OcuRush.Engine.Choice.DecisionStatus</method> gives the status a decision reads as (AD-3's 15 second rule). It needs no installed
/// instance and reads nothing.
Class OcuRush.Test.ChoiceRule Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// Every row of the verdict, in the order the rules apply: no game row is <b>no-game</b>; no scene is <b>not-found</b>; a game that is not
/// open or a scene that is neither ready nor applied is <b>not-ready</b>; an option that is none of the scene's is <b>no-such-option</b>; a
/// decision for the same option is <b>same</b> and for another <b>choice-made</b>, also on an applied scene; and with no decision the verdict
/// is "" for a ready scene and <b>not-ready</b> for an applied one. A decision that reads <b>failed</b> counts as none: any option, the same one
/// included, gets "" for a ready scene, while a decision that reads <b>pending</b> or <b>applied</b> gives <b>same</b> or <b>choice-made</b>. An earlier
/// rule wins over a later one.
Method TestTheVerdictOfEachSceneDecisionAndOption()
{
    Set tOptions = $ListBuild("whole-lot-markdown", "whole-lot-donate", "whole-lot-keep")
    Set tClass = "OcuRush.Engine.Choice"
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "ready", "", "whole-lot-markdown", tOptions), "", "an open game, a ready scene, no decision and an option of the scene: record it")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "ready", "whole-lot-donate", "whole-lot-donate", tOptions), "same", "the same option again is same")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "ready", "whole-lot-donate", "whole-lot-keep", tOptions), "choice-made", "another option is choice-made")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "", "", "", "whole-lot-markdown", tOptions), "no-game", "no game row is no-game")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "", "ready", "", "nosuch", tOptions), "no-game", "and no-game wins over every later rule")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "", "", "whole-lot-markdown", tOptions), "not-found", "no scene of that id is not-found")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "resetting", "", "", "nosuch", tOptions), "not-found", "and not-found wins over not-ready")
    For tGame = "ready", "raising", "resetting" {
        Do $$$AssertEquals($ClassMethod(tClass, "Verdict", tGame, "ready", "", "whole-lot-markdown", tOptions), "not-ready", "a game that is " _ tGame _ " is not-ready")
    }
    For tScene = "raising", "raised", "failed" {
        Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", tScene, "", "whole-lot-markdown", tOptions), "not-ready", "a scene that is " _ tScene _ " is not-ready")
    }
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "raised", "", "nosuch", tOptions), "not-ready", "and not-ready wins over no-such-option")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "ready", "", "nosuch", tOptions), "no-such-option", "an option that is none of the scene's is no-such-option")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "ready", "whole-lot-donate", "nosuch", tOptions), "no-such-option", "also when a decision exists")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "ready", "", "whole-lot-markdown", ""), "no-such-option", "a scene with no options has none to choose")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "applied", "whole-lot-donate", "whole-lot-donate", tOptions), "same", "the same option on an applied scene is same")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "applied", "whole-lot-donate", "whole-lot-keep", tOptions), "choice-made", "another option on an applied scene is choice-made")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "applied", "", "whole-lot-markdown", tOptions), "not-ready", "an applied scene with no decision is not-ready")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "applied", "whole-lot-donate", "nosuch", tOptions), "no-such-option", "an option that is none of an applied scene's is no-such-option")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "ready", "applied", "whole-lot-donate", "whole-lot-donate", tOptions), "not-ready", "an applied scene of a game that is not open is not-ready")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "ready", "whole-lot-donate", "whole-lot-donate", tOptions, "failed"), "", "the same option of a failed decision is recorded")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "ready", "whole-lot-donate", "whole-lot-keep", tOptions, "failed"), "", "so is another option")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "ready", "whole-lot-donate", "whole-lot-donate", tOptions, "pending"), "same", "the same option of a pending decision is same")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "ready", "whole-lot-donate", "whole-lot-keep", tOptions, "pending"), "choice-made", "another option of a pending decision is choice-made")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "applied", "whole-lot-donate", "whole-lot-keep", tOptions, "applied"), "choice-made", "another option of an applied decision is choice-made")
    Do $$$AssertEquals($ClassMethod(tClass, "Verdict", "open", "ready", "whole-lot-donate", "nosuch", tOptions, "failed"), "no-such-option", "an option that is none of the scene's is still no-such-option for a failed decision")
}

/// The status a decision reads as (AD-3, AD-19): a <b>pending</b> decision recorded at 100 reads <b>pending</b> at 114.9, <b>failed</b> at 115
/// and after, and <b>failed</b> when the counter reads less than it did at the record (the counter was restarted); <b>applied</b> and
/// <b>failed</b> are never changed, and nor is no status.
Method TestADecisionPendingFifteenSecondsReadsFailed()
{
    Set tClass = "OcuRush.Engine.Choice"
    Do $$$AssertEquals($ClassMethod(tClass, "DecisionStatus", "pending", 100, 100), "pending", "a decision read at the moment it was recorded is pending")
    Do $$$AssertEquals($ClassMethod(tClass, "DecisionStatus", "pending", 100, 114.9), "pending", "at 14.9 seconds it is pending")
    Do $$$AssertEquals($ClassMethod(tClass, "DecisionStatus", "pending", 100, 115), "failed", "at 15 seconds it is failed")
    Do $$$AssertEquals($ClassMethod(tClass, "DecisionStatus", "pending", 100, 500), "failed", "and later")
    Do $$$AssertEquals($ClassMethod(tClass, "DecisionStatus", "pending", 100, 99.9), "failed", "a counter that went back is failed")
    Do $$$AssertEquals($ClassMethod(tClass, "DecisionStatus", "applied", 100, 500), "applied", "an applied decision stays applied")
    Do $$$AssertEquals($ClassMethod(tClass, "DecisionStatus", "applied", 100, 99), "applied", "also when the counter went back")
    Do $$$AssertEquals($ClassMethod(tClass, "DecisionStatus", "failed", 100, 100), "failed", "a failed decision stays failed")
    Do $$$AssertEquals($ClassMethod(tClass, "DecisionStatus", "", "", 500), "", "no decision has no status")
    Do $$$AssertEquals(##class(OcuRush.Engine.Choice).#EXPIRESECONDS, 15, "the rule is 15 seconds")
}

/// The decision as the state shows it: with no option it is four <b>null</b>s; with an option it shows the status, the product status and the
/// option, and <b>outcome</b> is a string only while the status is <b>applied</b> (the outcome text it is given, "" when it is given none) and
/// <b>null</b> for every other status, whatever text it is given.
Method TestTheDecisionShowsItsOutcomeOnlyOnceApplied()
{
    Set tClass = "OcuRush.Engine.State"
    Set tText = "The whole lot is sold at a lower price."
    Do $$$AssertEquals($ClassMethod(tClass, "DecisionView", "", "", "", "").%ToJSON(), "{""status"":null,""productStatus"":null,""outcome"":null,""option"":null}", "no decision is four nulls")
    Do $$$AssertEquals($ClassMethod(tClass, "DecisionView", "pending", "awaiting", "whole-lot-markdown", "A").%ToJSON(), "{""status"":""pending"",""productStatus"":""awaiting"",""outcome"":null,""option"":{""id"":""whole-lot-markdown"",""letter"":""A""}}", "a pending decision has no outcome")
    Do $$$AssertEquals($ClassMethod(tClass, "DecisionView", "pending", "awaiting", "whole-lot-markdown", "A", tText).%ToJSON(), "{""status"":""pending"",""productStatus"":""awaiting"",""outcome"":null,""option"":{""id"":""whole-lot-markdown"",""letter"":""A""}}", "also when it is given the text")
    Do $$$AssertEquals($ClassMethod(tClass, "DecisionView", "failed", "awaiting", "whole-lot-markdown", "A", tText).%ToJSON(), "{""status"":""failed"",""productStatus"":""awaiting"",""outcome"":null,""option"":{""id"":""whole-lot-markdown"",""letter"":""A""}}", "a failed decision has no outcome")
    Do $$$AssertEquals($ClassMethod(tClass, "DecisionView", "applied", "awaiting", "whole-lot-markdown", "A", tText).%ToJSON(), "{""status"":""applied"",""productStatus"":""awaiting"",""outcome"":""" _ tText _ """,""option"":{""id"":""whole-lot-markdown"",""letter"":""A""}}", "an applied decision shows the outcome text as a string")
    Do $$$AssertEquals($ClassMethod(tClass, "DecisionView", "applied", "confirmed", "whole-lot-keep", "C").%ToJSON(), "{""status"":""applied"",""productStatus"":""confirmed"",""outcome"":"""",""option"":{""id"":""whole-lot-keep"",""letter"":""C""}}", "an applied decision given no text shows an empty string")
}

/// The status of every code a route answers: 404 for <b>not-found</b>, 400 for <b>bad-request</b> and <b>no-such-option</b>, and 409 for
/// every other code, the engine's refusals among them.
Method TestTheRefusalStatusOfEachCode()
{
    Set tClass = "OcuRush.Api.Game"
    Do $$$AssertEquals($ClassMethod(tClass, "RefusalStatus", "not-found"), "404 Not Found", "not-found is 404")
    Do $$$AssertEquals($ClassMethod(tClass, "RefusalStatus", "bad-request"), "400 Bad Request", "bad-request is 400")
    Do $$$AssertEquals($ClassMethod(tClass, "RefusalStatus", "no-such-option"), "400 Bad Request", "no-such-option is 400")
    For tCode = "not-ready", "choice-made", "no-game", "busy", "reset-in-progress", "day-in-play", "season-over", "game-moved-on", "anything-else", "" {
        Do $$$AssertEquals($ClassMethod(tClass, "RefusalStatus", tCode), "409 Conflict", "'" _ tCode _ "' is 409")
    }
}

/// A scene whose kind has no facts (the humidity kind, or any other the engine does not carry out yet) is an error that names the scene and the kind and says that only
/// the kinds <b>expiry</b> and <b>supplier</b> have them. The kinds that have facts are not read here: they need the product.
Method TestASceneOfAKindWithNoFactsIsAnErrorThatNamesTheKindsThatHaveThem()
{
    For tKind = "humidity", "unraised" {
        Set tId = "OCR-1-D2-" _ tKind _ "-1"
        Set tSC = ##class(OcuRush.Test.ChoiceFactsDouble).FactsOf(tId, 1, {"kind": (tKind), "day": 2}, .tFacts)
        Do $$$AssertStatusNotOK(tSC, "the kind " _ tKind _ " has no facts, so its effects are an error")
        Set tText = $System.Status.GetOneStatusText(tSC)
        Do $$$AssertTrue((tText [ tId) && (tText [ ("kind " _ tKind)) && (tText [ "expiry") && (tText [ "supplier"), "the error names the scene, its kind " _ tKind _ " and the two kinds that have facts")
    }
}

}
