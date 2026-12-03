/// The game rules of a season (AD-4). The schema refuses unknown fields.
Class OcuRush.Content.Rules Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The most scenes one game day may produce.
Property maxScenesPerDay As %Integer(MINVAL = 1) [ Required ];

}
