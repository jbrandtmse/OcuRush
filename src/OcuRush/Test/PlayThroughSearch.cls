/// Pins the search of the play-through (AD-7, AD-16) with no instance: <method>OcuRush.Engine.PlayThrough.Search</method> plays the scripted worlds of
/// <class>OcuRush.Test.PlayThroughTreeDouble</class>, whose events do not depend on a choice, through the engine's own <b>Target</b>, <b>Pick</b> and
/// <class>OcuRush.Engine.Scenes</class>. A scene gated on an earlier choice that the first, greedy game never reaches is sought by a game that takes the gate; a chain of
/// gates is followed; a gate that no game can hold is sought once and reported; and a limit of games or of time ends the search with its note on every reason. Each test sets
/// the world of its process and forgets it again.
Class OcuRush.Test.PlayThroughSearch Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

Method OnAfterOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Test.PlayThroughTreeDouble).KillTree()
    Do ##class(OcuRush.Test.PlayThroughTreeStepClockDouble).KillClock()
    Return $$$OK
}

/// A scene of <var>kind</var> with the id <var>id</var> (its options <b>&lt;id&gt;-first</b> and <b>&lt;id&gt;-second</b>) that needs the option <var>option</var> chosen on an earlier day ("" for none).
ClassMethod Scene(id As %String, kind As %String, option As %String = "") As OcuRush.Content.Scene
{
    Return ##class(OcuRush.Test.PlayThroughRule).Scene(id, kind, $Select(option = "": [], 1: [{"condition": "option-chosen", "option": (option)}]))
}

/// The scenes given, in the order given, as the world's scene list.
ClassMethod List(scenes...) As %ListOfObjects
{
    Set tList = ##class(%Library.ListOfObjects).%New()
    For i = 1:1:scenes {
        Do tList.Insert(scenes(i))
    }
    Return tList
}

/// A new season of the scenes given, for the search to read.
ClassMethod Season(scenes As %ListOfObjects) As OcuRush.Content.Season
{
    Set tSeason = ##class(OcuRush.Content.Season).%New()
    For i = 1:1:scenes.Count() {
        Do tSeason.sceneObjects.Insert(scenes.GetAt(i))
    }
    Return tSeason
}

/// An event of <var>kind</var> with no facts.
ClassMethod Event(kind As %String) As %DynamicObject
{
    Return {"kind": (kind), "facts": {}}
}

/// Sets the world of <var>scenes</var> and <var>days</var>, plays the search of <var>class</var> on a new tally and returns the tally.
ClassMethod Play(class As %String, scenes As %ListOfObjects, days As %DynamicArray) As %DynamicObject
{
    Do ##class(OcuRush.Test.PlayThroughTreeDouble).SetTree(scenes, days)
    Set tTally = $ClassMethod(class, "Tally")
    Do $ClassMethod(class, "Search", ..Season(scenes), tTally)
    Return tTally
}

/// How many times the option <var>option</var> of the scene <var>scene</var> was taken in <var>tally</var>.
ClassMethod Taken(tally As %DynamicObject, scene As %String, option As %String) As %Integer
{
    Set tTaken = tally.coverage.%Get(scene)
    Return $Select($IsObject(tTaken): +tTaken.%Get(option), 1: 0)
}

/// The scenes of a world whose gate the first game does not hold: <b>x</b> (supplier, plain), <b>g</b> (expiry, needs <b>x-second</b>) and <b>a</b> (expiry, plain), with
/// the scene <b>z</b> (expiry, needs <b>g-second</b>) between them when <var>withZ</var>. A supplier event comes on day 2 and on day 3 and an expiry event on day 1 and on day 3, so
/// a greedy game takes <b>x-first</b> on day 2 and <b>x-second</b> on day 3, the same day as the expiry event that <b>g</b> would need it for.
ClassMethod GateScenes(withZ As %Boolean = 0) As %ListOfObjects
{
    If withZ Return ..List(..Scene("x", "supplier"), ..Scene("g", "expiry", "x-second"), ..Scene("z", "expiry", "g-second"), ..Scene("a", "expiry"))
    Return ..List(..Scene("x", "supplier"), ..Scene("g", "expiry", "x-second"), ..Scene("a", "expiry"))
}

/// The days of that world.
ClassMethod GateDays() As %DynamicArray
{
    Return [[(..Event("expiry"))], [(..Event("supplier"))], [(..Event("supplier")), (..Event("expiry"))]]
}

/// A world in which greedy play covers everything it saw in the first game and never takes the gate of <b>g</b> on a day before the event: the first game ends covered with <b>g</b> unseen,
/// the second game takes <b>x-second</b> at its first chance and meets <b>g</b>, and the third takes the option of <b>g</b> still untaken, so the search ends covered after 3 games with every option taken.
Method TestAGateGreedyMissesIsTargeted()
{
    Set tScenes = ..GateScenes()
    Set tTally = ..Play("OcuRush.Test.PlayThroughTreeDouble", tScenes, ..GateDays())
    Do $$$AssertEquals(tTally.games, 3, "three games: greedy, the gate, the other option")
    Do $$$AssertEquals(tTally.stopped, "covered", "the search ends covered")
    Do $$$AssertEquals(tTally.faults.%Size(), 0, "no fault")
    For tScene = "x", "g", "a" {
        For tOption = tScene _ "-first", tScene _ "-second" {
            Do $$$AssertTrue(..Taken(tTally, tScene, tOption) > 0, "the option " _ tOption _ " was taken")
        }
    }
    Do $$$AssertEquals(##class(OcuRush.Test.PlayThroughTreeDouble).Unreached(..Season(tScenes), tTally).%Size(), 0, "no scene is unreachable")
    Do $$$AssertEquals(..Games(tTally.steps.advanceToReady), "1,1,1,2,2,2,3,3,3", "each game's three days are recorded under that game")
    Do $$$AssertEquals(..Games(tTally.steps.reset), "1,2", "the reset after a game is named by the game it ended, and the last game's is left to the run")
}

/// The <b>game</b> of each entry of <var>list</var> (a dynamic array of objects), comma separated.
ClassMethod Games(list As %DynamicArray) As %String [ Private ]
{
    Set tText = "", tIter = list.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tEntry.game
    }
    Return tText
}

/// A scene gated on an option of a gated scene is sought through both gates: <b>h</b> (needs <b>g-second</b>) is declared before <b>g</b> (needs <b>x-second</b>), so the search
/// targets <b>h</b> first with both options wanted, then <b>h</b> again for its other option and then <b>g</b> for the option of its own it lacks: 4 games, every option taken, no scene unreachable.
Method TestAChainOfTwoGatesIsFollowed()
{
    Set tScenes = ..List(..Scene("x", "supplier"), ..Scene("h", "humidity", "g-second"), ..Scene("g", "expiry", "x-second"), ..Scene("a", "expiry"), ..Scene("y", "humidity"))
    Set tDays = [[(..Event("expiry")), (..Event("humidity"))], [(..Event("supplier"))], [(..Event("supplier")), (..Event("expiry"))], [(..Event("humidity"))]]
    Set tTally = ..Play("OcuRush.Test.PlayThroughTreeDouble", tScenes, tDays)
    Do $$$AssertEquals(tTally.games, 4, "four games")
    Do $$$AssertEquals(tTally.stopped, "covered", "the search ends covered")
    For tScene = "x", "h", "g", "a", "y" {
        For tOption = tScene _ "-first", tScene _ "-second" {
            Do $$$AssertTrue(..Taken(tTally, tScene, tOption) > 0, "the option " _ tOption _ " was taken")
        }
    }
    Do $$$AssertEquals(##class(OcuRush.Test.PlayThroughTreeDouble).Unreached(..Season(tScenes), tTally).%Size(), 0, "no scene is unreachable")
}

/// A gate that no game can hold, because the option it needs belongs to a scene whose events come only after the gated scene's events, is sought once: the first game is greedy, the
/// second takes the option at its first chance and never meets the scene, and the search ends covered after 2 games. The scene is reported with <method>OcuRush.Engine.Scenes.Choose</method>'s
/// reason and no stop note.
Method TestAGateThatCannotHoldIsTriedOnceAndReported()
{
    Set tScenes = ..List(..Scene("g", "expiry", "x-second"), ..Scene("a", "expiry"), ..Scene("x", "supplier"))
    Set tDays = [[(..Event("expiry"))], [(..Event("expiry"))], [(..Event("supplier"))], [(..Event("supplier"))]]
    Set tTally = ..Play("OcuRush.Test.PlayThroughTreeDouble", tScenes, tDays)
    Do $$$AssertEquals(tTally.games, 2, "the gate is sought by one game")
    Do $$$AssertEquals(tTally.stopped, "covered", "the search ends covered")
    Set tList = ##class(OcuRush.Test.PlayThroughTreeDouble).Unreached(..Season(tScenes), tTally)
    Do $$$AssertEquals(tList.%Size(), 1, "one scene is unreachable: " _ tList.%ToJSON())
    Do $$$AssertEquals(tList.%Get(0).id _ "|" _ tList.%Get(0).reason, "g|its conditions held for no played event", "it is the gated scene, with the evaluator's reason")
}

/// A search that reaches its limit with a scene still to seek ends with that limit and says so on the reason of each scene that no game reached: the games limit (a double of two games) names the
/// games, the time limit (a double of one second, past after one game) names the seconds and the second; a search that ends covered leaves the reasons as they are, also when it is covered
/// on the very game that reaches a limit.
Method TestTheSearchStopsAtItsGameAndTimeLimits()
{
    Set tScenes = ..GateScenes(1)
    Set tTally = ..Play("OcuRush.Test.PlayThroughTreeLimitDouble", tScenes, ..GateDays())
    Do $$$AssertEquals(tTally.games _ "|" _ tTally.stopped, "2|games", "two games, then the games limit")
    Set tList = ##class(OcuRush.Test.PlayThroughTreeLimitDouble).Unreached(..Season(tScenes), tTally)
    Do $$$AssertEquals(tList.%Size(), 1, "the scene no game reached is listed: " _ tList.%ToJSON())
    Do $$$AssertEquals(tList.%Get(0).id _ "|" _ tList.%Get(0).reason, "z|its conditions held for no played event. The search stopped after 2 games, its limit, before every path was tried.", "its reason ends with the games note")
    Set tTally = ..Play("OcuRush.Test.PlayThroughTreeClockDouble", tScenes, ..GateDays())
    Do $$$AssertEquals(tTally.games _ "|" _ tTally.stopped, "1|seconds", "one game, then the time limit")
    Set tList = ##class(OcuRush.Test.PlayThroughTreeClockDouble).Unreached(..Season(tScenes), tTally)
    Do $$$AssertEquals(tList.%Size(), 2, "the two scenes no game reached are listed: " _ tList.%ToJSON())
    Set tNote = ##class(OcuRush.Test.PlayThroughTreeClockDouble).StopNote("seconds", tTally.games, tTally.elapsed)
    Do $$$AssertTrue(tNote [ "its limit of 1 s, before every path was tried.", "the note names the limit: " _ tNote)
    For i = 0:1:1 {
        Set tReason = tList.%Get(i).reason
        Do $$$AssertEquals($Extract(tReason, $Length(tReason) - $Length(tNote) + 1, $Length(tReason)), tNote, "reason " _ (i + 1) _ " ends with the seconds note")
    }
    Set tTally = ..Play("OcuRush.Test.PlayThroughTreeDouble", tScenes, ..GateDays())
    Do $$$AssertEquals(tTally.stopped, "covered", "with no limit in the way the search ends covered")
    Set tList = ##class(OcuRush.Test.PlayThroughTreeDouble).Unreached(..Season(tScenes), tTally)
    Do $$$AssertEquals(tList.%Size(), 1, "the scene whose gate cannot hold in this world is listed: " _ tList.%ToJSON())
    For i = 0:1:tList.%Size() - 1 {
        Do $$$AssertTrue(tList.%Get(i).reason '[ "The search stopped", "a covered search adds no note to " _ tList.%Get(i).id)
    }
    Set tTally = ..Play("OcuRush.Test.PlayThroughTreeLimitDouble", ..List(..Scene("x", "supplier"), ..Scene("g", "expiry", "x-second"), ..Scene("a", "expiry")), [[(..Event("supplier")), (..Event("expiry"))]])
    Do $$$AssertEquals(tTally.games _ "|" _ tTally.stopped, "2|covered", "a search covered on the game that reaches the games limit ends covered")
    Set tTally = ..Play("OcuRush.Test.PlayThroughTreeClockDouble", ..List(..Scene("a", "expiry")), [[(..Event("expiry"))], [(..Event("expiry"))]])
    Do $$$AssertEquals(tTally.games _ "|" _ tTally.stopped, "1|covered", "a search covered on the game that reaches the time limit ends covered")
}

/// A season of <var>count</var> scenes <b>g1</b> to <b>g&lt;count&gt;</b> (expiry, each needing <b>x-second</b>), then <b>a</b> (expiry, plain) and <b>x</b> (supplier, plain).
ClassMethod ManyGates(count As %Integer) As %ListOfObjects
{
    Set tList = ##class(%Library.ListOfObjects).%New()
    For i = 1:1:count {
        Do tList.Insert(..Scene("g" _ i, "expiry", "x-second"))
    }
    Do tList.Insert(..Scene("a", "expiry"))
    Do tList.Insert(..Scene("x", "supplier"))
    Return tList
}

/// The time limit ends a search on the game after which the seconds used, the seconds of the slowest game so far and the limit of the final new game (2 s) would pass 300 s, and on no
/// other game. The world has ten gates that no game can hold, so that the search has a target to seek after each game and ends covered after 11 games when nothing stops it. The clock of the double adds
/// 12 s at each read and the search reads it three times in each game: the seconds used after game <i>n</i> are 36<i>n</i>, the slowest game is 12 s, and 36 &times; 8 + 12 + 2 = 302 is the first sum past 300 (288 + 12 = 300 and 288 + 2 = 290 are not): the search ends
/// after 8 games, not after 9 (a limit that leaves out the slowest game, or the final new game) and not covered after 11 (a limit that leaves out the seconds used).
Method TestTheTimeLimitCountsTheSecondsUsedTheSlowestGameAndTheFinalNewGame()
{
    Set tScenes = ..ManyGates(10)
    Set tDays = [[(..Event("expiry"))], [(..Event("expiry"))], [(..Event("supplier"))], [(..Event("supplier"))]]
    Set tTally = ..Play("OcuRush.Test.PlayThroughTreeStepClockDouble", tScenes, tDays)
    Do $$$AssertEquals(tTally.games _ "|" _ tTally.stopped, "8|seconds", "the time limit ends the search after 8 games")
    Do $$$AssertEquals(tTally.faults.%Size(), 0, "no fault")
    Do ##class(OcuRush.Test.PlayThroughTreeStepClockDouble).KillClock()
    Set tTally = ..Play("OcuRush.Test.PlayThroughTreeDouble", tScenes, tDays)
    Do $$$AssertEquals(tTally.games _ "|" _ tTally.stopped, "11|covered", "with the real clock the search seeks each gate once and ends covered")
}

/// An option taken on the day of an event does not open a gate for that event: the supplier event of the one day is answered with <b>x-second</b> at the first chance of the second game and the expiry event of
/// the same day still becomes <b>a</b>, so <b>g</b> is never seen, the search ends covered after 2 games and the reason of <b>g</b> is that its conditions held for no played event (and not that the event it matches became <b>a</b>,
/// which is what a game that counted its own day's choices would give).
Method TestAnOptionTakenOnTheEventsOwnDayDoesNotOpenItsGate()
{
    Set tScenes = ..List(..Scene("x", "supplier"), ..Scene("g", "expiry", "x-second"), ..Scene("a", "expiry"))
    Set tTally = ..Play("OcuRush.Test.PlayThroughTreeDouble", tScenes, [[(..Event("supplier")), (..Event("expiry"))]])
    Do $$$AssertEquals(tTally.games _ "|" _ tTally.stopped, "2|covered", "the gate is sought by one game and the search ends covered")
    Do $$$AssertTrue(..Taken(tTally, "x", "x-second") > 0, "the game took the option of the gate on the day of the event")
    Set tList = ##class(OcuRush.Test.PlayThroughTreeDouble).Unreached(..Season(tScenes), tTally)
    Do $$$AssertEquals(tList.%Size(), 1, "one scene is unreachable: " _ tList.%ToJSON())
    Do $$$AssertEquals(tList.%Get(0).id _ "|" _ tList.%Get(0).reason, "g|its conditions held for no played event", "the gate that was taken the same day did not hold for the event")
}

/// An event that no scene matches is a fault of the game: it ends the search at once, as <b>fault</b>, with the fault recorded, and plays no second game. A runtime error in a game (here
/// an event that is not an object) ends the search the same way, with the error as its one fault.
Method TestAGameFaultEndsTheSearch()
{
    Set tScenes = ..List(..Scene("g", "expiry", "x-second"), ..Scene("x", "supplier"))
    Set tTally = ..Play("OcuRush.Test.PlayThroughTreeDouble", tScenes, [[(..Event("expiry"))]])
    Do $$$AssertEquals(tTally.games _ "|" _ tTally.stopped _ "|" _ tTally.faults.%Size(), "1|fault|1", "one game, ended by its fault")
    Set tTally = ..Play("OcuRush.Test.PlayThroughTreeDouble", tScenes, [["not an event"]])
    Do $$$AssertEquals(tTally.stopped _ "|" _ tTally.faults.%Size(), "fault|1", "a runtime error ends the search as fault, with one fault")
    Do $$$AssertTrue(tTally.faults.%Get(0) [ "The play-through stopped on a runtime error", "the fault says the play-through stopped on a runtime error")
}

}
