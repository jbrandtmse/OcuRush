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

/// A percentage of the lot's unit cost (parameter type <b>percent</b>).
Property price As %Integer;

/// A fee as a percentage of the cost of the event's truck or lot (parameter type <b>percent</b>).
Property fee As %Integer;

/// A later effect's delay in game days (parameter type <b>days</b>): the effect is not applied when the choice is carried out, but in the phase 1 of the day this
/// many days after the decision's day (Story 3.4). Only the verbs of the vocabulary's <b>later</b> entry take it, and then with <b>overnight</b>.
Property after As %Integer;

/// The most characters of a later effect's overnight line, before and after its slots are filled: the loader refuses a longer line, and
/// <class>OcuRush.Engine.Composer</class> refuses a filled line over it.
Parameter OVERNIGHTMAX = 512;

/// A later effect's overnight line: the plain words the overnight summary shows when the effect was applied, with <b>{slot}</b> names of the vocabulary's <b>later</b> entry.
/// It holds no digit, since every figure fills a slot, and at most <parameter>OVERNIGHTMAX</parameter> characters.
Property overnight As %String(MAXLEN = 1000);

}
