/// One designed demand-plan row of a season (AD-4): the generator writes it to the product's demand plan as
/// <b>&lt;idPrefix&gt;-DP-&lt;nnn&gt;</b>, numbered from 1 in the order of the design's forecasts, with the start time
/// 09:00:00 and the unit Each. The schema refuses unknown fields.
Class OcuRush.Content.Forecast Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The uid of a kit product.
Property product As %String(MAXLEN = 64) [ Required ];

/// The uid of a kit location.
Property location As %String(MAXLEN = 64) [ Required ];

/// The first day of the forecast (ISO date), later than the season's day 0.
Property start As %String(MAXLEN = 10) [ Required ];

/// The number of days the forecast covers.
Property days As %Integer(MINVAL = 1) [ Required ];

/// The forecast quantity.
Property quantity As %Integer(MINVAL = 1) [ Required ];

}
