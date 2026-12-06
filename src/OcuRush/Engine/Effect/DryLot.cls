/// The verb <b>dry-lot</b>: runs the dehumidifiers over the event's lot for a <b>fee</b> percent of the lot's worth at cost. The parameter is of the type
/// <b>percent</b> of the vocabulary, and the verb is allowed for the kind <b>humidity</b>. It takes no units from the lot and writes no product row;
/// <method>Lines</method> writes one <b>fees</b> line of minus the fee, with no units, and none when the fee comes to nothing.
Class OcuRush.Engine.Effect.DryLot Extends OcuRush.Engine.EffectVerb
{

Parameter VERB = "dry-lot";

ClassMethod Lines(effect As %DynamicObject, facts As %DynamicObject, left As %Integer, Output units As %Integer, Output lines As %DynamicArray) As %Status
{
    Set lines = [], units = 0
    Set tAmount = ..Dollars(facts.quantity, facts, effect.fee)
    If tAmount = 0 Return $$$OK
    Do lines.%Push(..Line(..#VERB, "fees", -tAmount, "", ..Payload(effect, facts)))
    Return $$$OK
}

}
