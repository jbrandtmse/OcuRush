/// One effect of an option: a verb from the vocabulary and its parameters. The parameters are flat, optional
/// properties here; the vocabulary says which ones each verb takes and of what type. The schema refuses
/// unknown fields.
Class OcuRush.Content.Effect Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The verb, from the vocabulary.
Property verb As %String(MAXLEN = 64) [ Required ];

/// A percentage of the event's lot (parameter type <b>percent</b>).
Property share As %Integer;

/// A percentage of the lot's unit price (parameter type <b>percent</b>).
Property price As %Integer;

/// A fee as a percentage of the cost of the event's truck (parameter type <b>percent</b>).
Property fee As %Integer;

}
