/// The verb <b>reorder-elsewhere</b>: buys the event's truck's parts from another source, to arrive today. The parameter <b>fee</b> is of the type
/// <b>percent</b> of the vocabulary, and the verb is allowed for the kind <b>supplier</b>. <method>Lines</method> writes, for the parts' cost, a <b>stock</b> line
/// (the units come into stock, valued at cost; its payload also lists the uids of the lots), a <b>purchases</b> line (minus the cost) and a <b>fees</b> line (minus
/// <b>fee</b> percent of the cost); a line of 0 dollars is not written. <method>Writes</method> writes a lot of each part of the truck
/// (<method>OcuRush.Engine.EffectVerb.LotWrites</method>) and writes nothing to the truck, which a <b>cancel-truck</b> effect cancels.
Class OcuRush.Engine.Effect.ReorderElsewhere Extends OcuRush.Engine.EffectVerb
{

Parameter VERB = "reorder-elsewhere";

ClassMethod Lines(effect As %DynamicObject, facts As %DynamicObject, left As %Integer, Output units As %Integer, Output lines As %DynamicArray) As %Status
{
    Set lines = [], units = 0
    Set tWorth = ##class(OcuRush.Engine.LateTrucks).Worth(facts.lines)
    If tWorth '= 0 {
        Set tLot = +facts.%Get("lotsBefore"), tUids = []
        Set tIter = ..LotWrites(facts, .tLot).%GetIterator()
        While tIter.%GetNext(, .tWrite) {
            Do tUids.%Push(tWrite.uid)
        }
        Set tPayload = ..Payload(effect, facts)
        Set tStock = ..Payload(effect, facts)
        Set tStock.lots = tUids
        Do lines.%Push(..Line(..#VERB, "stock", tWorth, facts.units, tStock))
        Do lines.%Push(..Line(..#VERB, "purchases", -tWorth, "", tPayload))
    }
    Set tFee = ..Fee(..#VERB, effect, facts)
    If tFee '= "" Do lines.%Push(tFee)
    Return $$$OK
}

ClassMethod Writes(effect As %DynamicObject, facts As %DynamicObject, ByRef lot As %Integer, Output writes As %DynamicArray) As %Status
{
    Set writes = ..LotWrites(facts, .lot)
    Return $$$OK
}

}
