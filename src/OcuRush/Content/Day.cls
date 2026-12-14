/// One game day of a season: its date and its label (AD-4). The schema refuses unknown fields.
Class OcuRush.Content.Day Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE = "label";

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The day's game date (ISO date).
Property date As %String(MAXLEN = 10) [ Required ];

/// The day's name as the player reads it.
Property label As %String(MAXLEN = 1000) [ Required ];

/// True when <property>label</property> may hold digits.
Property literal As %Boolean;

}
