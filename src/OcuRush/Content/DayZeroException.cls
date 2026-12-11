/// One day-0 figure that the season's design may change from the kit's (AD-4): a figure of the closed vocabulary
/// <b>figures</b> of <class>OcuRush.Content.Vocabulary</class>, and in plain words why it moves. A figure that moves and is not listed fails the
/// day-0 test, and so does a listed figure that does not move. The schema refuses unknown fields.
Class OcuRush.Content.DayZeroException Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE = "because";

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The figure, one of the vocabulary's <b>figures</b>.
Property figure As %String(MAXLEN = 64) [ Required ];

/// Why the figure differs from the kit's. A narrative text: it holds no digit.
Property because As %String(MAXLEN = 1000) [ Required ];

}
