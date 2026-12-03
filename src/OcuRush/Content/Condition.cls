/// One condition of a trigger: a name from the vocabulary and its integer value. The schema refuses unknown
/// fields.
Class OcuRush.Content.Condition Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The condition's name, from the vocabulary.
Property condition As %String(MAXLEN = 64) [ Required ];

/// The condition's value.
Property value As %Integer(MINVAL = 0) [ Required ];

}
