/// The forecast part of a recorded weather sample (AD-4): when the service updated and generated it, and its hourly periods. The schema
/// refuses unknown fields.
Class OcuRush.Content.WeatherProperties Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// When the service last updated the forecast, as the service wrote it.
Property updateTime As %String(MAXLEN = 32);

/// When the service generated the answer, as the service wrote it.
Property generatedAt As %String(MAXLEN = 32);

/// The hourly periods, in order.
Property periods As list Of OcuRush.Content.WeatherPeriod [ Required ];

}
