/// A double of <class>OcuRush.Engine.PlayThrough</class> that plays a scripted world instead of the product, so that a test runs the engine's own
/// <method>OcuRush.Engine.PlayThrough.Search</method>, <method>OcuRush.Engine.PlayThrough.Target</method>, <method>OcuRush.Engine.PlayThrough.Pick</method> and
/// <method>OcuRush.Engine.Scenes.Choose</method> with no instance. It overrides <method>Game</method> only. The world is the process-private global
/// <b>^||OcuRush.Test.Tree</b>, the JSON text of <b>{scenes: [a scene file, ...], days: [[{kind, facts}, ...], ...]}</b> (<method>SetTree</method>): the scenes of the season in declared order
/// and, for each game day, the events that occur on it, which do not depend on any choice. In a game each event becomes the scene
/// <method>OcuRush.Engine.Scenes.Choose</method> gives it with the options the game took on earlier days, and the option taken is <method>OcuRush.Engine.PlayThrough.Take</method>'s; the record has
/// the shape <method>OcuRush.Engine.PlayThrough.Gather</method> reads, with every decision <b>applied</b>. It calls nothing of the product. This class has no tests of its own.
Class OcuRush.Test.PlayThroughTreeDouble Extends OcuRush.Engine.PlayThrough
{

/// Sets the world of this process: <var>scenes</var> a dynamic array of <class>OcuRush.Content.Scene</class> objects (as <b>OcuRush.Test.PlayThroughRule.Scene</b> makes them) and
/// <var>days</var> a dynamic array of dynamic arrays of <b>{kind, facts}</b>.
ClassMethod SetTree(scenes As %ListOfObjects, days As %DynamicArray)
{
    Set tList = []
    For i = 1:1:scenes.Count() {
        $$$ThrowOnError(scenes.GetAt(i).%JSONExportToString(.tJSON))
        Do tList.%Push({}.%FromJSON(tJSON))
    }
    Set ^||OcuRush.Test.Tree = {"scenes": (tList), "days": (days)}.%ToJSON()
}

/// Forgets the world of this process.
ClassMethod KillTree()
{
    Kill ^||OcuRush.Test.Tree
}

/// Plays one game of the world: each day's events in order, each becoming a scene and taking an option. Returns OK; a fault (an event that no scene matches) is in the record's <b>fault</b> and the
/// error.
ClassMethod Game(ByRef coverage As %DynamicObject, Output record As %DynamicObject, wanted As %DynamicObject = "") As %Status
{
    Set record = {"run": 1, "days": [], "rows": {}, "fault": "", "differences": "", "resetSeconds": 0, "advance": [], "click": [], "later": [], "score": "", "wanted": (wanted), "used": {}}
    Set tTree = {}.%FromJSON(^||OcuRush.Test.Tree)
    Set tScenes = ##class(%Library.ListOfObjects).%New()
    Set tIter = tTree.scenes.%GetIterator()
    While tIter.%GetNext(, .tJSON) {
        Set tScene = ##class(OcuRush.Content.Scene).%New()
        $$$ThrowOnError(tScene.%JSONImport(tJSON.%ToJSON()))
        Do tScenes.Insert(tScene)
    }
    Set tEarlier = {}
    Set tDays = tTree.days.%GetIterator()
    While tDays.%GetNext(.tIndex, .tDayEvents) {
        Set tDay = tIndex + 1
        Set tDayRecord = {"day": (tDay), "readySeconds": 0, "scenes": []}
        Do record.days.%Push(tDayRecord)
        Set tToday = {}
        Set tEventIter = tDayEvents.%GetIterator()
        While tEventIter.%GetNext(.tN, .tEvent) {
            Set tContentId = ##class(OcuRush.Engine.Scenes).Choose(tEvent.kind, tEvent.facts, tDay, tScenes, tEarlier)
            If tContentId = "" {
                Set record.fault = "The event " _ (tN + 1) _ " of day " _ tDay _ " matches no scene."
                Return $$$ERROR($$$GeneralError, record.fault)
            }
            Set tOptionIds = []
            For i = 1:1:tScenes.Count() {
                If tScenes.GetAt(i).id '= tContentId Continue
                For j = 1:1:tScenes.GetAt(i).options.Count() {
                    Do tOptionIds.%Push(tScenes.GetAt(i).options.GetAt(j).id)
                }
            }
            Set tChosen = ..Take(tContentId, tOptionIds, .coverage, record)
            Do tToday.%Set(tChosen, 1, "number")
            Do tDayRecord.scenes.%Push({"sceneId": ("T-D" _ tDay _ "-" _ tN), "contentId": (tContentId), "kind": (tEvent.kind), "facts": (tEvent.facts), "option": (tChosen), "status": "applied"})
        }
        Set tTodayIter = tToday.%GetIterator()
        While tTodayIter.%GetNext(.tOption) {
            Do tEarlier.%Set(tOption, 1, "number")
        }
    }
    Return $$$OK
}

}
