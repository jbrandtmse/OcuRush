/// Pins the pure rules of carrying out a choice (AD-6, AD-16): the units of a share, the dollars of units at a part's cost, the class of
/// a verb, the ledger lines of <b>sell-lot</b>, <b>write-off-lot</b> and <b>donate-lot</b> (<class>OcuRush.Engine.EffectVerb</class> and its verb classes),
/// the effects of an option taken in turn from what is left of the lot (<method>OcuRush.Engine.Choice.Effects</method>) and the part's cost
/// (<method>OcuRush.Engine.Composer.PartCost</method>). It needs no installed instance and reads and writes nothing.
Class OcuRush.Test.EffectRule Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The facts of the fixture's lead lot: the lot of 1,804 units of the part whose purchase order lines sum to 9,922.00 over 1,804 units, so that
/// a unit costs 5.50 and the lot is worth 9,922.00.
ClassMethod Facts() As %DynamicObject
{
    Return {"lot": "LOT-1", "item": "PART010", "quantity": 1804, "value": 9922, "linesQuantity": 1804}
}

/// The base class of the verb classes, which holds the shared rules (<b>Units</b>, <b>Dollars</b>, <b>ClassOf</b>).
Parameter BASE = "OcuRush.Engine.EffectVerb";

/// <method>OcuRush.Engine.EffectVerb.Units</method> is the share of the quantity rounded half up exactly and never more than is left;
/// each verb's <b>Lines</b> reports those units.
Method TestEachVerbTakesItsShareRoundedHalfUpAndNoMoreThanIsLeft()
{
    Set tBase = ..#BASE
    Do $$$AssertEquals($ClassMethod(tBase, "Units", 1804, 50, 1804), 902, "half of 1,804 is 902")
    Do $$$AssertEquals($ClassMethod(tBase, "Units", 1804, 100, 1804), 1804, "all of the lot")
    Do $$$AssertEquals($ClassMethod(tBase, "Units", 5, 50, 5), 3, "2.5 rounds up to 3")
    Do $$$AssertEquals($ClassMethod(tBase, "Units", 3, 50, 3), 2, "1.5 rounds up to 2")
    Do $$$AssertEquals($ClassMethod(tBase, "Units", 7, 33, 7), 2, "2.31 rounds down to 2")
    Do $$$AssertEquals($ClassMethod(tBase, "Units", 1, 49, 1), 0, "0.49 rounds down to 0")
    Do $$$AssertEquals($ClassMethod(tBase, "Units", 1, 50, 1), 1, "0.5 rounds up to 1")
    Do $$$AssertEquals($ClassMethod(tBase, "Units", 1804, 100, 100), 100, "never more than is left")
    Do $$$AssertEquals($ClassMethod(tBase, "Units", 1804, 50, 0), 0, "nothing left, nothing taken")
    Set tFacts = ..Facts()
    For tCase = 1, 2, 3 {
        Set tClass = $Case(tCase, 1: "OcuRush.Engine.Effect.SellLot", 2: "OcuRush.Engine.Effect.WriteOffLot", : "OcuRush.Engine.Effect.DonateLot")
        Set tEffect = {"verb": ($ClassMethod(tClass, "%GetParameter", "VERB")), "share": 50, "price": 60}
        Do $$$AssertStatusOK($ClassMethod(tClass, "Lines", tEffect, tFacts, 1804, .tUnits, .tLines), tClass _ " works out its lines")
        Do $$$AssertEquals(tUnits, 902, tClass _ " takes half of the lot")
        Do $$$AssertStatusOK($ClassMethod(tClass, "Lines", tEffect, tFacts, 100, .tUnits, .tLines), tClass _ " works out its lines with less left")
        Do $$$AssertEquals(tUnits, 100, tClass _ " takes no more than is left")
        Do $$$AssertStatusOK($ClassMethod(tClass, "Lines", tEffect, tFacts, 0, .tUnits, .tLines), tClass _ " works out its lines with nothing left")
        Do $$$AssertEquals(tUnits _ "|" _ tLines.%Size(), "0|0", tClass _ " takes nothing and writes no line")
        Do $$$AssertStatusOK($ClassMethod(tClass, "Lines", {"verb": "x", "share": 0, "price": 60}, tFacts, 1804, .tUnits, .tLines), tClass _ " works out its lines for a share of 0")
        Do $$$AssertEquals(tUnits _ "|" _ tLines.%Size(), "0|0", tClass _ " takes nothing and writes no line for a share of 0")
    }
    Do $$$AssertEquals($ClassMethod(tBase, "Dollars", 902, tFacts), 4961, "902 units at cost are 4,961.00")
    Do $$$AssertEquals($ClassMethod(tBase, "Dollars", 1804, tFacts, 60), 5953.2, "all units at 60 percent of cost are 5,953.20")
    Set tOdd = {"lot": "LOT-1", "item": "PART010", "quantity": 3, "value": 100, "linesQuantity": 3}
    Do $$$AssertEquals($ClassMethod(tBase, "Dollars", 1, tOdd), 33.33, "a third of 100 is 33.33")
    Do $$$AssertEquals($ClassMethod(tBase, "Dollars", 2, tOdd), 66.67, "two thirds of 100 is 66.67")
}

/// The fixture's numbers, from a lot of 1,804 units worth 9,922.00: <b>sell-lot</b> of all of it at 60 percent writes a <b>stock</b> line
/// (-1,804 units, -9922.00) and a <b>sales</b> line (no units, +5953.20); <b>write-off-lot</b> of half writes one <b>stock</b> line (-902
/// units, -4961.00); <b>donate-lot</b> of half writes the same one <b>stock</b> line under its own verb. Each line carries the verb, the lot, the part and the share (and the price for a sale).
Method TestEachVerbWritesItsLedgerLines()
{
    Set tFacts = ..Facts()
    Set tClass = "OcuRush.Engine.Effect.SellLot"
    Do $$$AssertStatusOK($ClassMethod(tClass, "Lines", {"verb": "sell-lot", "share": 100, "price": 60}, tFacts, 1804, .tUnits, .tLines), "sell-lot works out its lines")
    Do $$$AssertEquals(tUnits, 1804, "it sells the whole lot")
    Set tPayload = "{""lot"":""LOT-1"",""item"":""PART010"",""share"":100,""price"":60}"
    Do $$$AssertEquals(tLines.%ToJSON(), "[{""verb"":""sell-lot"",""account"":""stock"",""amount"":-9922,""units"":-1804,""payload"":" _ tPayload _ "},{""verb"":""sell-lot"",""account"":""sales"",""amount"":5953.2,""units"":null,""payload"":" _ tPayload _ "}]", "a stock line at cost and a sales line at 60 percent of it")
    Set tClass = "OcuRush.Engine.Effect.WriteOffLot"
    Do $$$AssertStatusOK($ClassMethod(tClass, "Lines", {"verb": "write-off-lot", "share": 50}, tFacts, 1804, .tUnits, .tLines), "write-off-lot works out its lines")
    Do $$$AssertEquals(tUnits, 902, "it removes half of the lot")
    Do $$$AssertEquals(tLines.%ToJSON(), "[{""verb"":""write-off-lot"",""account"":""stock"",""amount"":-4961,""units"":-902,""payload"":{""lot"":""LOT-1"",""item"":""PART010"",""share"":50}}]", "one stock line at cost")
    Set tClass = "OcuRush.Engine.Effect.DonateLot"
    Do $$$AssertStatusOK($ClassMethod(tClass, "Lines", {"verb": "donate-lot", "share": 50}, tFacts, 1804, .tUnits, .tLines), "donate-lot works out its lines")
    Do $$$AssertEquals(tUnits, 902, "it gives away half of the lot")
    Do $$$AssertEquals(tLines.%ToJSON(), "[{""verb"":""donate-lot"",""account"":""stock"",""amount"":-4961,""units"":-902,""payload"":{""lot"":""LOT-1"",""item"":""PART010"",""share"":50}}]", "one stock line at cost, under its own verb")
    Set tClass = "OcuRush.Engine.Effect.SellLot"
    Do $$$AssertStatusOK($ClassMethod(tClass, "Lines", {"verb": "sell-lot", "share": 50, "price": 80}, tFacts, 1804, .tUnits, .tLines), "sell-lot of half works out its lines")
    Do $$$AssertEquals(tLines.%Get(0).amount _ "|" _ tLines.%Get(1).amount, "-4961|3968.8", "half of the lot at 80 percent: 4,961.00 out of stock, 3,968.80 sold")
}

/// The effects of an option take in turn from what the effects before them left: two effects of 60 percent each take 600 and then the 400
/// that are left, and the lot goes from 1,000 to 0; an option with no effect, an effect that takes nothing and a lot of 0 take nothing
/// (<b>take</b> is ""), an unknown verb is an error that names it and leaves <b>take</b> "" and <b>lines</b> empty, and the class of each
/// verb of the vocabulary is the verb package and its PascalCase.
Method TestTheEffectsOfAnOptionTakeInTurnFromWhatIsLeft()
{
    Set tFacts = {"lot": "LOT-1", "item": "PART010", "quantity": 1000, "value": 5500, "linesQuantity": 1000}
    Set tEffects = [{"verb": "sell-lot", "share": 60, "price": 50}, {"verb": "write-off-lot", "share": 60}]
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Effects(tEffects, tFacts, .tTake, .tLines), "two effects are worked out")
    Do $$$AssertEquals(tTake.%ToJSON(), "{""uid"":""LOT-1"",""before"":1000,""after"":0}", "they take 600 and then the 400 that are left")
    Set tUnits = "", tIter = tLines.%GetIterator()
    While tIter.%GetNext(, .tLine) {
        Set tUnits = tUnits _ $Select(tUnits = "": "", 1: " ") _ tLine.account _ ":" _ tLine.%Get("units")
    }
    Do $$$AssertEquals(tUnits, "stock:-600 sales: stock:-400", "in order: the stock and the sales of the first, the stock of the second")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Effects([], tFacts, .tTake, .tLines), "an option with no effect is worked out")
    Do $$$AssertEquals(tTake _ "|" _ tLines.%ToJSON(), "|[]", "it takes nothing and writes no line")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Effects([{"verb": "write-off-lot", "share": 0}], tFacts, .tTake, .tLines), "an effect of a share of 0 is worked out")
    Do $$$AssertEquals(tTake _ "|" _ tLines.%ToJSON(), "|[]", "it takes nothing")
    Set tEmpty = {"lot": "LOT-1", "item": "PART010", "quantity": 0, "value": 5500, "linesQuantity": 1000}
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Effects([{"verb": "write-off-lot", "share": 50}], tEmpty, .tTake, .tLines), "an effect on a lot of 0 is worked out")
    Do $$$AssertEquals(tTake _ "|" _ tLines.%ToJSON(), "|[]", "it takes nothing")
    Set tSC = ##class(OcuRush.Engine.Choice).Effects([{"verb": "write-off-lot", "share": 10}, {"verb": "burn-lot", "share": 10}], tFacts, .tTake, .tLines)
    Do $$$AssertStatusNotOK(tSC, "an unknown verb is an error")
    Do $$$AssertTrue($System.Status.GetErrorText(tSC) [ "burn-lot", "that names the verb: " _ $System.Status.GetErrorText(tSC))
    Do $$$AssertEquals(tTake _ "|" _ tLines.%ToJSON(), "|[]", "and leaves nothing taken")
    Set tIter = ##class(OcuRush.Content.Vocabulary).Get().verbs.%GetIterator(), tCount = 0
    While tIter.%GetNext(.tVerb) {
        Set tCount = tCount + 1
        Do $$$AssertEquals($ClassMethod(..#BASE, "ClassOf", tVerb), "OcuRush.Engine.Effect." _ ##class(OcuRush.Test.ContentVocabulary).Pascal(tVerb), "the class of " _ tVerb)
    }
    Do $$$AssertTrue(tCount > 0, "the vocabulary lists verbs")
}

/// The part's cost counts only the purchase order lines whose quantity is above 0: their quantities and values are summed, and no such line
/// means no cost (0, with nothing summed).
Method TestThePartCostCountsOnlyLinesAboveZero()
{
    Set tClass = "OcuRush.Engine.Composer"
    Do $$$AssertTrue($ClassMethod(tClass, "PartCost", [{"quantity": 10, "value": 50}, {"quantity": 0, "value": 999}, {"quantity": -5, "value": 7}, {"quantity": 20, "value": 100}], .tQuantity, .tValue), "a part with lines above 0 has a cost")
    Do $$$AssertEquals(tQuantity _ "|" _ tValue, "30|150", "only the lines above 0 are summed")
    Do $$$AssertNotTrue($ClassMethod(tClass, "PartCost", [{"quantity": 0, "value": 999}, {"quantity": -5, "value": 7}], .tQuantity, .tValue), "a part with no line above 0 has no cost")
    Do $$$AssertEquals(tQuantity _ "|" _ tValue, "0|0", "nothing is summed")
    Do $$$AssertNotTrue($ClassMethod(tClass, "PartCost", [], .tQuantity, .tValue), "a part with no line has no cost")
    Do $$$AssertEquals(tQuantity _ "|" _ tValue, "0|0", "nothing is summed")
}

/// The facts of the late truck of the fixture's day 3: three lines, 770 units in all, worth $2,915.00 at cost, and the lot each part makes.
ClassMethod TruckFacts() As %DynamicObject
{
    Return {"kind": "supplier", "scene": "OCR-1-D3-supplier-1", "truck": "T-DEB", "supplierId": "SUP-0005", "location": "LOC-WARE-001", "eta": "2026-12-16T09:00:00Z", "date": "2026-12-16", "units": 770,
        "lines": [{"productId": "PART003", "units": 350, "value": 700, "linesQuantity": 350}, {"productId": "PART004", "units": 50, "value": 250, "linesQuantity": 50}, {"productId": "PART008", "units": 370, "value": 1965, "linesQuantity": 370}],
        "lots": [{"productId": "PART003", "siteLocationId": "LOC-WARE-001", "quantity": 350, "expirationDate": "2027-03-01"}, {"productId": "PART004", "siteLocationId": "LOC-WARE-001", "quantity": 50, "expirationDate": "2027-03-02"}, {"productId": "PART008", "siteLocationId": "LOC-WARE-001", "quantity": 370, "expirationDate": "2027-03-03"}]}
}

/// The ledger lines of <var>lines</var> as text, one <b>account:units:amount</b> for each, a null units as nothing, joined by commas.
ClassMethod LineText(lines As %DynamicArray) As %String
{
    Set tText = "", tIter = lines.%GetIterator()
    While tIter.%GetNext(, .tLine) {
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tLine.account _ ":" _ tLine.%Get("units") _ ":" _ tLine.amount
    }
    Return tText
}

/// The writes of <var>writes</var> as text, each <b>write uid</b>, joined by commas.
ClassMethod WriteText(writes As %DynamicArray) As %String
{
    Set tText = "", tIter = writes.%GetIterator()
    While tIter.%GetNext(, .tWrite) {
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tWrite.write _ " " _ tWrite.uid
    }
    Return tText
}

/// Each late-truck verb works out its ledger lines and the product rows it writes from the truck's facts (three lines, 770 units, $2,915.00 at cost), and takes no units:
/// <ul><li><b>expedite-truck</b> with a fee of 10 writes one <b>fees</b> line of minus $291.50, then the three lots of the parts, numbered from 1, and lands the truck on the game date at the time of day of
/// its estimate, also when the game date is later than the estimate's date;</li>
/// <li><b>cancel-truck</b> with a fee of 5 writes one <b>fees</b> line of minus $145.75 and cancels the truck;</li>
/// <li><b>reorder-elsewhere</b> with a fee of 20 writes the units into stock at cost (770 units, $2,915.00; the payload lists the three lots), the purchase (minus $2,915.00) and the fee (minus $583.00), and the three lots;</li>
/// <li>facts with no lines give no line and no lot: expedite still lands the truck and cancel still cancels it.</li></ul>
Method TestEachSupplierVerbWritesItsLinesAndItsProductRows()
{
    Set tFacts = ..TruckFacts(), tLot = 0
    Set tPackage = "OcuRush.Engine.Effect."
    Do $$$AssertStatusOK($ClassMethod(tPackage _ "ExpediteTruck", "Lines", {"verb": "expedite-truck", "fee": 10}, tFacts, 0, .tUnits, .tLines), "expedite-truck works out its lines")
    Do $$$AssertEquals(tUnits _ "|" _ ..LineText(tLines), "0|fees::-291.5", "it takes no units and writes the fee, 10 percent of the cost")
    Do $$$AssertEquals(tLines.%Get(0).payload.%ToJSON(), "{""truck"":""T-DEB"",""supplierId"":""SUP-0005"",""fee"":10}", "with the truck, its supplier and the fee in its payload")
    Do $$$AssertStatusOK($ClassMethod(tPackage _ "ExpediteTruck", "Writes", {"verb": "expedite-truck", "fee": 10}, tFacts, .tLot, .tWrites), "expedite-truck works out its writes")
    Do $$$AssertEquals(..WriteText(tWrites) _ "|" _ tLot, "lot OCR-1-D3-supplier-1-lot-1,lot OCR-1-D3-supplier-1-lot-2,lot OCR-1-D3-supplier-1-lot-3,land T-DEB|3", "the three lots, then the landing, and the lots are counted")
    Do $$$AssertEquals(tWrites.%Get(0).productId _ "|" _ tWrites.%Get(0).siteLocationId _ "|" _ tWrites.%Get(0).quantity _ "|" _ tWrites.%Get(0).expirationDate _ "|" _ tWrites.%Get(3).arrivedAt, "PART003|LOC-WARE-001|350|2027-03-01|2026-12-16T09:00:00Z", "a lot holds its part, place, quantity and expiry, and the truck lands at its estimate's time of day on the game date")
    Set tLater = ..TruckFacts(), tLater.date = "2026-12-18", tLot = 0
    Do $$$AssertStatusOK($ClassMethod(tPackage _ "ExpediteTruck", "Writes", {"verb": "expedite-truck", "fee": 10}, tLater, .tLot, .tWrites), "expedite-truck works out its writes on a later game date")
    Do $$$AssertEquals(tWrites.%Get(3).arrivedAt, "2026-12-18T09:00:00Z", "a truck rushed after its estimate's date lands on the game date, not on its estimate")
    Do $$$AssertStatusOK($ClassMethod(tPackage _ "CancelTruck", "Lines", {"verb": "cancel-truck", "fee": 5}, tFacts, 0, .tUnits, .tLines), "cancel-truck works out its lines")
    Do $$$AssertEquals(tUnits _ "|" _ ..LineText(tLines), "0|fees::-145.75", "it writes the fee, 5 percent of the cost")
    Set tLot = 0
    Do $$$AssertStatusOK($ClassMethod(tPackage _ "CancelTruck", "Writes", {"verb": "cancel-truck", "fee": 5}, tFacts, .tLot, .tWrites), "cancel-truck works out its writes")
    Do $$$AssertEquals(..WriteText(tWrites) _ "|" _ tLot, "cancel T-DEB|0", "it cancels the truck and numbers no lot")
    Do $$$AssertStatusOK($ClassMethod(tPackage _ "ReorderElsewhere", "Lines", {"verb": "reorder-elsewhere", "fee": 20}, tFacts, 0, .tUnits, .tLines), "reorder-elsewhere works out its lines")
    Do $$$AssertEquals(tUnits _ "|" _ ..LineText(tLines), "0|stock:770:2915,purchases::-2915,fees::-583", "the units into stock at cost, the purchase at cost and the fee")
    Do $$$AssertEquals(tLines.%Get(0).payload.%ToJSON(), "{""truck"":""T-DEB"",""supplierId"":""SUP-0005"",""fee"":20,""lots"":[""OCR-1-D3-supplier-1-lot-1"",""OCR-1-D3-supplier-1-lot-2"",""OCR-1-D3-supplier-1-lot-3""]}", "the stock line lists the uids of the lots")
    Do $$$AssertEquals(tLines.%Get(1).payload.%ToJSON(), tLines.%Get(2).payload.%ToJSON(), "the other lines carry the plain payload")
    Set tLot = 0
    Do $$$AssertStatusOK($ClassMethod(tPackage _ "ReorderElsewhere", "Writes", {"verb": "reorder-elsewhere", "fee": 20}, tFacts, .tLot, .tWrites), "reorder-elsewhere works out its writes")
    Do $$$AssertEquals(..WriteText(tWrites) _ "|" _ tLot, "lot OCR-1-D3-supplier-1-lot-1,lot OCR-1-D3-supplier-1-lot-2,lot OCR-1-D3-supplier-1-lot-3|3", "it writes the three lots and nothing to the truck")
    Set tNone = {}.%FromJSON(tFacts.%ToJSON())
    Set tNone.lines = [], tNone.lots = [], tNone.units = 0
    Set tSaw = ""
    For tClass = "ExpediteTruck", "CancelTruck", "ReorderElsewhere" {
        Set tLot = 0
        Do $$$AssertStatusOK($ClassMethod(tPackage _ tClass, "Lines", {"fee": 10}, tNone, 0, .tUnits, .tLines), tClass _ " works out its lines for a truck with no lines")
        Do $$$AssertStatusOK($ClassMethod(tPackage _ tClass, "Writes", {"fee": 10}, tNone, .tLot, .tWrites), tClass _ " works out its writes for a truck with no lines")
        Set tSaw = tSaw _ tClass _ " " _ tLines.%Size() _ " " _ ..WriteText(tWrites) _ ";"
    }
    Do $$$AssertEquals(tSaw, "ExpediteTruck 0 land T-DEB;CancelTruck 0 cancel T-DEB;ReorderElsewhere 0 ;", "no line and no lot is written, but the truck still lands or is canceled")
}

/// <method>OcuRush.Engine.Choice.Effects</method> asks each verb for its writes after its lines and numbers the lots of an option from 1 across its effects: a cancel and then
/// a reorder write the cancel and then lots 1 to 3; an expedite and then a reorder number lots 1 to 3 and 4 to 6, and the reorder's stock line lists lots 4 to 6. An option of the
/// expiry kind has no writes, and takes the lot as before.
Method TestTheWritesOfAnOptionAreNumberedAcrossItsEffects()
{
    Set tFacts = ..TruckFacts()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Effects([{"verb": "cancel-truck", "fee": 5}, {"verb": "reorder-elsewhere", "fee": 20}], tFacts, .tTake, .tLines, .tWrites), "a cancel and a reorder are worked out")
    Do $$$AssertEquals(tTake _ "|" _ ..LineText(tLines), "|fees::-145.75,stock:770:2915,purchases::-2915,fees::-583", "they take no lot, and write four lines in order")
    Do $$$AssertEquals(..WriteText(tWrites), "cancel T-DEB,lot OCR-1-D3-supplier-1-lot-1,lot OCR-1-D3-supplier-1-lot-2,lot OCR-1-D3-supplier-1-lot-3", "the cancel, then the lots numbered from 1")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Effects([{"verb": "expedite-truck", "fee": 10}, {"verb": "reorder-elsewhere", "fee": 20}], tFacts, .tTake, .tLines, .tWrites), "an expedite and a reorder are worked out")
    Do $$$AssertEquals(tWrites.%Size(), 7, "three lots and a landing, then three more lots")
    Do $$$AssertEquals(tWrites.%Get(4).uid _ "|" _ tWrites.%Get(6).uid, "OCR-1-D3-supplier-1-lot-4|OCR-1-D3-supplier-1-lot-6", "the second effect's lots go on from the first's")
    Do $$$AssertEquals(tLines.%Get(1).payload.lots.%ToJSON(), "[""OCR-1-D3-supplier-1-lot-4"",""OCR-1-D3-supplier-1-lot-5"",""OCR-1-D3-supplier-1-lot-6""]", "and so does the stock line's list")
    Do $$$AssertEquals(tFacts.%ToJSON(), ..TruckFacts().%ToJSON(), "the facts are as they were given")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Effects([{"verb": "write-off-lot", "share": 50}], ..Facts(), .tTake, .tLines, .tWrites), "an expiry option is worked out")
    Do $$$AssertEquals(tWrites.%ToJSON() _ "|" _ tTake.after, "[]|902", "it has no writes and takes its share of the lot")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Effects([], tFacts, .tTake, .tLines, .tWrites), "an option with no effect is worked out")
    Do $$$AssertEquals(tWrites.%ToJSON(), "[]", "it has no writes")
}

/// <b>dry-lot</b> of a lot of 1,804 units worth 9,922.00 at a fee of 2 percent writes one <b>fees</b> line of -198.44 with no units, under its own verb, with the lot, the
/// part and the fee in its payload; it takes no units and writes no product row, whatever is left of the lot; a fee that comes to nothing writes no line. As the
/// first effect of an option it takes no lot (<b>take</b> is "").
Method TestDryLotChargesAFeeOnTheLotsWorth()
{
    Set tFacts = ..Facts()
    Set tClass = "OcuRush.Engine.Effect.DryLot"
    Do $$$AssertEquals($ClassMethod(tClass, "%GetParameter", "VERB"), "dry-lot", "the class holds the verb")
    Do $$$AssertStatusOK($ClassMethod(tClass, "Lines", {"verb": "dry-lot", "fee": 2}, tFacts, 1804, .tUnits, .tLines), "dry-lot works out its lines")
    Do $$$AssertEquals(tUnits, 0, "it takes no units")
    Do $$$AssertEquals(tLines.%ToJSON(), "[{""verb"":""dry-lot"",""account"":""fees"",""amount"":-198.44,""units"":null,""payload"":{""lot"":""LOT-1"",""item"":""PART010"",""fee"":2}}]", "one fees line of 2 percent of the lot's worth at cost, with no units")
    Do $$$AssertStatusOK($ClassMethod(tClass, "Lines", {"verb": "dry-lot", "fee": 2}, tFacts, 0, .tUnits, .tLines), "dry-lot works out its lines with nothing left")
    Do $$$AssertEquals(tUnits _ "|" _ tLines.%Size(), "0|1", "it still charges the fee, since the lot's quantity is what the dehumidifiers dry")
    Do $$$AssertStatusOK($ClassMethod(tClass, "Writes", {"verb": "dry-lot", "fee": 2}, tFacts, .tLot, .tWrites), "dry-lot works out its writes")
    Do $$$AssertEquals(tWrites.%ToJSON(), "[]", "it writes no product row")
    Do $$$AssertStatusOK($ClassMethod(tClass, "Lines", {"verb": "dry-lot", "fee": 2}, {"lot": "LOT-1", "item": "PART010", "quantity": 0, "value": 9922, "linesQuantity": 1804}, 0, .tUnits, .tLines), "dry-lot works out its lines for an empty lot")
    Do $$$AssertEquals(tLines.%Size(), 0, "a fee that comes to nothing writes no line")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Choice).Effects([{"verb": "dry-lot", "fee": 2}], tFacts, .tTake, .tLines, .tWrites), "an option with dry-lot is worked out")
    Do $$$AssertEquals(tTake _ "|" _ tLines.%Size() _ "|" _ tWrites.%Size(), "|1|0", "it takes no lot, writes one line and no product row")
}

/// <b>sell-damp-lot</b> is <b>sell-lot</b> under its own verb: of the lot of 1,804 units worth 9,922.00, half sold at 70 percent writes the same stock line (-902
/// units, -4961.00) and sales line (+3472.70) as <b>sell-lot</b> of the same share and price, each carrying the verb <b>sell-damp-lot</b> and the lot, the part, the share and the price; the class extends <b>SellLot</b>.
Method TestSellDampLotIsSellLotUnderItsOwnVerb()
{
    Set tFacts = ..Facts()
    Set tEffect = {"verb": "sell-damp-lot", "share": 50, "price": 70}
    Set tClass = "OcuRush.Engine.Effect.SellDampLot"
    Do $$$AssertEquals($ClassMethod(tClass, "%GetParameter", "VERB"), "sell-damp-lot", "the class holds the verb")
    Do $$$AssertEquals(##class(%Dictionary.CompiledClass).%OpenId(tClass).Super, "OcuRush.Engine.Effect.SellLot", "it extends sell-lot")
    Do $$$AssertStatusOK($ClassMethod(tClass, "Lines", tEffect, tFacts, 1804, .tUnits, .tLines), "sell-damp-lot works out its lines")
    Do $$$AssertEquals(tUnits, 902, "it sells half of the lot")
    Set tPayload = "{""lot"":""LOT-1"",""item"":""PART010"",""share"":50,""price"":70}"
    Do $$$AssertEquals(tLines.%ToJSON(), "[{""verb"":""sell-damp-lot"",""account"":""stock"",""amount"":-4961,""units"":-902,""payload"":" _ tPayload _ "},{""verb"":""sell-damp-lot"",""account"":""sales"",""amount"":3472.7,""units"":null,""payload"":" _ tPayload _ "}]", "a stock line at cost and a sales line at 70 percent of it, under its own verb")
    Do $$$AssertStatusOK($ClassMethod("OcuRush.Engine.Effect.SellLot", "Lines", {"verb": "sell-lot", "share": 50, "price": 70}, tFacts, 1804, .tSameUnits, .tSame), "sell-lot works out the same lines")
    Do $$$AssertEquals($Replace(tLines.%ToJSON(), "sell-damp-lot", "sell-lot"), tSame.%ToJSON(), "they are sell-lot's lines but for the verb")
}

}
