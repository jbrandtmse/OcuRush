/// The game rules of a season (AD-4). The schema refuses unknown fields.
Class OcuRush.Content.Rules Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The most scenes one game day may produce.
Property maxScenesPerDay As %Integer(MINVAL = 1) [ Required ];

/// The slip rule for the trucks the design names in <b>lateTrucks</b>. Absent: no truck slips.
Property slip As OcuRush.Content.Slip;

/// The damp-air rule: the humidity peak that makes a day damp and the parts damp air spoils. Absent: no humidity scene may be listed.
Property humidity As OcuRush.Content.Humidity;

/// The score rule: the starting score the season's score counts up from (<class>OcuRush.Content.Score</class>). A season that lists scenes needs it.
Property score As OcuRush.Content.Score;

}
