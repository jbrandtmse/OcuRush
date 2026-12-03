/// The verb <b>sell-lot</b>: sells <b>share</b> percent of the event's lot at <b>price</b> percent of its unit
/// price. Both parameters are of the type <b>percent</b> of the vocabulary, and the verb is allowed for the
/// kind <b>expiry</b>. The ledger accounting is added with the apply contract.
Class OcuRush.Engine.Effect.SellLot Extends OcuRush.Engine.EffectVerb
{

Parameter VERB = "sell-lot";

}
