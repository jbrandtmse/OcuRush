/// Pins the pure rules of carrying out a choice (AD-6, AD-16): the units of a share, the dollars of units at a part's cost, the class of
/// a verb, the ledger lines of <b>sell-lot</b> and <b>write-off-lot</b> (<class>OcuRush.Engine.EffectVerb</class> and its verb classes),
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
    For tCase = 1, 2 {
        Set tClass = $Select(tCase = 1: "OcuRush.Engine.Effect.SellLot", 1: "OcuRush.Engine.Effect.WriteOffLot")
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
/// units, -4961.00). Each line carries the verb, the lot, the part and the share (and the price for a sale).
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

}
