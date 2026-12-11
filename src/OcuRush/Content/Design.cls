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

/// The trucks the season adds, with their purchase orders, in the order the generator numbers them.
Property trucks As list Of OcuRush.Content.Truck;

/// The lots the season adds to the stock at day 0, in the order the generator numbers them.
Property lots As list Of OcuRush.Content.Lot;

/// The trucks that may run late, each decided by the slip rule: a kit truck in transit or one of the season's own <property>trucks</property>. The
/// generator writes no row for them.
Property lateTrucks As list Of OcuRush.Content.LateTruck;

/// The day-0 figures the season changes from the kit's, each with its reason. A season that adds a lot changes the stock figures.
Property exceptions As list Of OcuRush.Content.DayZeroException;

/// The fewest trucks that slip on each game day. With <property>slipsPerDayMax</property> it makes the play-through check each day of a game; a season that
/// names neither is not checked.
Property slipsPerDayMin As %Integer(MINVAL = 0);

/// The most trucks that slip on each game day.
Property slipsPerDayMax As %Integer(MINVAL = 0);

/// The recorded weather sample of each game day (AD-4), by date. A season with no entry has no humidity reading.
Property weather As list Of OcuRush.Content.WeatherDay;

}
