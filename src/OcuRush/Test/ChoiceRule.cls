/// Pins the pure rules of a choice (AD-3, AD-9): <method>OcuRush.Engine.Choice.Verdict</method> gives, for each game status, scene status,
/// existing decision and option, the code that decides whether the choice is recorded, answered as made already, or refused, and
/// <method>OcuRush.Api.Game.RefusalStatus</method> gives each code the route answers its HTTP status. It needs no installed instance and
/// reads nothing.
Class OcuRush.Test.ChoiceRule Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// Every row of the verdict, in the order the rules apply: no game row is <b>no-game</b>; no scene is <b>not-found</b>; a game that is not
/// open or a scene that is not ready is <b>not-ready</b>; an option that is none of the scene's is <b>no-such-option</b>; a decision for the same
/// option is <b>same</b> and for another <b>choice-made</b>; and with no decision the verdict is "". An earlier rule wins over a later one.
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

}
