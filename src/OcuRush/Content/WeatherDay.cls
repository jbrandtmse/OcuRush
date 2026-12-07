/// The recorded weather sample of one game day (AD-4): the day's date and the name of the sample file
/// (<b>content/weather/&lt;sample&gt;.json</b>) the game uses for it in recorded mode and when a live forecast fails. The schema refuses
/// unknown fields.
Class OcuRush.Content.WeatherDay Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The game day's date (ISO date).
Property date As %String(MAXLEN = 10) [ Required ];

/// The name of the sample, lowercase kebab-case; the file is <b>weather/&lt;sample&gt;.json</b>.
Property sample As %String(MAXLEN = 64) [ Required ];

}
