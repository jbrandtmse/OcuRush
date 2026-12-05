/// Pins the pure rules of the play-through (AD-7, AD-16, AD-17): <method>OcuRush.Engine.PlayThrough.Pick</method> takes the option taken
/// least so far, <method>OcuRush.Engine.PlayThrough.Unreachable</method> explains a scene no played event became with
/// <method>OcuRush.Engine.Scenes.Choose</method> alone, and <method>OcuRush.Engine.PlayThrough.Timing</method> with
/// <method>OcuRush.Engine.PlayThrough.Over</method> put a timing past twice its target over its limit, and
/// <method>OcuRush.Engine.PlayThrough.Literal</method> lists the text fields marked literal. It changes nothing; only the literal test reads
/// the active season, as a copy.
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

/// An expiry event of <var>units</var> units on game day <var>day</var> that became the content scene <var>contentId</var>.
ClassMethod Event(units As %Integer, day As %Integer, contentId As %String) As %DynamicObject
{
    Return {"kind": "expiry", "facts": {"units": (units)}, "day": (day), "contentId": (contentId)}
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

}
