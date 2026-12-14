/// The verb <b>write-off-lot</b>: removes <b>share</b> percent of the event's lot from stock. The parameter is
/// of the type <b>percent</b> of the vocabulary, and the verb is allowed for the kind <b>expiry</b>. <method>Lines</method> writes one
/// <b>stock</b> line for the units it takes: they leave stock, valued at cost. <class>OcuRush.Engine.Effect.DonateLot</class> extends it under its own verb.
Class OcuRush.Engine.Effect.WriteOffLot Extends OcuRush.Engine.EffectVerb
{

Parameter VERB = "write-off-lot";

ClassMethod Lines(effect As %DynamicObject, facts As %DynamicObject, left As %Integer, Output units As %Integer, Output lines As %DynamicArray) As %Status
{
    Set lines = []
    Set units = ..Units(facts.quantity, effect.share, left)
    If units = 0 Return $$$OK
    Do lines.%Push(..Line(..#VERB, "stock", -..Dollars(units, facts), -units, ..Payload(effect, facts)))
    Return $$$OK
}

}
