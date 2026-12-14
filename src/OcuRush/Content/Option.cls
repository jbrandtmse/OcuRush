/// One option of a scene: what the player can choose and what the choice does. The schema refuses unknown
/// fields. The texts may hold <b>{slot}</b> names of the scene's kind.
Class OcuRush.Content.Option Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE = "label,outcome";

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 1;

/// The option's id, unique in the season.
Property id As %String(MAXLEN = 64) [ Required ];

/// The option's label as the player reads it.
Property label As %String(MAXLEN = 1000) [ Required ];

/// What happened after the player chose it.
Property outcome As %String(MAXLEN = 1000) [ Required ];

/// True when the narrative texts of the option may hold digits.
Property literal As %Boolean;

/// What the option does; none means it changes nothing.
Property effects As list Of OcuRush.Content.Effect;

}
