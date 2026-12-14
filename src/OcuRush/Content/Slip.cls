/// The season's slip rule (AD-4, AD-14): a truck the design names in <b>lateTrucks</b> slips when its supplier's
/// on-time share is under <property>threshold</property>, and slips by <property>days</property> days. The schema
/// refuses unknown fields.
Class OcuRush.Content.Slip Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The on-time share (a whole percent) under which a named truck slips.
Property threshold As %Integer(MAXVAL = 100, MINVAL = 1) [ Required ];

/// How many days a slipped truck is put back, counted from its due day.
Property days As %Integer(MINVAL = 1) [ Required ];

}
