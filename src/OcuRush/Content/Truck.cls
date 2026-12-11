/// One truck the season's design adds (AD-4): the generator writes it as a supply shipment <b>&lt;idPrefix&gt;-SS-&lt;nnn&gt;</b>
/// in transit, with one line <b>&lt;idPrefix&gt;-SS-&lt;nnn&gt;-10</b> for its part, and the purchase order
/// <b>&lt;idPrefix&gt;-PO-&lt;nnn&gt;</b> with one line <b>&lt;idPrefix&gt;-PO-&lt;nnn&gt;-10</b> that the supplier's scenes act on. It is numbered from 1 in the order of
/// the design's trucks. The schema refuses unknown fields.
Class OcuRush.Content.Truck Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The uid of a kit supplier.
Property supplier As %String(MAXLEN = 64) [ Required ];

/// The uid of a kit carrier.
Property carrier As %String(MAXLEN = 64) [ Required ];

/// The uid of the kit location the truck delivers to.
Property location As %String(MAXLEN = 64) [ Required ];

/// The day the truck is due (ISO date), later than the season's day 0.
Property eta As %String(MAXLEN = 10) [ Required ];

/// The uid of the kit part the truck carries.
Property part As %String(MAXLEN = 64) [ Required ];

/// The units on the truck.
Property quantity As %Integer(MINVAL = 1) [ Required ];

}
