/// The verb <b>expedite-truck</b>: pays to rush the event's late truck in today. The parameter <b>fee</b> is of the type <b>percent</b> of the
/// vocabulary, and the verb is allowed for the kind <b>supplier</b>. <method>Lines</method> writes one <b>fees</b> line, minus <b>fee</b> percent
/// of what the truck's parts cost; it takes no units and writes no <b>stock</b> line, because the truck's goods were bought already.
/// <method>Writes</method> writes a lot of each part of the truck (<method>OcuRush.Engine.EffectVerb.LotWrites</method>), then lands the truck on the game date at the
/// time of day of its <b>estimatedTimeOfArrival</b>.
Class OcuRush.Engine.Effect.ExpediteTruck Extends OcuRush.Engine.EffectVerb
{

Parameter VERB = "expedite-truck";

ClassMethod Lines(effect As %DynamicObject, facts As %DynamicObject, left As %Integer, Output units As %Integer, Output lines As %DynamicArray) As %Status
{
    Set lines = [], units = 0
    Set tFee = ..Fee(..#VERB, effect, facts)
    If tFee '= "" Do lines.%Push(tFee)
    Return $$$OK
}

ClassMethod Writes(effect As %DynamicObject, facts As %DynamicObject, ByRef lot As %Integer, Output writes As %DynamicArray) As %Status
{
    Set writes = ..LotWrites(facts, .lot)
    Do writes.%Push({"write": "land", "uid": (facts.truck), "arrivedAt": (facts.date _ $Extract(facts.eta, 11, *))})
    Return $$$OK
}

}
