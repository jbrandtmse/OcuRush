/// Pins the pure rules of the play-through (AD-7, AD-16, AD-17): <method>OcuRush.Engine.PlayThrough.Pick</method> takes the option taken
/// least so far, <method>OcuRush.Engine.PlayThrough.Unreachable</method> explains a scene no played event became with
/// <method>OcuRush.Engine.Scenes.Choose</method> alone, and <method>OcuRush.Engine.PlayThrough.Timing</method> with
/// <method>OcuRush.Engine.PlayThrough.Over</method> put a timing past twice its target over its limit, and
/// <method>OcuRush.Engine.PlayThrough.Literal</method> lists the text fields marked literal, <method>OcuRush.Engine.PlayThrough.Target</method> picks the next
/// scene gated on an earlier choice that the search seeks and <method>OcuRush.Engine.PlayThrough.StopNote</method> words the end of a search at a limit; a click's
/// probe and each game's first click are reported (<method>OcuRush.Engine.PlayThrough.Steps</method>, <method>OcuRush.Engine.PlayThrough.FirstClick</method>).
/// It changes nothing but the call-log rows the advance probe's test writes, with chosen times, and removes; only the literal test reads the active season, as a copy.
Class OcuRush.Test.PlayThroughRule Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// A scene of <var>kind</var> with the id <var>id</var>, two options and the trigger conditions <var>when</var> (a dynamic array of
/// <b>{condition, value}</b>).
ClassMethod Scene(id As %String, kind As %String, when As %DynamicArray) As OcuRush.Content.Scene
{
    Set tJSON = {"id": (id), "on": {"kind": (kind), "when": (when)}, "art": "short-dated-shelf", "mood": "tense", "situation": "A situation.", "stakes": "The stakes.", "recommendation": "A recommendation.", "options": [{"id": (id _ "-first"), "label": "First", "outcome": "Done.", "effects": []}, {"id": (id _ "-second"), "label": "Second", "outcome": "Done.", "effects": []}]}.%ToJSON()
    Set tScene = ##class(OcuRush.Content.Scene).%New()
    $$$ThrowOnError(tScene.%JSONImport(tJSON))
    Return tScene
}

/// A list of the scenes given, in the order given, as the season holds them.
ClassMethod SceneList(scenes...) As %ListOfObjects
{
    Set tList = ##class(%Library.ListOfObjects).%New()
    For i = 1:1:scenes {
        Do tList.Insert(scenes(i))
    }
    Return tList
}

/// An expiry event of <var>units</var> units on game day <var>day</var> that became the content scene <var>contentId</var>, with the earlier choices
/// <var>chosen</var> (<b>{&lt;option id&gt;: 1}</b>) when one is given.
ClassMethod Event(units As %Integer, day As %Integer, contentId As %String, chosen As %DynamicObject = "") As %DynamicObject
{
    Set tEvent = {"kind": "expiry", "facts": {"units": (units)}, "day": (day), "contentId": (contentId)}
    If $IsObject(chosen) Set tEvent.chosen = chosen
    Return tEvent
}

/// A season that holds the scenes given, in the order given.
ClassMethod Season(scenes...) As OcuRush.Content.Season
{
    Set tSeason = ##class(OcuRush.Content.Season).%New()
    For i = 1:1:scenes {
        Do tSeason.sceneObjects.Insert(scenes(i))
    }
    Return tSeason
}

/// A scene of the kind expiry with the id <var>id</var> that needs the option <var>option</var> (of another scene) chosen on an earlier day.
ClassMethod Gated(id As %String, option As %String) As OcuRush.Content.Scene
{
    Return ..Scene(id, "expiry", [{"condition": "option-chosen", "option": (option)}])
}

/// The option taken least so far is picked, the first in content order among equals: with nothing taken the first option; counts 1, 0, 0
/// the second; 1, 1, 1 the first; an option the taken object does not list counts 0, so it beats an option taken once.
Method TestTheLeastTakenOptionIsPickedInContentOrder()
{
    Set tOptions = ["a", "b", "c"]
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Pick(tOptions, {"a": 0, "b": 0, "c": 0}), "a", "all untaken gives the first")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Pick(tOptions, {"a": 1, "b": 0, "c": 0}), "b", "counts 1, 0, 0 give the second")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Pick(tOptions, {"a": 1, "b": 1, "c": 1}), "a", "counts 1, 1, 1 give the first")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Pick(tOptions, {"a": 2, "b": 1, "c": 1}), "b", "counts 2, 1, 1 give the first of the two least taken")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Pick(tOptions, {"a": 1, "b": 1}), "c", "an option absent from the taken object counts 0")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Pick(tOptions, {}), "a", "an empty taken object gives the first")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Pick([], {}), "", "no option gives none")
}

/// The options in <b>wanted</b> that are not in <b>used</b> come first: the least taken of them, the first in content order among equals; with none
/// of them, or with "" for both, the choice is the least taken as above. An option of <b>wanted</b> that no option list holds changes nothing.
Method TestAWantedOptionNotYetUsedIsPickedFirst()
{
    Set tOptions = ["a", "b", "c"]
    Set tTaken = {"a": 0, "b": 5, "c": 0}
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Pick(tOptions, tTaken, {"b": 1}, {}), "b", "a wanted option beats a less taken one")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Pick(tOptions, tTaken, {"b": 1}, {"b": 1}), "a", "a wanted option already used does not count")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Pick(tOptions, {"a": 0, "b": 3, "c": 1}, {"b": 1, "c": 1}, ""), "c", "the least taken of two wanted options")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Pick(tOptions, {"a": 0, "b": 1, "c": 1}, {"b": 1, "c": 1}, {}), "b", "the first in content order among equal wanted options")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Pick(tOptions, tTaken, {"z": 1}, {}), "a", "a wanted option this scene does not hold changes nothing")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Pick(tOptions, tTaken, "", ""), "a", "no wanted option is the plain choice")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Pick(tOptions, tTaken, {}, {}), "a", "an empty wanted object is the plain choice")
}

/// The next scene to seek is the first gated one, in declared order, that is unseen or not covered and has not used its tries: an unseen scene one try; a seen one a try
/// while the tries it had are fewer than its options. Its <b>wanted</b> are the options its conditions name and, closed over the gates, those that gate the
/// scenes owning them; two scenes that need each other end the closure. A season with no gated scene, or a covered one, has none.
Method TestTheNextTargetFollowsDeclaredOrderTriesAndGates()
{
    Set tPlain = ..Scene("a", "expiry", [])
    Set tG = ..Gated("g", "a-second")
    Set tH = ..Gated("h", "g-second")
    Set tSeason = ..Season(tPlain, tG, tH)
    Set tTarget = ##class(OcuRush.Engine.PlayThrough).Target(tSeason, {}, {})
    Do $$$AssertEquals(tTarget.scene, "g", "the first gated scene is the first target")
    Do $$$AssertEquals(tTarget.wanted.%ToJSON(), {"a-second": 1}.%ToJSON(), "its wanted option is the one it names")
    Set tTarget = ##class(OcuRush.Engine.PlayThrough).Target(tSeason, {}, {"g": 1})
    Do $$$AssertEquals(tTarget.scene, "h", "an unseen scene tried once is not a target again, so the next gated scene is")
    Do $$$AssertEquals(tTarget.wanted.%ToJSON(), {"g-second": 1, "a-second": 1}.%ToJSON(), "the wanted options close over the gates")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Target(tSeason, {}, {"g": 1, "h": 1}), "", "no scene with a try left has no target")

    Set tCoverage = {"a": {"a-first": 1, "a-second": 1}, "g": {"g-first": 1, "g-second": 0}}
    Set tTarget = ##class(OcuRush.Engine.PlayThrough).Target(tSeason, tCoverage, {"g": 1})
    Do $$$AssertEquals(tTarget.scene, "g", "a seen scene with an option untaken is a target again after one try")
    Set tTarget = ##class(OcuRush.Engine.PlayThrough).Target(tSeason, tCoverage, {"g": 2})
    Do $$$AssertEquals(tTarget.scene, "h", "a seen scene that had a try for each of its options is not")
    Set tThree = ..Gated("t", "a-second")
    Set tThird = ##class(OcuRush.Content.Option).%New()
    Set tThird.id = "t-third"
    Do tThree.options.Insert(tThird)
    Set tThreeCoverage = {"t": {"t-first": 1, "t-second": 1, "t-third": 0}}
    Set tTarget = ##class(OcuRush.Engine.PlayThrough).Target(..Season(tThree), tThreeCoverage, {"t": 2})
    Do $$$AssertEquals(tTarget.scene, "t", "a seen scene of three options with the third untaken is a target after two tries")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Target(..Season(tThree), tThreeCoverage, {"t": 3}), "", "and not after three")
    Set tCoverage = {"a": {"a-first": 1, "a-second": 1}, "g": {"g-first": 1, "g-second": 1}, "h": {"h-first": 1, "h-second": 1}}
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Target(tSeason, tCoverage, {}), "", "every scene covered has no target")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Target(..Season(tPlain), {}, {}), "", "a season with no gated scene has no target")

    Set tP = ..Gated("p", "q-first"), tQ = ..Gated("q", "p-first")
    Set tTarget = ##class(OcuRush.Engine.PlayThrough).Target(..Season(tP, tQ), {}, {})
    Do $$$AssertEquals(tTarget.scene, "p", "scenes that need each other still give a target")
    Do $$$AssertEquals(tTarget.wanted.%ToJSON(), {"q-first": 1, "p-first": 1}.%ToJSON(), "and the closure ends where it began")
}

/// The note of a search that ended at a limit is exact: the games limit names the games, the time limit the seconds and the 300 s; a search that ended covered or at a fault has none.
Method TestTheStopNoteNamesTheLimitThatEndedTheSearch()
{
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).StopNote("games", 20, 10.5), " The search stopped after 20 games, its limit, before every path was tried.", "the games limit")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).StopNote("seconds", 4, 289.4), " The search stopped after 289.4 s, its limit of 300 s, before every path was tried.", "the time limit")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).StopNote("covered", 3, 40), "", "a covered search has no note")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).StopNote("fault", 1, 12), "", "a search that ended at a fault has no note")
}

/// A gated scene is judged with the choices each event was played with: an event whose game had taken the option makes the scene one an earlier scene took (shadowed);
/// an event whose game had not, or one that carries no <b>chosen</b>, leaves its conditions held for no played event.
Method TestAGatedSceneIsJudgedWithTheChoicesOfEachEvent()
{
    Set tPlain = ..Scene("a", "expiry", [])
    Set tG = ..Gated("g", "a-second")
    Set tResult = ##class(OcuRush.Engine.PlayThrough).Unreachable(..SceneList(tPlain, tG), [(..Event(100, 3, "a", {"a-second": 1}))])
    Do $$$AssertEquals(tResult.%Size(), 1, "the gated scene is listed: " _ tResult.%ToJSON())
    Do $$$AssertEquals(tResult.%Get(0).reason, "shadowed: every played event it matches became a", "a taken gate makes the event one the scene matches")
    Set tResult = ##class(OcuRush.Engine.PlayThrough).Unreachable(..SceneList(tPlain, tG), [(..Event(100, 3, "a", {}))])
    Do $$$AssertEquals(tResult.%Get(0).reason, "its conditions held for no played event", "a gate not taken leaves the scene unmatched")
    Set tResult = ##class(OcuRush.Engine.PlayThrough).Unreachable(..SceneList(tPlain, tG), [(..Event(100, 3, "a"))])
    Do $$$AssertEquals(tResult.%Get(0).reason, "its conditions held for no played event", "an event with no chosen counts none")
    Set tResult = ##class(OcuRush.Engine.PlayThrough).Unreachable(..SceneList(tPlain, tG), [(..Event(100, 3, "a")), (..Event(100, 4, "g", {"a-second": 1}))])
    Do $$$AssertEquals(tResult.%Size(), 0, "a gated scene that an event with its gate taken became is not listed")
}

/// A scene no played event became is explained by <method>OcuRush.Engine.Scenes.Choose</method> asked of that scene alone: with no event of its
/// kind, <b>no event of kind &lt;kind&gt; occurred</b>; with a catch-all declared before it, which took every event it matches,
/// <b>shadowed</b> and the ids of the scenes those events became; with conditions no played event met (a
/// <b>units-at-least</b> 5000 scene against events of 1804 and 762 units), <b>its conditions held for no played event</b>. A scene a played
/// event became is not listed.
Method TestAnUnplayedSceneIsExplainedByTheTriggerEvaluator()
{
    Set tCatchAll = ..Scene("expiry-catch-all", "expiry", [])
    Set tBig = ..Scene("expiry-big", "expiry", [{"condition": "units-at-least", "value": 1000}])
    Set tHuge = ..Scene("expiry-huge", "expiry", [{"condition": "units-at-least", "value": 5000}])
    Set tSupplier = ..Scene("supplier-late", "supplier", [])
    Set tEvents = [(..Event(1804, 1, "expiry-catch-all")), (..Event(762, 2, "expiry-catch-all"))]

    Set tResult = ##class(OcuRush.Engine.PlayThrough).Unreachable(..SceneList(tCatchAll, tBig), tEvents)
    Do $$$AssertEquals(tResult.%Size(), 1, "one scene is unplayed, the played one is not listed: " _ tResult.%ToJSON())
    Do $$$AssertEquals(tResult.%Get(0).id, "expiry-big", "it is the conditional scene")
    Do $$$AssertEquals(tResult.%Get(0).reason, "shadowed: every played event it matches became expiry-catch-all", "a catch-all declared before it took the event it matches")

    Set tResult = ##class(OcuRush.Engine.PlayThrough).Unreachable(..SceneList(tHuge, tCatchAll), tEvents)
    Do $$$AssertEquals(tResult.%Size(), 1, "one scene is unplayed: " _ tResult.%ToJSON())
    Do $$$AssertEquals(tResult.%Get(0).id, "expiry-huge", "it is the scene of 5000 units")
    Do $$$AssertEquals(tResult.%Get(0).reason, "its conditions held for no played event", "events of 1804 and 762 units do not meet units-at-least 5000")

    Set tResult = ##class(OcuRush.Engine.PlayThrough).Unreachable(..SceneList(tCatchAll, tSupplier), tEvents)
    Do $$$AssertEquals(tResult.%Size(), 1, "one scene is unplayed: " _ tResult.%ToJSON())
    Do $$$AssertEquals(tResult.%Get(0).id, "supplier-late", "it is the supplier scene")
    Do $$$AssertEquals(tResult.%Get(0).reason, "no event of kind supplier occurred", "no event of its kind was played")

    Set tResult = ##class(OcuRush.Engine.PlayThrough).Unreachable(..SceneList(tCatchAll), tEvents)
    Do $$$AssertEquals(tResult.%Size(), 0, "a season whose every scene was played has no unreachable scene")
}

/// A timing is <b>{target, limit, max, samples}</b>: the limit is twice the target, the max the largest sample, the samples their count. A
/// max equal to the limit is within it (target 0.5: 1.0 is within, 1.01 is over); no sample gives a max of "" and is not over.
Method TestATimingPastTwiceItsTargetIsOverItsLimit()
{
    Set tTiming = ##class(OcuRush.Engine.PlayThrough).Timing([0.3, 1.0, 0.7], 0.5)
    Do $$$AssertEquals(tTiming.target, 0.5, "the target is kept")
    Do $$$AssertEquals(tTiming.limit, 1, "the limit is twice the target")
    Do $$$AssertEquals(tTiming.max, 1, "the max is the largest sample")
    Do $$$AssertEquals(tTiming.samples, 3, "the samples are counted")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Over(tTiming), 0, "a max equal to the limit is within it")
    Set tOver = ##class(OcuRush.Engine.PlayThrough).Timing([0.3, 1.01], 0.5)
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Over(tOver), 1, "a max of 1.01 against a limit of 1 is over")
    Set tNone = ##class(OcuRush.Engine.PlayThrough).Timing([], 0.5)
    Do $$$AssertEquals(tNone.max, "", "no sample gives a max of nothing")
    Do $$$AssertEquals(tNone.samples, 0, "and no samples")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Over(tNone), 0, "and is not over")
}

/// <method>OcuRush.Engine.PlayThrough.Steps</method> adds, for the game it is given, each day's <b>readySeconds</b> as <b>{seconds, game, day}</b> to <b>advanceToReady</b> and each scene's
/// <b>appliedSeconds</b> as <b>{seconds, game, day, scene, option}</b> to <b>clickToApplied</b> (the scene being the content scene id), in the order played; a day or a scene with no
/// seconds adds nothing; a second game's steps follow the first's under its own game number. It adds no reset step: <method>OcuRush.Engine.PlayThrough.Search</method> and
/// <method>OcuRush.Engine.PlayThrough.Run</method> add those, each named by the game it ended.
Method TestEachTimedStepIsRecordedWithItsGameDayAndScene()
{
    Set tTally = ##class(OcuRush.Engine.PlayThrough).Tally()
    Do $$$AssertEquals(tTally.steps.%ToJSON(), "{""advanceToReady"":[],""clickToApplied"":[],""reset"":[]}", "a new tally holds no step")
    Set tRecord = {"days": [{"day": 1, "readySeconds": 0.4, "scenes": [{"contentId": "late-a", "option": "wait", "appliedSeconds": 0.1}, {"contentId": "late-b", "option": "go", "appliedSeconds": ""}]}, {"day": 2, "readySeconds": "", "scenes": [{"contentId": "late-c", "option": "wait", "appliedSeconds": 0.3}]}]}
    Do ##class(OcuRush.Engine.PlayThrough).Steps(tRecord, 1, tTally.steps)
    Do $$$AssertEquals(tTally.steps.advanceToReady.%ToJSON(), "[{""seconds"":0.4,""game"":1,""day"":1}]", "the day with seconds is recorded with its game and day")
    Do $$$AssertEquals(tTally.steps.clickToApplied.%ToJSON(), "[{""seconds"":0.1,""game"":1,""day"":1,""scene"":""late-a"",""option"":""wait""},{""seconds"":0.3,""game"":1,""day"":2,""scene"":""late-c"",""option"":""wait""}]", "each applied scene is recorded with its game, day, content scene and option")
    Do ##class(OcuRush.Engine.PlayThrough).Steps({"days": [{"day": 1, "readySeconds": 0.2, "scenes": []}]}, 2, tTally.steps)
    Do $$$AssertEquals(tTally.steps.advanceToReady.%Size(), 2, "a second game adds its own")
    Do $$$AssertEquals(tTally.steps.advanceToReady.%Get(1).game, 2, "under its own game number")
    Do $$$AssertEquals(tTally.steps.reset.%Size(), 0, "no reset step comes from a game's record")
}

/// <method>OcuRush.Engine.PlayThrough.Slowest</method> gives the <var>n</var> slowest entries, slowest first; entries of equal seconds keep the order they were played in; fewer than
/// <var>n</var> entries give them all; none gives none; and the list it is given is left as it was.
Method TestTheSlowestStepsComeFirstAtMostN()
{
    Set tSteps = [{"seconds": 0.2, "game": 1}, {"seconds": 0.9, "game": 2}, {"seconds": 0.5, "game": 3}, {"seconds": 0.9, "game": 4}, {"seconds": 0.5, "game": 5}]
    Set tSlowest = ##class(OcuRush.Engine.PlayThrough).Slowest(tSteps, 3)
    Do $$$AssertEquals(tSlowest.%Size(), 3, "at most n entries")
    Do $$$AssertEquals($Piece(..Games(tSlowest), ",", 1, 3), "2,4,3", "slowest first; equal seconds in the order they were played")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Slowest(tSteps, 4).%Get(3).game, 5, "the next fourth is the later of the equal 0.5 s steps")
    Do $$$AssertEquals(..Games(##class(OcuRush.Engine.PlayThrough).Slowest(tSteps, 9)), "2,4,3,5,1", "fewer than n gives them all, in that order")
    Do $$$AssertEquals(tSteps.%Size(), 5, "the list given is not shortened")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Slowest([], 3).%Size(), 0, "no step gives none")
}

/// A click entry keeps the scene's <b>probe</b> (<b>{sent, completing, facts, read, settle, close, state, at}</b>) through <method>OcuRush.Engine.PlayThrough.Steps</method> and
/// <method>OcuRush.Engine.PlayThrough.Slowest</method>, and a scene with no probe gets none; <method>OcuRush.Engine.PlayThrough.FirstClick</method> gives the
/// <b>appliedSeconds</b> of the first scene played that has one, skips a scene with "", and gives "" for a game with no click. Built from records written here.
Method TestTheClickProbeAndEachGamesFirstClickAreReported()
{
    Set tProbe = {"sent": 0.02, "completing": 0.04, "facts": 0.093, "read": 0.129, "settle": 0.004, "close": 0.012, "state": 0.111, "at": "2026-12-03T10:11:12.123Z"}
    Set tRecord = {"days": [{"day": 1, "readySeconds": "", "scenes": [{"contentId": "late-a", "option": "wait", "appliedSeconds": ""}, {"contentId": "late-b", "option": "go", "appliedSeconds": 0.31, "probe": (tProbe)}, {"contentId": "late-c", "option": "go", "appliedSeconds": 0.12}]}, {"day": 2, "readySeconds": "", "scenes": [{"contentId": "late-d", "option": "wait", "appliedSeconds": 0.2, "probe": (tProbe)}]}]}
    Set tTally = ##class(OcuRush.Engine.PlayThrough).Tally()
    Do $$$AssertEquals(tTally.first.%Size(), 0, "a new tally lists no first click")
    Do ##class(OcuRush.Engine.PlayThrough).Steps(tRecord, 1, tTally.steps)
    Set tClicks = tTally.steps.clickToApplied
    Do $$$AssertEquals(tClicks.%Size(), 3, "the three applied scenes are steps")
    Do $$$AssertEquals(tClicks.%Get(0).probe.%ToJSON(), tProbe.%ToJSON(), "a scene with a probe keeps it on its step")
    Do $$$AssertEquals(tClicks.%Get(1).%IsDefined("probe"), 0, "a scene with no probe gets none")
    Do $$$AssertEquals(tClicks.%Get(2).probe.read, 0.129, "the probe's values are those of the scene")
    Do $$$AssertEquals($FNumber(tClicks.%Get(0).probe.settle, "", 3) _ "|" _ $FNumber(tClicks.%Get(0).probe.close, "", 3) _ "|" _ $FNumber(tClicks.%Get(0).probe.state, "", 3) _ "|" _ tClicks.%Get(0).probe.at, "0.004|0.012|0.111|2026-12-03T10:11:12.123Z", "with the parts of the state read and the time of the click's first call")
    Set tSlowest = ##class(OcuRush.Engine.PlayThrough).Slowest(tClicks, 2)
    Do $$$AssertEquals(tSlowest.%Get(0).scene, "late-b", "the slowest step is the 0.31 s one")
    Do $$$AssertEquals(tSlowest.%Get(0).probe.%ToJSON(), tProbe.%ToJSON(), "and carries its probe")
    Do $$$AssertEquals(tSlowest.%Get(1).scene, "late-d", "the next is the 0.2 s one")
    Do $$$AssertEquals(tSlowest.%Get(1).probe.%ToJSON(), tProbe.%ToJSON(), "and carries its probe too")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).FirstClick(tRecord), 0.31, "the first click is the first scene played that has seconds, the empty one skipped")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).FirstClick({"days": [{"day": 1, "scenes": []}, {"day": 2, "scenes": [{"contentId": "late-e", "appliedSeconds": 0.07}]}]}), 0.07, "an empty first day is skipped")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).FirstClick({"days": [{"day": 1, "scenes": [{"contentId": "late-a", "appliedSeconds": ""}]}]}), "", "a game with no applied click gives nothing")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).FirstClick({"days": []}), "", "a game with no day gives nothing")
}

/// An advance step keeps the day's <b>probe</b> (<b>{call, queue, scenes, reraised}</b>) through <method>OcuRush.Engine.PlayThrough.Steps</method> and
/// <method>OcuRush.Engine.PlayThrough.Slowest</method>, and a day with none gets none; a reset step's <b>settle</b> passes <method>OcuRush.Engine.PlayThrough.Slowest</method>;
/// <method>OcuRush.Engine.PlayThrough.AtSeconds</method> turns two call-log times 1.25 s apart into numbers that differ by 1.25 and a text that is no time into "";
/// <method>OcuRush.Engine.PlayThrough.ReraisedFaults</method> names the game and the day of each advance whose probe counts a <b>reraised</b> above 0 and no other;
/// <method>OcuRush.Engine.PlayThrough.QueueSeconds</method> and <method>OcuRush.Engine.PlayThrough.ClickAt</method> read call-log rows written here, with chosen times, and removed after. Built from records written here.
Method TestTheAdvanceProbeAndTheResetsSettleAreReported()
{
    Set tProbe = {"call": 0.31, "queue": 1.02, "scenes": 2, "reraised": 0}
    Set tAgain = {"call": 0.3, "queue": "", "scenes": 1, "reraised": 2}
    Set tRecord = {"days": [{"day": 1, "readySeconds": 1.6, "probe": (tProbe), "scenes": []}, {"day": 2, "readySeconds": 0.5, "scenes": []}, {"day": 3, "readySeconds": 2.4, "probe": (tAgain), "scenes": []}]}
    Set tTally = ##class(OcuRush.Engine.PlayThrough).Tally()
    Do ##class(OcuRush.Engine.PlayThrough).Steps(tRecord, 4, tTally.steps)
    Set tAdvances = tTally.steps.advanceToReady
    Do $$$AssertEquals(tAdvances.%Size(), 3, "the three days are steps")
    Do $$$AssertEquals(tAdvances.%Get(0).probe.%ToJSON(), tProbe.%ToJSON(), "a day with a probe keeps it on its advance step")
    Do $$$AssertEquals(tAdvances.%Get(1).%IsDefined("probe"), 0, "a day with no probe gets none")
    Set tSlowest = ##class(OcuRush.Engine.PlayThrough).Slowest(tAdvances, 2)
    Do $$$AssertEquals(tSlowest.%Get(0).day _ "|" _ tSlowest.%Get(0).probe.reraised, "3|2", "the slowest advance passes with its probe")
    Do $$$AssertEquals(tSlowest.%Get(1).probe.queue, 1.02, "and so does the next")
    Set tResets = [{"seconds": 0.4, "game": 1, "settle": 0}, {"seconds": 0.7, "game": 2, "settle": 2.9}]
    Set tSlowestResets = ##class(OcuRush.Engine.PlayThrough).Slowest(tResets, 2)
    Do $$$AssertEquals(tSlowestResets.%Get(0).game _ "|" _ tSlowestResets.%Get(0).settle, "2|2.9", "a reset step passes with its settle seconds")
    Set tEarlier = ##class(OcuRush.Engine.PlayThrough).AtSeconds("2026-12-03T10:11:11.125Z")
    Set tLater = ##class(OcuRush.Engine.PlayThrough).AtSeconds("2026-12-03T10:11:12.375Z")
    Do $$$AssertEquals($FNumber(tLater - tEarlier, "", 3), "1.250", "two call-log times 1.25 s apart differ by 1.25 s")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).AtSeconds("2026-12-04T00:00:00.000Z") - ##class(OcuRush.Engine.PlayThrough).AtSeconds("2026-12-03T23:59:59.500Z"), 0.5, "also across midnight")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).AtSeconds("not a time"), "", "a text that is no time gives nothing")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).AtSeconds(""), "", "and so does no text")
    Set tFaults = []
    Do ##class(OcuRush.Engine.PlayThrough).ReraisedFaults(tAdvances, tFaults)
    Do $$$AssertEquals(tFaults.%Size(), 1, "one advance of the three needed another advance")
    Do $$$AssertTrue((tFaults.%Get(0) [ "Day 3 of game 4"), "and the fault names its day and game: " _ tFaults.%Get(0))
    Set tNone = []
    Do ##class(OcuRush.Engine.PlayThrough).ReraisedFaults([{"seconds": 1, "game": 1, "day": 1}, {"seconds": 1, "game": 1, "day": 2, "probe": (tProbe)}], tNone)
    Do $$$AssertEquals(tNone.%Size(), 0, "a day with no probe or none advanced again is no fault")
    Set tMark = ##class(OcuRush.Store.CallLog).LastId()
    Do ..LogRow("GET", "/api/issues?uid=U0", "", 987655, 7, "2026-12-03T09:59:59.000Z")
    Set tRun = 987654
    Do ..LogRow("POST", "/api/runissueanalysis/U1", "S1", tRun, 7, "2026-12-03T10:00:00.000Z")
    Do ..LogRow("POST", "/api/runissueanalysis/U2", "S2", tRun, 7, "2026-12-03T10:00:01.000Z")
    Do ..LogRow("GET", "/api/issues?uid=U1", "", tRun, 7, "2026-12-03T10:00:00.300Z")
    Do ..LogRow("POST", "/api/runissueanalysis/U1", "S1", tRun, 7, "2026-12-03T10:00:05.000Z")
    Do ..LogRow("GET", "/api/issues?uid=U1", "S1", tRun, 7, "2026-12-03T10:00:09.000Z")
    Do ..LogRow("GET", "/api/issues?uid=U2", "S2", tRun, 7, "2026-12-03T10:00:01.100Z")
    Do ..LogRow("GET", "/api/issues?uid=U2", "", tRun, 7, "2026-12-03T10:00:01.400Z")
    Do ..LogRow("POST", "/api/runissueanalysis/U3", "S3", tRun, 8, "2026-12-03T10:00:00.000Z")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).QueueSeconds(tRun, 7, tMark), 1.4, "the queue wait is the last take-up less the first start, a repeated post and the reads with an event uid (a state read's settle, before and after the take-up) left out")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).QueueSeconds(tRun, 8, tMark), "", "an analysis that no scene process took up gives nothing")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).QueueSeconds(tRun, 9, tMark), "", "a day with no analysis gives nothing")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).QueueSeconds(tRun, 7, ##class(OcuRush.Store.CallLog).LastId()), "", "rows before the mark are not read")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).ClickAt(tMark), "2026-12-03T09:59:59.000Z", "a click's time is the At of the first call-log row after its mark")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).ClickAt(##class(OcuRush.Store.CallLog).LastId()), "", "no row after the mark gives nothing")
    Do ##class(OcuRush.Store.CallLog).RemoveAfter(tMark)
}

/// Writes one call-log row with the time <var>at</var>.
ClassMethod LogRow(method As %String, path As %String, eventUid As %String, run As %Integer, day As %Integer, at As %String)
{
    Set tRow = ##class(OcuRush.Store.CallLog).%New()
    Set tRow.Method = method, tRow.Path = path, tRow.Status = 200, tRow.Ms = 1, tRow.Run = run, tRow.Day = day, tRow.EventUid = eventUid, tRow.At = at
    Do tRow.%Save()
}

/// The <b>game</b> of each entry of <var>list</var> (a dynamic array of objects), comma separated.
ClassMethod Games(list As %DynamicArray) As %String
{
    Set tText = "", tIter = list.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tEntry.game
    }
    Return tText
}

/// A season, scene, day and option marked <b>literal</b> is listed as <b>{file, path}</b> in the loader's form (the file relative to the content
/// folder, the JSON path from <b>$</b> with 0-based indexes); a season with no such mark lists nothing. The season is a copy of the active one,
/// so the test changes no installed state.
Method TestEveryLiteralTextFieldIsListedWithItsFileAndPath()
{
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the active season is copied")
    Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Literal(tSeason).%Size(), 0, "no mark, nothing listed")
    Set tSeason.literal = 1
    Set tDay = tSeason.days.GetAt(2)
    Set tDay.literal = 1
    Set tScene = tSeason.sceneObjects.GetAt(1)
    Set tScene.literal = 1
    Set tOption = tScene.options.GetAt(2)
    Set tOption.literal = 1
    Set tList = ##class(OcuRush.Engine.PlayThrough).Literal(tSeason)
    Set tFile = tSeason.id _ "/season.json", tSceneFile = tSeason.id _ "/scenes/" _ tScene.id _ ".json"
    Do $$$AssertEquals(tList.%ToJSON(), [{"file": (tFile), "path": "$"}, {"file": (tFile), "path": "$.days[1]"}, {"file": (tSceneFile), "path": "$"}, {"file": (tSceneFile), "path": "$.options[1]"}].%ToJSON(), "each marked object is listed in the loader's form")
}

/// A design that gives the slip range <var>min</var> to <var>max</var> ("" for none).
ClassMethod RangeDesign(min As %String, max As %String) As OcuRush.Content.Design
{
    Set tDesign = ##class(OcuRush.Content.Design).%New()
    Set tDesign.slipsPerDayMin = min, tDesign.slipsPerDayMax = max
    Return tDesign
}

/// <method>OcuRush.Engine.PlayThrough.SlipFault</method> is "" for a day whose slips are in the design's range, ends included, and for a design with no range or with
/// only one end of it, and otherwise one sentence that names the day, the game, the date, the count and the range.
Method TestSlipFault()
{
    Set tCases = [
        {"name": "in the range", "min": 2, "max": 4, "count": 3, "fault": ""},
        {"name": "at the least", "min": 2, "max": 4, "count": 2, "fault": ""},
        {"name": "at the most", "min": 2, "max": 4, "count": 4, "fault": ""},
        {"name": "below", "min": 2, "max": 4, "count": 1, "fault": "Day 2 of game 7 (2026-12-15) had 1 slips; the design asks for 2 to 4."},
        {"name": "none", "min": 2, "max": 4, "count": 0, "fault": "Day 2 of game 7 (2026-12-15) had 0 slips; the design asks for 2 to 4."},
        {"name": "above", "min": 2, "max": 4, "count": 5, "fault": "Day 2 of game 7 (2026-12-15) had 5 slips; the design asks for 2 to 4."},
        {"name": "a range of zero to zero holds no slip", "min": 0, "max": 0, "count": 0, "fault": ""},
        {"name": "no range", "min": "", "max": "", "count": 9, "fault": ""},
        {"name": "the least only", "min": 2, "max": "", "count": 0, "fault": ""},
        {"name": "the most only", "min": "", "max": 4, "count": 9, "fault": ""}
    ]
    Set tIter = tCases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tFault = ##class(OcuRush.Engine.PlayThrough).SlipFault(..RangeDesign(tCase.min, tCase.max), 7, 2, "2026-12-15", tCase.count)
        Do $$$AssertEquals(tFault, tCase.fault, tCase.name)
    }
}

/// <method>OcuRush.Engine.PlayThrough.ThreeKindFault</method> names a day of a designed week (one with a slip range) whose scenes hold a
/// supplier, an expiry and a humidity scene, and no day with fewer kinds or a design with no range.
Method TestThreeKindFault()
{
    Set tText = "Day 2 of game 7 (2026-12-15) raised a late truck, an expiring lot and damp air together; a designed week keeps one of the three away."
    Set tCases = [
        {"name": "all three", "kinds": ["supplier", "expiry", "humidity"], "min": 2, "max": 4, "fault": (tText)},
        {"name": "all three in another order", "kinds": ["humidity", "supplier", "expiry"], "min": 2, "max": 4, "fault": (tText)},
        {"name": "all three and a second late truck scene", "kinds": ["supplier", "supplier", "expiry", "humidity"], "min": 0, "max": 9, "fault": (tText)},
        {"name": "a late truck and an expiring lot", "kinds": ["supplier", "expiry"], "min": 2, "max": 4, "fault": ""},
        {"name": "a late truck and damp air", "kinds": ["supplier", "humidity"], "min": 2, "max": 4, "fault": ""},
        {"name": "an expiring lot and damp air", "kinds": ["expiry", "humidity"], "min": 2, "max": 4, "fault": ""},
        {"name": "a late truck only", "kinds": ["supplier"], "min": 2, "max": 4, "fault": ""},
        {"name": "damp air only", "kinds": ["humidity"], "min": 2, "max": 4, "fault": ""},
        {"name": "none", "kinds": [], "min": 2, "max": 4, "fault": ""},
        {"name": "no range", "kinds": ["supplier", "expiry", "humidity"], "min": "", "max": "", "fault": ""},
        {"name": "the least only", "kinds": ["supplier", "expiry", "humidity"], "min": 2, "max": "", "fault": ""}
    ]
    Set tIter = tCases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tFault = ##class(OcuRush.Engine.PlayThrough).ThreeKindFault(..RangeDesign(tCase.min, tCase.max), 7, 2, "2026-12-15", tCase.kinds)
        Do $$$AssertEquals(tFault, tCase.fault, tCase.name)
    }
}

/// The stock of lots <var>lots</var> as the data API lists them: each entry is <b>{part, quantity, expires}</b>.
ClassMethod Stock(lots As %DynamicArray) As %DynamicArray
{
    Set tStock = [], tN = 0
    Set tIter = lots.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        Set tN = tN + 1
        Do tStock.%Push({"uid": ("lot-" _ tN), "productId": (tLot.part), "siteLocationId": "LOC-WARE-001", "quantity": (tLot.quantity), "expirationDate": (tLot.expires _ "T00:00:00Z")})
    }
    Return tStock
}

/// <method>OcuRush.Engine.PlayThrough.GoodLotFaults</method> gives no fault for a day that no lot crosses and for crossing parts that each have a good lot on the date (more than
/// 21 days to expiry, some quantity), and one fault for each crossing part that has none, in the order the parts first appear, a part named once however many of its lots cross.
Method TestGoodLotFaults()
{
    Set tDate = "2026-12-17"
    Set tStock = ..Stock([
        {"part": "PART011", "quantity": 287, "expires": "2027-01-07"},
        {"part": "PART011", "quantity": 500, "expires": "2027-02-01"},
        {"part": "PART012", "quantity": 250, "expires": "2027-01-08"},
        {"part": "PART012", "quantity": 0, "expires": "2027-03-01"},
        {"part": "PART013", "quantity": 40, "expires": "2027-01-07"}
    ])
    Set tCases = [
        {"name": "none crossing", "lots": [], "faults": []},
        {"name": "a part with a good lot", "lots": [{"item": "PART011"}], "faults": []},
        {"name": "a lot that expires after the line and holds stock is good", "lots": [{"item": "PART012"}], "faults": []},
        {"name": "one part without", "lots": [{"item": "PART011"}, {"item": "PART013"}], "faults": ["Day 4 of game 3 (2026-12-17): the part PART013 has a lot crossing the expiry line and no good lot left."]},
        {"name": "a part with no lot at all", "lots": [{"item": "PART099"}], "faults": ["Day 4 of game 3 (2026-12-17): the part PART099 has a lot crossing the expiry line and no good lot left."]},
        {"name": "each part without, named once", "lots": [{"item": "PART099"}, {"item": "PART013"}, {"item": "PART099"}], "faults": ["Day 4 of game 3 (2026-12-17): the part PART099 has a lot crossing the expiry line and no good lot left.", "Day 4 of game 3 (2026-12-17): the part PART013 has a lot crossing the expiry line and no good lot left."]}
    ]
    Set tIter = tCases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tFaults = ##class(OcuRush.Engine.PlayThrough).GoodLotFaults(tCase.lots, tStock, 3, 4, tDate)
        Do $$$AssertEquals(tFaults.%ToJSON(), tCase.faults.%ToJSON(), tCase.name)
    }
}

}
