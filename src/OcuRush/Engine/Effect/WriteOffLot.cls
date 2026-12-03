/// The verb <b>write-off-lot</b>: removes <b>share</b> percent of the event's lot from stock. The parameter is
/// of the type <b>percent</b> of the vocabulary, and the verb is allowed for the kind <b>expiry</b>. The ledger
/// accounting is added with the apply contract.
Class OcuRush.Engine.Effect.WriteOffLot Extends OcuRush.Engine.EffectVerb
{

Parameter VERB = "write-off-lot";

}
