/// The one list of the issue-raising KPI definitions, one per event kind (AD-2): <method>List</method> returns a
/// dynamic object whose <b>kpis</b> is an array of <b>{"kind", "definition"}</b>, <b>kind</b> being the event kind a
/// scene's trigger names and <b>definition</b> the body of the product's KPI definition API
/// (<b>POST /api/SC/scbi/v1/kpi/definitions</b>). A definition's <b>deepseeKpiSpec.cube</b> is the cube whose listing table
/// the service user must read (<method>OcuRush.Product.Security.EnsureKpiListingAccess</method>).
/// <method>OcuRush.Install.Installer.EnsureKpis</method> applies the definitions of the kinds a season's scenes use.
/// <b>analysisService</b> names the production item that analyzes the KPI's issues (<b>OcuRush Scene</b>); the product starts no analysis for a KPI that names none.
/// A boolean is a JSON boolean: the product refuses the number 1 for <b>issueKpi</b>. A description holds no
/// characters the product refuses (a plain sentence is safe).
Class OcuRush.Install.KpiDefinitions Extends OcuRush.Install.ListData
{

XData Items [ MimeType = application/json ]
{
{
  "kpis": [
    {
      "kind": "expiry",
      "definition": {
        "name": "OcuRushExpiry",
        "label": "OcuRush expiry events",
        "description": "Raises one issue per expiry event of an OcuRush game.",
        "type": "DeepSee",
        "baseObject": "RushEvent",
        "status": "Active",
        "watchingThreshold": 0,
        "warningThreshold": 1,
        "issueKpi": true,
        "defaultIssueSeverity": 2,
        "analysisService": "OcuRush Scene",
        "deepseeKpiSpec": {
          "namespace": "SC",
          "cube": "OcuRushEventCube",
          "kpiMeasure": "%COUNT",
          "valueType": "raw",
          "kpiConditions": ["[Kind].[H1].[Kind].&[expiry]"]
        }
      }
    }
  ]
}
}

/// The definition of the event kind <var>kind</var> as a dynamic object, or "" when the list has none.
ClassMethod ForKind(kind As %String) As %DynamicObject
{
    Set tIter = ..List().kpis.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If tEntry.kind = kind Return tEntry.definition
    }
    Return ""
}

}
