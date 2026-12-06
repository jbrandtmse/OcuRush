/// One hourly period of a recorded weather sample (AD-4): its start and end time with an offset, and the relative humidity. The schema
/// refuses unknown fields.
Class OcuRush.Content.WeatherPeriod Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The period's number in the forecast.
Property number As %Integer(MINVAL = 1);

/// The start of the hour, YYYY-MM-DDTHH:MM:SS+HH:MM.
Property startTime As %String(MAXLEN = 25) [ Required ];

/// The end of the hour, YYYY-MM-DDTHH:MM:SS+HH:MM.
Property endTime As %String(MAXLEN = 25) [ Required ];

/// The relative humidity of the hour.
Property relativeHumidity As OcuRush.Content.WeatherValue [ Required ];

}
