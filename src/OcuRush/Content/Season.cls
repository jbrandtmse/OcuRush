/// A season: the content of <b>season.json</b> (AD-4, AD-6). It names the days, the generator's design, the game
/// rules and the scenes in their declared order. The loaded copy also holds the scenes themselves in
/// <property>sceneObjects</property>, in the order of <property>scenes</property>, and the recorded weather samples the design names in
/// <property>sampleObjects</property>. The schema refuses unknown fields.
/// The loader's text checks read <parameter>NARRATIVE</parameter> and <parameter>SLOTTED</parameter>.
Class OcuRush.Content.Season Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE = "title";

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The season's id; it equals the name of the season's folder.
Property id As %String(MAXLEN = 64) [ Required ];

/// The season's title.
Property title As %String(MAXLEN = 1000) [ Required ];

/// True when <property>title</property> may hold digits.
Property literal As %Boolean;

/// The date of day 0, the starting state (ISO date).
Property dayZero As %String(MAXLEN = 10) [ Required ];

/// The days after day 0, in order. The number of days is the length of this list.
Property days As list Of OcuRush.Content.Day [ Required ];

/// The generator's design.
Property design As OcuRush.Content.Design [ Required ];

/// The game rules.
Property rules As OcuRush.Content.Rules [ Required ];

/// The ids of the season's scenes in their declared order.
Property scenes As list Of %String(MAXLEN = 64) [ Required ];

/// The loaded scenes, in the order of <property>scenes</property>. Not part of the JSON file.
Property sceneObjects As list Of OcuRush.Content.Scene(%JSONINCLUDE = "NONE");

/// The loaded weather samples, by sample name (the names <b>design.weather</b> lists). Not part of the JSON file.
Property sampleObjects As array Of OcuRush.Content.WeatherSample(%JSONINCLUDE = "NONE");

}
