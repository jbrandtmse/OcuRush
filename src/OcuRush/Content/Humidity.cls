/// The season's damp-air rule (AD-4, AD-14): a day's humidity reading is damp when its peak is at or above
/// <property>threshold</property>, and damp air spoils the parts in <property>items</property>. The threshold is at least 77, because the product
/// refuses a KPI condition over 512 characters and the member set from 77 to 100 is the longest that fits. The schema refuses unknown fields.
Class OcuRush.Content.Humidity Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The peak humidity (a whole percent) at or above which a day is damp.
Property threshold As %Integer(MAXVAL = 100, MINVAL = 77) [ Required ];

/// The uids of the parts that damp air spoils.
Property items As list Of %String(MAXLEN = 32) [ Required ];

}
