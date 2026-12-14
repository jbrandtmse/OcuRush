/// The one list of the game's custom objects and the cubes over them. <method>List</method> returns a
/// dynamic object: <b>objects</b> (each with <b>objectName</b>, <b>description</b> and <b>attributes</b>, each
/// attribute with <b>name</b>, <b>dataType</b>, <b>required</b> (0 or 1), <b>description</b> and, for a String,
/// <b>maxLength</b>) and <b>cubes</b> (the names of the cubes whose classes are under src/OcuRush/BI/Late/).
/// The product adds <b>uid</b>, <b>recordCreatedTime</b> and <b>lastUpdatedTime</b> to every object.
/// <method>OcuRush.Product.DataModel.EnsureCustomObjects</method> applies the objects.
///
/// The list is append-only. The product never removes a custom object and never changes or removes an
/// attribute, so an attribute that is listed stays as listed; a new attribute is added at the end of its
/// object, and the install adds it to an instance that has the object without it. Only <b>run</b>,
/// <b>day</b> and <b>gameDate</b> of every object and <b>kind</b> of RushEvent are required; every other attribute
/// is optional, because a required flag can never be relaxed.
/// There is no Boolean or DateTime attribute. A time is a String of 20 characters, ISO 8601 UTC with a Z.
/// A <b>payload</b> is JSON object text. Every <b>uid</b> starts <b>OCR-&lt;run&gt;-</b> and has at most 50 characters
/// (the product's own limit); a RushEvent's and a HumidityReading's is <b>OCR-&lt;run&gt;-D&lt;day&gt;-&lt;kind&gt;-&lt;seq&gt;</b> (AD-5).
Class OcuRush.Install.CustomObjects Extends OcuRush.Install.ListData
{

XData Items [ MimeType = application/json ]
{
{
  "objects": [
    {
      "objectName": "RushEvent",
      "description": "One supplier or expiry event of a game day; a KPI raises one issue per row.",
      "attributes": [
        {"name": "run", "dataType": "Integer", "required": 1, "description": "The game run number."},
        {"name": "day", "dataType": "Integer", "required": 1, "description": "The game day, counted from 1."},
        {"name": "gameDate", "dataType": "Date", "required": 1, "description": "The game date of the day."},
        {"name": "kind", "dataType": "String", "maxLength": 16, "required": 1, "description": "The event kind, supplier or expiry."},
        {"name": "payload", "dataType": "String", "maxLength": 32000, "required": 0, "description": "JSON object text with the event's details."}
      ]
    },
    {
      "objectName": "RushLedger",
      "description": "One line of the game's ledger, what a decision or its later consequence cost or earned.",
      "attributes": [
        {"name": "run", "dataType": "Integer", "required": 1, "description": "The game run number."},
        {"name": "day", "dataType": "Integer", "required": 1, "description": "The game day, counted from 1."},
        {"name": "gameDate", "dataType": "Date", "required": 1, "description": "The game date of the day."},
        {"name": "sceneId", "dataType": "String", "maxLength": 50, "required": 0, "description": "The scene whose decision caused the line."},
        {"name": "optionId", "dataType": "String", "maxLength": 64, "required": 0, "description": "The option that was chosen."},
        {"name": "verb", "dataType": "String", "maxLength": 32, "required": 0, "description": "The effect verb."},
        {"name": "account", "dataType": "String", "maxLength": 32, "required": 0, "description": "What the line counts toward on the board and in the score."},
        {"name": "amount", "dataType": "Numeric", "required": 0, "description": "Signed dollars, two decimals."},
        {"name": "units", "dataType": "Integer", "required": 0, "description": "Signed units."},
        {"name": "payload", "dataType": "String", "maxLength": 32000, "required": 0, "description": "JSON object text with the lots, the supplier, the item and the scheduled day of a consequence."}
      ]
    },
    {
      "objectName": "HumidityReading",
      "description": "The humidity of one game day, one row per run and day.",
      "attributes": [
        {"name": "run", "dataType": "Integer", "required": 1, "description": "The game run number."},
        {"name": "day", "dataType": "Integer", "required": 1, "description": "The game day, counted from 1."},
        {"name": "gameDate", "dataType": "Date", "required": 1, "description": "The game date of the day."},
        {"name": "peakHumidity", "dataType": "Integer", "required": 0, "description": "The day's highest relative humidity in percent."},
        {"name": "peakAt", "dataType": "String", "maxLength": 20, "required": 0, "description": "The forecast hour of the peak, ISO 8601 UTC."},
        {"name": "fetchedAt", "dataType": "String", "maxLength": 20, "required": 0, "description": "When the forecast was fetched, ISO 8601 UTC."},
        {"name": "mode", "dataType": "String", "maxLength": 16, "required": 0, "description": "live or recorded."},
        {"name": "source", "dataType": "String", "maxLength": 128, "required": 0, "description": "Where the forecast came from."},
        {"name": "payload", "dataType": "String", "maxLength": 32000, "required": 0, "description": "JSON object text with the hourly series, the rounded coordinates and a fallback reason."}
      ]
    }
  ],
  "cubes": ["OcuRushEventCube", "OcuRushLedgerCube", "OcuRushHumidityCube"]
}
}

}
