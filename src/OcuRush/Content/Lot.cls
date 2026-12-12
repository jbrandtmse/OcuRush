/// One lot the season's design adds to the stock at day 0 (AD-4): the generator writes it to the product inventory as
/// <b>&lt;idPrefix&gt;-LOT-&lt;nnn&gt;</b>, numbered from 1 in the order of the design's lots, with the expiry time 09:00:00 and the unit Each. The schema
/// refuses unknown fields.
Class OcuRush.Content.Lot Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The uid of a kit part.
Property part As %String(MAXLEN = 64) [ Required ];

/// The uid of the kit location that holds the lot.
Property location As %String(MAXLEN = 64) [ Required ];

/// The units in the lot.
Property quantity As %Integer(MINVAL = 1) [ Required ];

/// The day the lot expires (ISO date), later than the season's day 0.
Property expires As %String(MAXLEN = 10) [ Required ];

}
