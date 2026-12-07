/// Pins the rules of a later effect (Story 3.4, U-61; <class>OcuRush.Engine.Later</class>, <class>OcuRush.Store.Consequence</class> and
/// <method>OcuRush.Engine.Composer.LaterFigures</method>): <method>OcuRush.Engine.Later.Split</method> keeps the effects with <b>after</b> apart; a due consequence is worked out
/// on the lot as the day leaves it (<method>OcuRush.Engine.Later.Resolve</method>), chained across the entries on one lot, with the uid of its lines and the day of
/// the decision in their payload; a verb that writes a product row is an error that names it; an effect that comes to nothing writes no line; and the overnight line
/// is filled exactly, within its limit. The store is touched only inside a transaction that is rolled back, and the product only for the read of a kit lot's part name
/// (the figures of the overnight line), at day 0 or any day. Nothing is written to the product.
Class OcuRush.Test.LaterRule Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The fixture's whole-lot option's later effect.
ClassMethod KeepEffect() As %DynamicObject
{
    Return {"verb": "write-off-lot", "share": 50, "after": 1, "overnight": "Lot {lot} stayed on the shelf, too close to its expiry date to ship to customers. Overnight, {units} units of {item} were pulled and written off, worth {amount} at cost."}
}

/// The fixture's damp-air option's later effect.
ClassMethod DryEffect() As %DynamicObject
{
    Return {"verb": "dry-lot", "fee": 1, "after": 1, "overnight": "The dehumidifiers kept running through the night to hold lot {lot} dry, which cost another {amount}."}
}

/// A due consequence as <method>OcuRush.Store.Consequence.Due</method> lists it, for the effect <var>effect</var>.
ClassMethod Row(effect As %DynamicObject, seq As %Integer = 1) As %DynamicObject
{
    Return {"id": (seq), "sceneId": "OCR-7-D1-expiry-1", "seq": (seq), "run": 7, "day": 1, "dueDay": 2, "kind": "expiry", "optionId": "whole-lot-keep", "effect": (effect)}
}

/// <method>OcuRush.Engine.Later.Split</method> keeps the effects that carry <b>after</b> apart from those that do not, each side in the order given; no effect gives two empty
/// arrays.
Method TestSplitKeepsTheLaterEffectsApart()
{
    Set tEffects = [{"verb": "sell-lot", "share": 100, "price": 60}, (..KeepEffect()), {"verb": "dry-lot", "fee": 2}, (..DryEffect())]
    Do ##class(OcuRush.Engine.Later).Split(tEffects, .tToday, .tLater)
    Do $$$AssertEquals(tToday.%Size() _ "|" _ tLater.%Size(), "2|2", "two effects apply at once and two come later")
    Do $$$AssertEquals(tToday.%Get(0).verb _ "," _ tToday.%Get(1).verb, "sell-lot,dry-lot", "the effects for today keep their order")
    Do $$$AssertEquals(tLater.%Get(0).verb _ "," _ tLater.%Get(1).verb, "write-off-lot,dry-lot", "the later effects keep their order")
    Do $$$AssertEquals(tLater.%Get(0).after _ "|" _ $Extract(tLater.%Get(0).overnight, 1, 3), "1|Lot", "a later effect keeps its after and its overnight line")
    Do $$$AssertEquals(tToday.%Get(0).%IsDefined("after") _ tToday.%Get(1).%IsDefined("overnight"), "00", "an effect for today holds neither")
    Do ##class(OcuRush.Engine.Later).Split([], .tToday, .tLater)
    Do $$$AssertEquals(tToday.%Size() _ "|" _ tLater.%Size(), "0|0", "no effect gives two empty arrays")
    Do $$$AssertEquals(##class(OcuRush.Engine.Later).Uid("OCR-7-D1-expiry-1", 2, 3), "OCR-7-D1-expiry-1-later2-L3", "the uid of a line is the scene's, the effect's place and the line's number")
}

/// A due consequence is worked out on the quantity the day's world step left, not on the quantity read when the choice was made, and each entry on one lot works from what the
/// one before it left (chained): half of the 1,000 units left are 500, then half of those are 250. The lines carry the planned uid and the day of the decision in their payload, the take's
/// before and after are the chained quantities, and the figures the effect gives are the verb's (902 units at cost for 1,804 in the ruled example). The store keeps the
/// row for the day the choice was made plus <b>after</b> (1 and 3), in <b>SceneId</b> and <b>Seq</b> order, for its own run alone, and lists an applied row's entry on its due day
/// alone (a transaction that is rolled back).
Method TestALaterEffectWorksOnTheLotAsTheDayLeavesIt()
{
    Set tFacts = ##class(OcuRush.Test.EffectRule).Facts()
    Do $$$AssertEquals(tFacts.quantity, 1804, "the facts were read with 1,804 units")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Later).Resolve(..Row(..KeepEffect()), tFacts, 1000, .tTake, .tLines), "the first effect is worked out")
    Do $$$AssertEquals(tTake.uid _ "|" _ tTake.before _ "|" _ tTake.after, "LOT-1|1000|500", "it takes half of the 1,000 units the day left")
    Do $$$AssertEquals(tLines.%Size(), 1, "it writes one line")
    Set tLine = tLines.%Get(0)
    Do $$$AssertEquals(tLine.uid _ "|" _ tLine.verb _ "|" _ tLine.account _ "|" _ tLine.units _ "|" _ tLine.amount, "OCR-7-D1-expiry-1-later1-L1|write-off-lot|stock|-500|-2750", "the line has the planned uid and values: 500 units at 5.50")
    Do $$$AssertEquals(tLine.payload.lot _ "|" _ tLine.payload.item _ "|" _ tLine.payload.share _ "|" _ tLine.payload.decidedDay, "LOT-1|PART010|50|1", "its payload names the lot, the part, the share and the day of the decision")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Later).Resolve(..Row(..KeepEffect(), 2), tFacts, tTake.after, .tTake2, .tLines2), "a second effect on the same lot is worked out from what the first left")
    Do $$$AssertEquals(tTake2.before _ "|" _ tTake2.after _ "|" _ tLines2.%Get(0).units _ "|" _ tLines2.%Get(0).uid, "500|250|-250|OCR-7-D1-expiry-1-later2-L1", "it takes half of the 500 left: 250 units, and its lines are numbered by its own place")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Later).Resolve(..Row(..DryEffect()), tFacts, 1000, .tTake3, .tLines3), "a drying effect is worked out on the quantity left")
    Do $$$AssertEquals(tTake3 _ "|" _ tLines3.%Size() _ "|" _ tLines3.%Get(0).account _ "|" _ tLines3.%Get(0).amount _ "|" _ tLines3.%Get(0).%GetTypeOf("units"), "|1|fees|-55|null", "it takes no units and writes one fees line of 1 percent of 1,000 units at cost, with no units")
    Do $$$AssertEquals(tFacts.quantity, 1804, "the facts given were not changed")
    Set tLevel = $TLevel
    TStart
    Try {
        Set tEffect = ..KeepEffect()
        Do ##class(OcuRush.Store.Consequence).Schedule("OCR-987007-D2-expiry-1", 2, 987007, 2, "expiry", "whole-lot-keep", tEffect)
        Do ##class(OcuRush.Store.Consequence).Schedule("OCR-987007-D1-expiry-1", 1, 987007, 1, "expiry", "whole-lot-keep", tEffect)
        Do ##class(OcuRush.Store.Consequence).Schedule("OCR-987007-D1-humidity-1", 1, 987007, 1, "humidity", "damp-air-dry", ..DryEffect())
        Do ##class(OcuRush.Store.Consequence).Schedule("OCR-987008-D1-expiry-1", 1, 987008, 1, "expiry", "whole-lot-keep", tEffect)
        Do ##class(OcuRush.Store.Consequence).Schedule("OCR-987007-D1-expiry-2", 1, 987007, 1, "expiry", "whole-lot-keep", {"verb": "write-off-lot", "share": 50, "after": 3, "overnight": "Lot {lot} lost {units}."})
        Set tDue = ##class(OcuRush.Store.Consequence).Due(987007, 2)
        Do $$$AssertEquals(tDue.%Size(), 2, "two consequences of the run are due on day 2: the decision's day 1 plus after 1")
        Set tLate = ##class(OcuRush.Store.Consequence).Due(987007, 4)
        Do $$$AssertEquals(tLate.%Size() _ "|" _ tLate.%Get(0).sceneId _ "|" _ tLate.%Get(0).dueDay, "1|OCR-987007-D1-expiry-2|4", "an effect with after 3 decided on day 1 is due on day 4 alone")
        Do $$$AssertEquals(tDue.%Get(0).sceneId _ "," _ tDue.%Get(1).sceneId, "OCR-987007-D1-expiry-1,OCR-987007-D1-humidity-1", "in the order of their scenes")
        Do $$$AssertEquals(tDue.%Get(0).kind _ "|" _ tDue.%Get(0).optionId _ "|" _ tDue.%Get(0).dueDay _ "|" _ tDue.%Get(0).effect.verb _ "|" _ tDue.%Get(0).effect.after, "expiry|whole-lot-keep|2|write-off-lot|1", "a due row names its kind, option, due day and effect")
        Do $$$AssertEquals(##class(OcuRush.Store.Consequence).Due(987007, 3).%Size() _ "|" _ ##class(OcuRush.Store.Consequence).Due(987009, 2).%Size(), "1|0", "the run's day-3 row is due on day 3 alone, and a run with none has none due")
        Do $$$AssertStatusNotOK(##class(OcuRush.Store.Consequence).MarkApplied(tDue.%Get(0).id, 987009, ""), "a row is not marked applied under another run")
        Do $$$AssertStatusOK(##class(OcuRush.Store.Consequence).MarkApplied(tDue.%Get(0).id, 987007, "{""scene"":""x""}"), "it is marked applied under its own run")
        Do $$$AssertStatusNotOK(##class(OcuRush.Store.Consequence).MarkApplied(tDue.%Get(0).id, 987007, ""), "and only once")
        Do $$$AssertStatusOK(##class(OcuRush.Store.Consequence).MarkApplied(tDue.%Get(1).id, 987007, ""), "a row that came to nothing is marked applied with no entry")
        Do $$$AssertEquals(##class(OcuRush.Store.Consequence).Due(987007, 2).%Size() _ "|" _ ##class(OcuRush.Store.Consequence).Overnight(987007, 2).%Size(), "0|1", "an applied row is no longer due, and only the one with an entry is listed overnight")
        Do $$$AssertEquals(##class(OcuRush.Store.Consequence).Overnight(987007, 3).%Size(), 0, "and it is listed on its due day alone, not on the next")
    } Catch ex {
        Do $$$AssertEquals($System.Status.GetOneStatusText(ex.AsStatus()), "", "the store is read and written")
    }
    TRollback
    Do $$$AssertEquals($TLevel, tLevel, "the transaction level is as it was")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.Consequence WHERE Run IN (987007, 987008)")
    Do tRS.%Next()
    Do $$$AssertEquals(+tRS.%GetData(1), 0, "the rolled-back rows are gone")
}

/// A later effect whose verb writes a product row (the three late-truck verbs land, cancel or stock a truck) is an error that names the verb, and works out no take and no line.
Method TestALaterVerbThatWritesIsAnError()
{
    Set tFacts = ##class(OcuRush.Test.EffectRule).TruckFacts()
    For tVerb = "expedite-truck", "cancel-truck", "reorder-elsewhere" {
        Set tEffect = {"verb": (tVerb), "fee": 10, "after": 1, "overnight": "It happened."}
        Set tSC = ##class(OcuRush.Engine.Later).Resolve(..Row(tEffect), tFacts, 0, .tTake, .tLines)
        Do $$$AssertStatusNotOK(tSC, tVerb _ " is an error")
        Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ ("The verb " _ tVerb _ " writes product rows"), tVerb _ ": the error names the verb")
        Do $$$AssertEquals(tTake _ "|" _ tLines.%Size(), "|0", tVerb _ ": nothing is worked out")
    }
    Set tSC = ##class(OcuRush.Engine.Later).Resolve(..Row({"verb": "give-away", "share": 50, "after": 1, "overnight": "x"}), ##class(OcuRush.Test.EffectRule).Facts(), 10, .tTake, .tLines)
    Do $$$AssertStatusNotOK(tSC, "a verb with no class is an error too")
}

/// An effect that comes to nothing writes no line and takes nothing: a write-off of a lot with 0 units left, a fee of $0.00 (a lot that costs a cent a unit, 10 units of it), a lot
/// with no quantity at all.
Method TestALaterEffectThatComesToNothingWritesNoLine()
{
    Set tFacts = ##class(OcuRush.Test.EffectRule).Facts()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Later).Resolve(..Row(..KeepEffect()), tFacts, 0, .tTake, .tLines), "a write-off of a lot with no units is worked out")
    Do $$$AssertEquals(tTake _ "|" _ tLines.%Size(), "|0", "it takes nothing and writes no line")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Later).Resolve(..Row(..DryEffect()), tFacts, 0, .tTake, .tLines), "a drying of a lot with no units is worked out")
    Do $$$AssertEquals(tTake _ "|" _ tLines.%Size(), "|0", "its fee comes to $0.00, so it writes no line")
    Set tCheap = {"lot": "LOT-2", "item": "PART010", "quantity": 10, "value": 1, "linesQuantity": 100}
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Later).Resolve(..Row(..DryEffect()), tCheap, 10, .tTake, .tLines), "a drying of 10 units at a cent each is worked out")
    Do $$$AssertEquals(tTake _ "|" _ tLines.%Size(), "|0", "1 percent of 10 cents is $0.00 at two decimals, so no line")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Later).Resolve(..Row(..KeepEffect()), tFacts, 1, .tTake, .tLines), "a write-off of the last unit is worked out")
    Do $$$AssertEquals(tTake.before _ "|" _ tTake.after _ "|" _ tLines.%Size(), "1|0|1", "half of one unit rounds up to the unit, and a line is written")
}

/// The overnight line is the content's text with each slot filled by the text of its figure: the ruled example of the Matrix word for word. The figures of
/// <method>OcuRush.Engine.Composer.LaterFigures</method> for the kit lot of 1,804 units (the part's name read from the product) carry the units the take removed, the cost as
/// minus the lines' sum, the game date and a source each, in the slots' order; a text over the limit, a slot that is not a later slot and a slot with no figure are errors.
Method TestTheOvernightLineIsFilled()
{
    Set tLot = "6742eed0-28ce-41d8-9e13-4f691b079fe2"
    Set tLine = {"verb": "write-off-lot", "account": "stock", "amount": -4961, "units": -902}
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Composer).LaterFigures("PART010", tLot, {"uid": (tLot), "before": 1804, "after": 902}, [(tLine)], "2026-12-15", {"run": 987007, "day": 2, "eventUid": "OCR-987007-D1-expiry-1"}, .tFigures), "the figures of the write-off are made")
    If '$IsObject($Get(tFigures)) Return
    Set tSlots = ""
    Set tIter = tFigures.%GetIterator()
    While tIter.%GetNext(, .tFigure) {
        Set tSlots = tSlots _ $Select(tSlots = "": "", 1: ",") _ tFigure.slot
        Set tBy(tFigure.slot) = tFigure
        Do $$$AssertTrue($IsObject(tFigure.source) && (tFigure.source.%IsDefined("rule") || tFigure.source.%IsDefined("path")), tFigure.slot _ " has a source")
    }
    Do $$$AssertEquals(tSlots, "date,item,lot,units,amount", "the figures are in the slots' order")
    Do $$$AssertEquals(tBy("units").value _ "|" _ tBy("units").text, "902|902", "the units are the take's before less its after")
    Do $$$AssertEquals(tBy("amount").value _ "|" _ tBy("amount").text, "4961|$4,961.00", "the cost is minus the lines' sum, a positive figure")
    Do $$$AssertEquals(tBy("date").text _ "|" _ tBy("date").source.rule, "December 15, 2026|the game date", "the date is the night's, from the game-date rule")
    Do $$$AssertEquals(tBy("units").source.rule, "the units the later effect took off the lot, from what the lot held after the day's world step", "the units' source is the ruled rule text")
    Do $$$AssertEquals(tBy("amount").source.rule, "what the later effect cost: minus the sum of its ledger lines, worked out from the lot's units and the part's unit cost", "the cost's source is the ruled rule text")
    Do $$$AssertEquals(tBy("item").text, "Roasted Cinnamon Almonds (8 oz)", "the part's name is the product's")
    Do $$$AssertEquals(tBy("lot").text, tLot, "the lot is the lot")
    Set tText = ##class(OcuRush.Engine.Later).Fill("OCR-7-D1-expiry-1", ..KeepEffect().overnight, tFigures)
    Do $$$AssertEquals(tText, "Lot " _ tLot _ " stayed on the shelf, too close to its expiry date to ship to customers. Overnight, 902 units of Roasted Cinnamon Almonds (8 oz) were pulled and written off, worth $4,961.00 at cost.", "the write-off line is filled exactly")
    Set tDry = [{"slot": "lot", "value": "OCR-7-D1-lot-2", "text": "OCR-7-D1-lot-2", "source": {}}, {"slot": "amount", "value": 171.6, "text": "$171.60", "source": {}}]
    Do $$$AssertEquals(##class(OcuRush.Engine.Later).Fill("OCR-7-D1-humidity-1", ..DryEffect().overnight, tDry), "The dehumidifiers kept running through the night to hold lot OCR-7-D1-lot-2 dry, which cost another $171.60.", "the drying line is filled exactly")
    Do $$$AssertTrue(..Throws("OCR-7-D1-humidity-1", "Lot {lot} moved {peak}.", tDry) [ "does not list that slot", "a slot that is not a later slot is an error that names it")
    Do $$$AssertTrue(..Throws("OCR-7-D1-humidity-1", "Lot {lot} lost {units}.", tDry) [ "no figure", "a later slot with no figure is an error")
    Do $$$AssertTrue(..Throws("OCR-7-D1-humidity-1", "Lot {lot} {amount}.", tDry) = "", "a line with figures for its slots is not")
    Set tLong = $Translate($Justify("", ##class(OcuRush.Engine.Composer).#OVERNIGHTMAX), " ", "x")
    Do $$$AssertEquals(##class(OcuRush.Engine.Composer).#OVERNIGHTMAX, 512, "the limit of an overnight line is 512 characters")
    Do $$$AssertEquals(..Throws("OCR-7-D1-humidity-1", tLong, tDry), "", "a line of 512 characters is within the limit")
    Do $$$AssertTrue(..Throws("OCR-7-D1-humidity-1", tLong _ "x", tDry) [ "512", "a line of 513 characters is over it, and is never cut short")
}

/// The text of the error that <method>OcuRush.Engine.Later.Fill</method> throws for <var>text</var> with <var>figures</var>, "" when it does not throw.
ClassMethod Throws(sceneId As %String, text As %String, figures As %DynamicArray) As %String
{
    Try {
        Do ##class(OcuRush.Engine.Later).Fill(sceneId, text, figures)
    } Catch ex {
        Return $System.Status.GetOneStatusText(ex.AsStatus())
    }
    Return ""
}

}
