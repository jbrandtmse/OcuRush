/// The trigger of a scene (AD-16): one event kind and the conditions an event must meet. The schema refuses
/// unknown fields.
Class OcuRush.Content.Trigger Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The event kind, from the vocabulary.
Property kind As %String(MAXLEN = 64) [ Required ];

/// The conditions, all of which must hold; none means every event of the kind.
Property when As list Of OcuRush.Content.Condition;

}
