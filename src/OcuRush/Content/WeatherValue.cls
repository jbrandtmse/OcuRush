/// A measured value of a recorded weather sample (AD-4): its unit and a whole percent. The schema refuses unknown fields.
Class OcuRush.Content.WeatherValue Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The unit code, as the service wrote it.
Property unitCode As %String(MAXLEN = 32) [ Required ];

/// The value, a whole percent.
Property value As %Integer(MAXVAL = 100, MINVAL = 0) [ Required ];

}
