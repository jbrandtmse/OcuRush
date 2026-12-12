/// The one list of what the install puts into the product's production: OcuRush's own items
/// (<b>items</b>) and settings on the product's items (<b>shipped</b>). A story that needs
/// another item or setting adds it here. <method>List</method> returns the list as a dynamic
/// object: <b>items</b> (each with name and className, and optionally poolSize, 1 when left out,
/// and settings, each with target, name and value) and <b>shipped</b> (each with item, target, name
/// and value, for an item the product already has). The pool of each item of <parameter>SEASONPOOLED</parameter> is
/// the season's: <method>List</method> sets it to <b>max(3, 2 * maxScenesPerDay)</b> (AD-15, U-50, U-136, U-138, measured in Story 6.2b: a choice holds its
/// <b>OcuRush Scene</b> job 5 to 10 s and its <b>OcuRush Choice</b> job about 5.5 s, both waiting, because the product's completion waits about 5 s before it
/// answers; a machine plays a day in about 2 s, so the choices of several days are in flight together, and with 6 jobs a Rush Week gate run had a click of
/// 1.286 s). Rush Week's <b>maxScenesPerDay</b> is 6 for pool size alone: no day raises more than three scenes, one of each kind, so the 6 changes nothing a player sees.
/// <b>OcuRush Entry</b> keeps one job,
/// the one that polls for decisions and weather calls. <b>OcuRush Weather</b> has two jobs, no adapter and no polling: <b>OcuRush Entry</b>
/// sends it the day's weather call and the forecast fetched ahead (AD-14). One job fetches at a time
/// (<parameter>OcuRush.Engine.Weather.FETCHLOCK</parameter>), so the other answers a reading.
/// <method>OcuRush.Product.Production.EnsureProductionItems</method> applies it.
Class OcuRush.Install.ProductionItems Extends OcuRush.Install.ListData
{

/// The item whose pool size is set from the season's most scenes in a day.
Parameter SCENEITEM = "OcuRush Scene";

/// The items whose pool size is the season's, comma separated: the scene process and the operation that completes a choice's
/// workflow.
Parameter SEASONPOOLED = "OcuRush Scene,OcuRush Choice";

/// The fewest jobs an item of <parameter>SEASONPOOLED</parameter> has.
Parameter SCENEPOOLMIN = 3;

/// The list, as <method>OcuRush.Install.ListData.List</method> reads it, with the pool size of each item of
/// <parameter>SEASONPOOLED</parameter> set to the larger of <parameter>SCENEPOOLMIN</parameter> and 2 * <var>maxScenes</var>, where
/// <var>maxScenes</var> is the active season's <b>rules.maxScenesPerDay</b> (0 when none is known).
ClassMethod List(maxScenes As %Integer = 0) As %DynamicObject
{
    Set tList = ##super()
    Set tIter = tList.items.%GetIterator()
    While tIter.%GetNext(, .tSpec) {
        If $ListFind($ListFromString(..#SEASONPOOLED), tSpec.name) Set tSpec.poolSize = $Select(2 * maxScenes > ..#SCENEPOOLMIN: 2 * maxScenes, 1: ..#SCENEPOOLMIN)
    }
    Return tList
}

/// The list for the active season: <method>List</method> with that season's <b>rules.maxScenesPerDay</b>, or with 0 when no
/// season is active.
ClassMethod ForActiveSeason() As %DynamicObject
{
    If ##class(OcuRush.Season.Active).Id() = "" Return ..List()
    $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
    Return ..List(tSeason.rules.maxScenesPerDay)
}

XData Items [ MimeType = application/json ]
{
{
  "items": [
    {"name": "OcuRush Workflow", "className": "EnsLib.Workflow.Operation", "poolSize": 1, "settings": [{"target": "Host", "name": "AutoCreateRole", "value": "1"}]},
    {"name": "OcuRush Scene", "className": "OcuRush.Production.SceneProcess", "poolSize": 3},
    {"name": "OcuRush Entry", "className": "OcuRush.Production.EntryService", "poolSize": 1},
    {"name": "OcuRush Choice", "className": "OcuRush.Production.ChoiceOperation", "poolSize": 3},
    {"name": "OcuRush Weather", "className": "OcuRush.Production.WeatherOperation", "poolSize": 2}
  ],
  "shipped": [
    {"item": "Queue Issue Analysis", "target": "Adapter", "name": "CallInterval", "value": "1"}
  ]
}
}

}
