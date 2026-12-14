/// A double of <class>OcuRush.Engine.Choice</class> that lands the truck of the choice's first <b>land</b> or <b>cancel</b> write through the gateway just before the
/// choice is carried out, so that the write finds the truck no longer in transit, as a raced landing would leave it after the facts were read. Every other step is the
/// engine's own. This class has no tests of its own.
Class OcuRush.Test.ChoiceRaceDouble Extends OcuRush.Engine.Choice
{

/// The arrival time the double lands the truck at: a time of day that no rush of the fixture writes, so that a test can tell the double's landing from the engine's.
Parameter ARRIVED = "2026-12-15T08:30:00Z";

/// Lands the truck of the first <b>land</b> or <b>cancel</b> of <var>writes</var> and then carries the choice out as the engine does.
ClassMethod Carry(sceneId As %String, run As %Integer, seen As %DynamicObject, take, lines As %DynamicArray, writes As %DynamicArray, Output refusal As %String, later As %DynamicArray = "") As %Status [ Private ]
{
    Set tIter = writes.%GetIterator()
    While tIter.%GetNext(, .tWrite) {
        If (tWrite.write = "land") || (tWrite.write = "cancel") {
            Do ##class(OcuRush.Product.World).LandShipment(tWrite.uid, ..#ARRIVED)
            Quit
        }
    }
    Return ##super(sceneId, run, seen, take, lines, writes, .refusal, later)
}

}
