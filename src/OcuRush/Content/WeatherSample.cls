/// One recorded weather sample (AD-4, AD-6): the file <b>content/weather/&lt;name&gt;.json</b>, a trimmed National Weather Service
/// hourly forecast. It keeps the shape of the service's answer (<b>properties.periods</b>), so one parser reads a live answer and a
/// sample. <property>source</property> and <property>fetchedAt</property> say where and when it was fetched. The schema refuses unknown
/// fields.
Class OcuRush.Content.WeatherSample Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The address of the forecast the sample was fetched from.
Property source As %String(MAXLEN = 128) [ Required ];

/// When it was fetched: UTC, YYYY-MM-DDTHH:MM:SSZ.
Property fetchedAt As %String(MAXLEN = 20) [ Required ];

/// The point the forecast is for, rounded to 4 decimal places, written lat,lon.
Property coordinates As %String(MAXLEN = 32) [ Required ];

/// The forecast.
Property properties As OcuRush.Content.WeatherProperties [ Required ];

}
