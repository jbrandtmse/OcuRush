/// The verb <b>donate-lot</b>: gives <b>share</b> percent of the event's lot to a food bank. It is <b>write-off-lot</b> under its own
/// verb: the units leave stock, valued at cost, in one <b>stock</b> line, and no money comes in.
Class OcuRush.Engine.Effect.DonateLot Extends OcuRush.Engine.Effect.WriteOffLot
{

Parameter VERB = "donate-lot";

}
