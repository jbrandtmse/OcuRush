/// The season's score rule (AD-4, AD-14; Story 3.4b, DW-108). A game's score is <property>start</property> plus the sum of the signed
/// <b>amount</b> of every ledger line the game wrote, on all four accounts the ledger holds (<b>sales</b>, <b>stock</b>, <b>fees</b>
/// and <b>purchases</b>): the unexpanded value of the business KPI <b>OcuRushLedger</b> (<class>OcuRush.Install.KpiDefinitions</class>),
/// to the cent. Each line is signed, so a sale adds its price and takes off the stock it sold at cost, a write-off or a donation takes
/// off the stock at cost, a fee takes off the fee, and a reorder's stock and purchase lines cancel and leave its fee: the score moves by
/// what the player's choices made or cost, at cost. The task-1 supplier KPI is shown beside the score and is not part of it. The only
/// constant is <property>start</property>; <method>OcuRush.Engine.Board.Score</method> applies the rule. The schema refuses unknown fields.
Class OcuRush.Content.Score Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 0;

/// The narrative properties, comma separated.
Parameter NARRATIVE;

/// 1 when a narrative text may hold <b>{slot}</b> names; 0 when braces are not allowed.
Parameter SLOTTED = 0;

/// The starting score, in whole dollars.
Property start As %Integer(MINVAL = 0) [ Required ];

}
