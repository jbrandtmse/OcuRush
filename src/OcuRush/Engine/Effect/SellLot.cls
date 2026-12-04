/// The verb <b>sell-lot</b>: sells <b>share</b> percent of the event's lot at <b>price</b> percent of its unit
/// cost. Both parameters are of the type <b>percent</b> of the vocabulary, and the verb is allowed for the
/// kind <b>expiry</b>. <method>Lines</method> writes two ledger lines for the units it takes: a <b>stock</b> line (the units
/// leave stock, valued at cost) and a <b>sales</b> line (the revenue at <b>price</b> percent of cost).
Class OcuRush.Engine.Effect.SellLot Extends OcuRush.Engine.EffectVerb
{

Parameter VERB = "sell-lot";

ClassMethod Lines(effect As %DynamicObject, facts As %DynamicObject, left As %Integer, Output units As %Integer, Output lines As %DynamicArray) As %Status
{
    Set lines = []
    Set units = ..Units(facts.quantity, effect.share, left)
    If units = 0 Return $$$OK
    Set tPayload = ..Payload(effect, facts)
    Do tPayload.%Set("price", effect.price, "number")
    Do lines.%Push(..Line(..#VERB, "stock", -..Dollars(units, facts), -units, tPayload))
    Do lines.%Push(..Line(..#VERB, "sales", ..Dollars(units, facts, effect.price), "", tPayload))
    Return $$$OK
}

}
