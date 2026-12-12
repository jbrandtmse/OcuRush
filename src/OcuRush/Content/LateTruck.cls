/// One truck the season's design names as able to run late (AD-4): the uid of a kit supply shipment that is in
/// transit, or of one of the design's own trucks (<b>&lt;idPrefix&gt;-SS-&lt;nnn&gt;</b>). Whether it slips is decided each day by the season's slip rule. The schema refuses unknown fields.
Class OcuRush.Content.LateTruck Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The uid of a kit supply shipment in transit, or of a designed truck.
Property shipment As %String(MAXLEN = 64) [ Required ];

}
