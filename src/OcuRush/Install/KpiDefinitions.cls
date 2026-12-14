/// The one list of OcuRush's KPI definitions: <method>List</method> returns a dynamic object whose <b>kpis</b> holds the
/// issue-raising ones, one per event kind (AD-2), as an array of <b>{"kind", "definition"}</b>, <b>kind</b> being the event kind a
/// scene's trigger names and <b>definition</b> the body of the product's KPI definition API
/// (<b>POST /api/SC/scbi/v1/kpi/definitions</b>). The <b>deepseeKpiSpec.cube</b> of a <b>kpis</b> definition is the cube whose listing table
/// the service user must read (<method>OcuRush.Product.Security.EnsureKpiListingAccess</method>).
/// <method>OcuRush.Install.Installer.EnsureKpis</method> applies the definitions of the kinds a season's scenes use. The one of the kind <b>humidity</b>, <b>OcuRushHumidity</b>
/// over <b>OcuRushHumidityCube</b>, lists no condition: <method>ForKind</method> builds it from the season's damp-air line.
/// <b>business</b> is an array of <b>{"task", "definition"}</b>: the KPIs that raise no issue (<b>issueKpi</b> false), made for every season,
/// <b>task</b> being the name <method>ForTask</method> finds them by. The entry <b>supplier-on-time</b> is task 1's KPI: the share of each
/// supplier's delivered supply shipments that arrived no more than 8 hours after the requested time, over the product's
/// <b>SupplyShipmentCube</b>, expanded by the <b>supplier</b> dimension. Its base counts delivered shipments only, since the product computes the arrival
/// category of a shipment still in transit from the real clock. Its condition holds no <b>%NOT</b>, which the product answers with 500.
/// The entry <b>ledger</b> (Story 3.4b) is the sum of the signed <b>Amount</b> of OcuRush's ledger cube <b>OcuRushLedgerCube</b>, which the season's score and the day's board
/// read, expandable by the <b>account</b> and <b>day</b> dimensions. It holds no <b>kpiConditions</b> key: the product drops an empty list, so a definition that held one would read as changed on every
/// activation.
/// An entry of either list may carry <b>"realClock": true</b>, beside its <b>kind</b> or <b>task</b> and its <b>definition</b> (never inside the definition, which goes to the product as it is): the KPI's value counts something the product
/// works out from the real clock, so that "What is real here" shows the value with the real date it was computed (<method>OcuRush.Engine.Composer.ClockMarked</method>). No entry has the mark today: the entries that
/// count arrival categories count delivered shipments only, so their value does not move with the real clock.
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
    },
    {
      "kind": "supplier",
      "definition": {
        "name": "OcuRushSupplierLate",
        "label": "OcuRush late-truck events",
        "description": "Raises one issue per late-truck event of an OcuRush game.",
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
          "kpiConditions": ["[Kind].[H1].[Kind].&[supplier]"]
        }
      }
    },
    {
      "kind": "humidity",
      "definition": {
        "name": "OcuRushHumidity",
        "label": "OcuRush damp-air readings",
        "description": "Raises one issue per daily humidity reading of an OcuRush game that reaches the season's damp-air line.",
        "type": "DeepSee",
        "baseObject": "HumidityReading",
        "status": "Active",
        "watchingThreshold": 0,
        "warningThreshold": 1,
        "issueKpi": true,
        "defaultIssueSeverity": 2,
        "analysisService": "OcuRush Scene",
        "deepseeKpiSpec": {
          "namespace": "SC",
          "cube": "OcuRushHumidityCube",
          "kpiMeasure": "%COUNT",
          "valueType": "raw",
          "kpiConditions": []
        }
      }
    }
  ],
  "business": [
    {
      "task": "supplier-on-time",
      "definition": {
        "name": "OcuRushSupplierOnTime",
        "label": "OcuRush supplier on-time delivery",
        "description": "Share of each supplier's delivered supply shipments that arrived no more than 8 hours after the requested time.",
        "type": "DeepSee",
        "baseObject": "SupplyShipment",
        "status": "Active",
        "issueKpi": false,
        "deepseeKpiSpec": {
          "namespace": "SC",
          "cube": "SupplyShipmentCube",
          "kpiMeasure": "%COUNT",
          "valueType": "percentage",
          "kpiConditions": ["{[actualVsRequestedDelivery].[H1].[status].&[Early],[actualVsRequestedDelivery].[H1].[status].&[OnTime]}"],
          "baseConditions": ["[actualTimeOfArrival].[H1].[value].&[Delivered]"],
          "kpiDimensions": [
            {"name": "supplier", "label": "Supplier", "cubeDimension": "[supplier].[H1].[name]"}
          ]
        }
      }
    },
    {
      "task": "ledger",
      "definition": {
        "name": "OcuRushLedger",
        "label": "OcuRush ledger",
        "description": "Sum of the signed dollar amounts of the ledger lines of an OcuRush game, by account and by game day.",
        "type": "DeepSee",
        "baseObject": "RushLedger",
        "status": "Active",
        "issueKpi": false,
        "deepseeKpiSpec": {
          "namespace": "SC",
          "cube": "OcuRushLedgerCube",
          "kpiMeasure": "Amount",
          "valueType": "raw",
          "kpiDimensions": [
            {"name": "account", "label": "Account", "cubeDimension": "[Account].[H1].[Account]"},
            {"name": "day", "label": "Game day", "cubeDimension": "[Day].[H1].[Day]"}
          ]
        }
      }
    }
  ]
}
}

/// The definition of the event kind <var>kind</var> as a dynamic object, or "" when the list has none. The definition of the kind <b>humidity</b> holds no condition in
/// the list, since its condition comes from the season's damp-air line: when <var>rules</var> (the season's <class>OcuRush.Content.Rules</class>) is given, its
/// <b>kpiConditions</b> is the one condition <method>OcuRush.Engine.Humidity.Condition</method> makes of <b>rules.humidity.threshold</b>, and a season
/// with no <b>rules.humidity</b> is an error that says so. Any other kind is returned as the list gives it.
ClassMethod ForKind(kind As %String, rules = "") As %DynamicObject
{
    Set tIter = ..List().kpis.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If tEntry.kind '= kind Continue
        If (kind = "humidity") && $IsObject(rules) {
            If '$IsObject(rules.humidity) {
                $$$ThrowStatus($$$ERROR($$$GeneralError, "The season has no damp-air rule in rules.humidity, so the KPI " _ tEntry.definition.name _ " has no condition."))
            }
            Set tEntry.definition.deepseeKpiSpec.kpiConditions = [(##class(OcuRush.Engine.Humidity).Condition(rules.humidity.threshold))]
        }
        Return tEntry.definition
    }
    Return ""
}

/// The definition of the business KPI <var>task</var> as a dynamic object, or "" when the list has none.
ClassMethod ForTask(task As %String) As %DynamicObject
{
    Set tIter = ..List().business.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If tEntry.task = task Return tEntry.definition
    }
    Return ""
}

/// The definition of the business KPI <var>task</var> as <method>ForTask</method> gives it. Throws a status that names the task when the list has none. The engine reads its
/// business KPIs through this method.
ClassMethod Require(task As %String) As %DynamicObject
{
    Set tDefinition = ..ForTask(task)
    If '$IsObject(tDefinition) {
        $$$ThrowStatus($$$ERROR($$$GeneralError, $CLASSNAME() _ " lists no business KPI for the task " _ task _ "."))
    }
    Return tDefinition
}

}
