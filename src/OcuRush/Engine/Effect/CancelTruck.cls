/// The verb <b>cancel-truck</b>: cancels the event's late truck, which then never lands. The parameter <b>fee</b> is of the type <b>percent</b> of the
/// vocabulary, and the verb is allowed for the kind <b>supplier</b>. <method>Lines</method> writes one <b>fees</b> line, minus <b>fee</b> percent
/// of what the truck's parts cost; it takes no units. <method>Writes</method> cancels the truck.
Class OcuRush.Engine.Effect.CancelTruck Extends OcuRush.Engine.EffectVerb
{

Parameter VERB = "cancel-truck";

ClassMethod Lines(effect As %DynamicObject, facts As %DynamicObject, left As %Integer, Output units As %Integer, Output lines As %DynamicArray) As %Status
{
    Set lines = [], units = 0
    Set tFee = ..Fee(..#VERB, effect, facts)
    If tFee '= "" Do lines.%Push(tFee)
    Return $$$OK
}

ClassMethod Writes(effect As %DynamicObject, facts As %DynamicObject, ByRef lot As %Integer, Output writes As %DynamicArray) As %Status
{
    Set writes = [{"write": "cancel", "uid": (facts.truck)}]
    Return $$$OK
}

}
