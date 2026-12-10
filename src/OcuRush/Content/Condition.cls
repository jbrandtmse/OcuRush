/// One condition of a trigger: a name from the vocabulary and, as the vocabulary's <b>takes</b> says, its integer value or the id of an option. The
/// schema refuses unknown fields.
Class OcuRush.Content.Condition Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The condition's name, from the vocabulary.
Property condition As %String(MAXLEN = 64) [ Required ];

/// The condition's value. The loader requires it for every condition that takes a value, and refuses it for one that takes an option.
Property value As %Integer(MINVAL = 0);

/// The id of the option the condition names. The loader requires it for every condition that takes an option, and refuses it for one that takes a
/// value.
Property option As %String(MAXLEN = 64);

}
