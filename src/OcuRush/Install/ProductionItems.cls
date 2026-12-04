/// The one list of what the install puts into the product's production: OcuRush's own items
/// (<b>items</b>) and settings on the product's items (<b>shipped</b>). A story that needs
/// another item or setting adds it here. <method>List</method> returns the list as a dynamic
/// object: <b>items</b> (each with name and className, and optionally poolSize, 1 when left out,
/// and settings, each with target, name and value) and <b>shipped</b> (each with item, target, name
/// and value, for an item the product already has). The pool of the item <parameter>SCENEITEM</parameter> is
/// the season's: <method>List</method> sets it to <b>max(3, maxScenesPerDay + 1)</b> (AD-15).
/// <method>OcuRush.Product.Production.EnsureProductionItems</method> applies it.
Class OcuRush.Install.ProductionItems Extends OcuRush.Install.ListData
{

/// The item whose pool size is set from the season's most scenes in a day.
Parameter SCENEITEM = "OcuRush Scene";

/// The fewest jobs the item <parameter>SCENEITEM</parameter> has.
Parameter SCENEPOOLMIN = 3;

/// The list, as <method>OcuRush.Install.ListData.List</method> reads it, with the pool size of the item
/// <parameter>SCENEITEM</parameter> set to the larger of <parameter>SCENEPOOLMIN</parameter> and <var>maxScenes</var> + 1, where
/// <var>maxScenes</var> is the active season's <b>rules.maxScenesPerDay</b> (0 when none is known).
ClassMethod List(maxScenes As %Integer = 0) As %DynamicObject
{
    Set tList = ##super()
    Set tIter = tList.items.%GetIterator()
    While tIter.%GetNext(, .tSpec) {
        If tSpec.name = ..#SCENEITEM Set tSpec.poolSize = $Select(maxScenes + 1 > ..#SCENEPOOLMIN: maxScenes + 1, 1: ..#SCENEPOOLMIN)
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
    {"name": "OcuRush Scene", "className": "OcuRush.Production.SceneProcess", "poolSize": 3}
  ],
  "shipped": [
    {"item": "Queue Issue Analysis", "target": "Adapter", "name": "CallInterval", "value": "1"}
  ]
}
}

}
