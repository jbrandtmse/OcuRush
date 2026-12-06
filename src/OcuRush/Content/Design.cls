/// The generator's design of a season (AD-4): what the season generator reads, as JSON. The schema refuses
/// unknown fields.
Class OcuRush.Content.Design Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The generator's seed.
Property seed As %Integer(MINVAL = 0) [ Required ];

/// The prefix of the ids the generator makes: two to four uppercase letters, not <b>OCR</b>.
Property idPrefix As %String(MAXLEN = 4) [ Required ];

/// The designed demand-plan rows, in the order the generator numbers them.
Property forecasts As list Of OcuRush.Content.Forecast;

/// The in-transit trucks of the kit that may run late, each decided by the slip rule. The generator writes no row
/// for them.
Property lateTrucks As list Of OcuRush.Content.LateTruck;

/// The recorded weather sample of each game day (AD-4), by date. A season with no entry makes no weather call and has no humidity
/// reading.
Property weather As list Of OcuRush.Content.WeatherDay;

}
