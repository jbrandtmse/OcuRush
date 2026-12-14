/// Pins what a choice that comes back on a later day does (Story 3.4, U-61; AD-2, AD-5, AD-13, AD-16) with real HTTP as the unprivileged web user on an installed instance whose active season is
/// <b>fixture-3day</b>: the fixture's <b>damp-air-dry</b> adds a later fee of 1 percent one day after the choice, and <b>whole-lot-keep</b> a later write-off of half the lot. The choice stores one
/// <class>OcuRush.Store.Consequence</class> row for each and writes nothing else for it that day; the next day's phase 1 writes the lot and the ledger line (with the causing scene, option and verb) and
/// <b>GET /state</b> lists the consequence under <b>overnight</b>, its text and figures equal to an independent read of the product. Phase 1 in-process (a refused or failed commit writes nothing and leaves
/// the row <b>scheduled</b>; a good one commits the lot and ledger writes with the game row at <b>raising</b>), and a reset (no row is left, an old run's row is never applied). The product is read
/// through the data API, which a test may use, and the store by SQL.
Class OcuRush.Test.LaterScene Extends OcuRush.Test.SupplierSceneCase
{

/// The first option of the fixture's expiry scene (<b>whole-lot-markdown</b>, no later effect).
Parameter MARKDOWN = 0;

/// The index of the fixture's <b>whole-lot-donate</b>, the option that gives half of the lot away that day and has no later effect.
Parameter DONATE = 1;

/// The index of the fixture's <b>whole-lot-keep</b>, the option that writes half of the lot off the next day.
Parameter KEEP = 2;

/// The index of the fixture's <b>damp-air-dry</b>, the option that pays a later fee.
Parameter DRY = 1;

/// The consequence rows of run <var>run</var> as one text, <b>scene|seq|option|dueDay|status|hasView</b> for each row, in scene and place order, separated by semicolons.
ClassMethod Rows(run As %Integer) As %String
{
    Set tText = ""
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT SceneId, Seq, OptionId, DueDay, Status, LENGTH(""View"") FROM OcuRush_Store.Consequence WHERE Run = ? ORDER BY SceneId, Seq", run)
    While tRS.%Next() {
        Set tText = tText _ $Select(tText = "": "", 1: ";") _ tRS.%GetData(1) _ "|" _ tRS.%GetData(2) _ "|" _ tRS.%GetData(3) _ "|" _ tRS.%GetData(4) _ "|" _ $ZConvert(tRS.%GetData(5), "L") _ "|" _ (+tRS.%GetData(6) > 0)
    }
    Return tText
}

/// The product's ledger row <var>uid</var>, "" when it cannot be read.
ClassMethod LedgerRow(uid As %String) As %DynamicObject
{
    Set tSC = ##class(OcuRush.Product.Dataset).GetRecord("rushledgers", uid, .tRow)
    Return $Select($$$ISOK(tSC) && $IsObject($Get(tRow)): tRow, 1: "")
}

/// The name of the part <var>item</var> as the product holds it.
ClassMethod PartName(item As %String) As %String
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).GetRecord("products", item, .tProduct))
    Return tProduct.name
}

/// Dollars as the figures write them: <b>$171.60</b>.
ClassMethod Dollars(amount As %Numeric) As %String
{
    Return "$" _ $FNumber(amount, ",", 2)
}

/// Asserts the shape of an overnight entry <var>entry</var> that the state lists: its keys, the scene, option and verb of the choice that caused it, the date it was made on, the line uids it
/// holds, and that each of its five figures has a source (a record's path or a rule's words and paths). <var>label</var> starts each message.
Method AssertEntry(entry As %DynamicObject, sceneId As %String, optionId As %String, verb As %String, ledger As %String, label As %String)
{
    Do $$$AssertEquals(..Keys(entry), "scene,option,verb,decidedOn,text,figures,ledger", label _ "the consequence has its keys")
    Do $$$AssertEquals(entry.scene _ "|" _ entry.option _ "|" _ entry.verb _ "|" _ entry.decidedOn, sceneId _ "|" _ optionId _ "|" _ verb _ "|2026-12-14", label _ "it names the scene, option and verb that caused it and the date of the choice")
    Do $$$AssertEquals(entry.ledger.%ToJSON(), "[""" _ ledger _ """]", label _ "it names the uid of the ledger line it wrote")
    Set tSlots = "", tIter = entry.figures.%GetIterator()
    While tIter.%GetNext(, .tFigure) {
        Set tSlots = tSlots _ $Select(tSlots = "": "", 1: ",") _ tFigure.slot
        Do $$$AssertTrue($IsObject(tFigure.source) && (tFigure.source.%IsDefined("rule") || tFigure.source.%IsDefined("path")), label _ tFigure.slot _ " has a source: a rule or a record's path")
    }
    Do $$$AssertEquals(tSlots, "date,item,lot,units,amount", label _ "its figures are the slots of the overnight line, in order")
}

/// AC 1 and AC 2, the fee: on day 1 <b>damp-air-dry</b> is chosen (today's fee of 2 percent and a later one of 1 percent, one day on) and the expiry scene's first option. Day 1 writes one
/// consequence row, <b>scheduled</b> for day 2, and today's <b>fees</b> line only. With a second row due on day 2 whose scene's facts cannot be read, the advance is answered 500
/// and writes nothing (the game stays at day 1, both rows <b>scheduled</b>, the lot and the ledger as they were). With that row removed, advancing to day 2 over HTTP writes, in phase 1, the ledger line
/// <b>&lt;scene&gt;-later1-L1</b> of day 2 (the game date 2026-12-15, the scene, the option <b>damp-air-dry</b>, the verb <b>dry-lot</b>, <b>fees</b>, minus 1 percent of the lot's worth at cost on the units it
/// holds after day 2's world step, no units, the payload with the fee and the day of the choice), marks the row <b>applied</b>, and <b>GET /state</b> lists it in <b>overnight</b>
/// with the exact text, figures that equal an independent read, and the uid of the line. The scene's ledger holds no other line, and the state fits the shape file.
Method TestADryingChoiceComesBackTheNextMorning()
{
    If '..Advance(.tOne) Return
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tScene = ..SceneOf(tOne, "humidity")
    If '$$$AssertTrue($IsObject(tScene), "day 1 has a humidity scene") Return
    Do $$$AssertEquals(tOne.%GetTypeOf("overnight"), "object", "day 1's state has an overnight object")
    Do $$$AssertEquals(tOne.overnight.day _ "|" _ tOne.overnight.date _ "|" _ tOne.overnight.consequences.%Size(), "1|2026-12-14|0", "with nothing that came back on day 1")
    Set tLot = ##class(OcuRush.Test.HumidityScene).LeadLot(tOne.game.date, .tItem, .tUnits)
    Do $$$AssertEquals(tUnits, 2860, "the lot at stake holds 2,860 units")
    Set tWorth = ##class(OcuRush.Test.Scene).UnitValue(tItem, tUnits)
    If '..ChooseDay(tOne, 0, "", ..#MARKDOWN, ..#DRY) Return
    Do $$$AssertEquals(..Rows(tRun), tScene.id _ "|1|damp-air-dry|2|scheduled|0", "the choice stored one consequence, scheduled for day 2, with no entry yet")
    Do $$$AssertEquals(..Ledger(tScene.id), "L1|fees||" _ (-$Number(tWorth * 2 / 100, 2)), "the day's ledger holds today's fee alone")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), tUnits, "and the lot is as it was")
    Set tUnread = "OCR-" _ tRun _ "-D1-zzz-1"
    Do ##class(OcuRush.Store.Consequence).Schedule(tUnread, 1, tRun, 1, "expiry", "whole-lot-keep", {"verb": "write-off-lot", "share": 50, "after": 1, "overnight": "Lot {lot} lost {units}."})
    Do $$$AssertEquals(..Post("/day/advance", .tFailed), 500, "an advance with a due consequence whose scene's facts cannot be read is answered 500")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Status, "1|open", "the game is still at day 1, open")
    Do $$$AssertEquals(..Rows(tRun), tScene.id _ "|1|damp-air-dry|2|scheduled|0;" _ tUnread _ "|1|whole-lot-keep|2|scheduled|0", "both rows are still scheduled, with no entry")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LedgerRows(tScene.id).%Size() _ "|" _ ##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), "1|" _ tUnits, "and nothing was written: the scene's ledger holds today's fee alone, and the lot is as it was")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.Consequence WHERE SceneId = ?", tUnread)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the unreadable row is removed, and the advance is tried again")
    If '..Advance(.tTwo) Return
    Do $$$AssertEquals(tTwo.game.day _ "|" _ tTwo.game.date, "2|2026-12-15", "the game is at day 2")
    Set tUnitsTwo = ##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot)
    Set tFee = $Number(##class(OcuRush.Test.Scene).UnitValue(tItem, tUnitsTwo) * 1 / 100, 2)
    Do $$$AssertEquals(tUnitsTwo _ "|" _ tFee, "2860|171.6", "after day 2's world step the lot holds 2,860 units, and 1 percent of its worth is $171.60")
    Set tUid = tScene.id _ "-later1-L1"
    Set tRows = ##class(OcuRush.Test.ChoiceApplied).LedgerRows(tScene.id)
    Do $$$AssertEquals(tRows.%Size(), 2, "the scene's ledger holds its two lines and no other")
    Set tRow = ..LedgerRow(tUid)
    If '$$$AssertTrue($IsObject(tRow), "the later line is in the product") Return
    Do $$$AssertEquals(tRow.day _ "|" _ $Extract(tRow.gameDate, 1, 10) _ "|" _ tRow.sceneId _ "|" _ tRow.optionId _ "|" _ tRow.verb _ "|" _ tRow.account, "2|2026-12-15|" _ tScene.id _ "|damp-air-dry|dry-lot|fees", "it is a line of day 2 with the causing scene, option and verb")
    Do $$$AssertEquals(+tRow.amount _ "|" _ tRow.%Get("units"), (-tFee) _ "|", "of minus the fee and no units")
    Set tPayload = {}.%FromJSON(tRow.payload)
    Do $$$AssertEquals(tPayload.%ToJSON(), "{""lot"":""" _ tLot _ """,""item"":""" _ tItem _ """,""fee"":1,""decidedDay"":1}", "its payload names the lot, the part, the fee and the day of the choice")
    Do $$$AssertEquals(..Rows(tRun), tScene.id _ "|1|damp-air-dry|2|applied|1", "the row is applied, with its entry")
    Do $$$AssertEquals(tTwo.%GetTypeOf("overnight"), "object", "day 2's state has an overnight object")
    Do $$$AssertEquals(..Keys(tTwo.overnight) _ "|" _ tTwo.overnight.day _ "|" _ tTwo.overnight.date, "day,date,consequences|2|2026-12-15", "it is the day and its date and the consequences")
    Do $$$AssertEquals(tTwo.overnight.consequences.%Size(), 1, "exactly one consequence came back")
    Set tEntry = tTwo.overnight.consequences.%Get(0)
    Do ..AssertEntry(tEntry, tScene.id, "damp-air-dry", "dry-lot", tUid, "the drying: ")
    Do $$$AssertEquals(tEntry.text, "The dehumidifiers kept running through the night to hold lot " _ tLot _ " dry, which cost another " _ ..Dollars(tFee) _ ".", "the line is the content's, filled with the lot and the cost")
    Set tIter = tEntry.figures.%GetIterator()
    While tIter.%GetNext(, .tFigure) {
        Set tBy(tFigure.slot) = tFigure
    }
    Do $$$AssertEquals(tBy("date").text _ "|" _ tBy("lot").text _ "|" _ tBy("item").text _ "|" _ tBy("units").text _ "|" _ tBy("amount").text, "December 15, 2026|" _ tLot _ "|" _ ..PartName(tItem) _ "|0|" _ ..Dollars(tFee), "the figures equal an independent read: the night's date, the lot, the part's name, no units and the cost")
    Do $$$AssertEquals(tBy("amount").value, tFee, "the cost's value is the fee")
    Do $$$AssertEquals(..SourceText(tBy("item").source), "GET /api/SC/scdata/v1/products/" _ tItem _ " name", "the part's name comes from the product's record")
    Do $$$AssertEquals(..SourceText(tBy("date").source), "rule ", "the date is the game date")
    Do $$$AssertTrue($Extract(..SourceText(tBy("amount").source), 1, 5) = "rule ", "the cost is a game rule over the lot and the part's purchase lines")
    Do $$$AssertEquals(..Get("/state", .tAgain), 200, "the state is read again")
    Do $$$AssertEquals(tAgain.overnight.%ToJSON(), tTwo.overnight.%ToJSON(), "and tells the same overnight")
}

/// AC 1 and AC 2, the write-off, in a game of its own: on day 1 <b>whole-lot-keep</b> is chosen (the lot of 1,804 units stays, and its outcome text does not change) and the humidity scene's first option.
/// Day 1 writes nothing to the product for it (the lot holds its 1,804 units, the scene's ledger is empty) and stores a row for day 2. Day 2's phase 1 takes the lot to 902 units and writes
/// <b>&lt;scene&gt;-later1-L1</b>: a <b>stock</b> line of minus 902 units and minus their cost. <b>overnight</b> names the lot, the 902 units, the part and the cost, from an independent read.
Method TestAKeptLotIsWrittenOffTheNextMorning()
{
    If '..Advance(.tOne) Return
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tScene = ..SceneOf(tOne, "expiry")
    If '$$$AssertTrue($IsObject(tScene), "day 1 has an expiry scene") Return
    Set tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tScene.id)
    Set tItem = "PART010"
    Do $$$AssertEquals(tLot _ "|" _ ##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), "6742eed0-28ce-41d8-9e13-4f691b079fe2|1804", "the lot at stake holds 1,804 units")
    If '..ChooseDay(tOne, 0, "", ..#KEEP, 0) Return
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot) _ "|" _ ##class(OcuRush.Test.ChoiceApplied).LedgerRows(tScene.id).%Size(), "1804|0", "the choice writes nothing to the product that day")
    Do $$$AssertEquals(..Rows(tRun), tScene.id _ "|1|whole-lot-keep|2|scheduled|0", "it stored one consequence, scheduled for day 2")
    Do $$$AssertEquals(..Get("/state", .tKept), 200, "the state is read after the choice")
    Do $$$AssertEquals(..SceneOf(tKept, "expiry").decision.outcome, "The lot stays in stock, and packing still takes lot " _ ..Figure(..SceneOf(tKept, "expiry"), "nextLot").text _ " first.", "the option's outcome text is as it was ruled")
    If '..Advance(.tTwo) Return
    Set tCost = ##class(OcuRush.Test.Scene).UnitValue(tItem, 902)
    Do $$$AssertEquals(tCost, 4961, "902 units at cost are $4,961.00")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), 902, "day 2's phase 1 took the lot from 1,804 units to 902")
    Set tUid = tScene.id _ "-later1-L1"
    Do $$$AssertEquals(..Ledger(tScene.id), "later1-L1|stock|-902|" _ (-tCost), "the scene's ledger holds the one stock line, of minus 902 units at cost")
    Set tRow = ..LedgerRow(tUid)
    If '$$$AssertTrue($IsObject(tRow), "the line is in the product") Return
    Do $$$AssertEquals(tRow.day _ "|" _ $Extract(tRow.gameDate, 1, 10) _ "|" _ tRow.sceneId _ "|" _ tRow.optionId _ "|" _ tRow.verb _ "|" _ tRow.account, "2|2026-12-15|" _ tScene.id _ "|whole-lot-keep|write-off-lot|stock", "it is a line of day 2 with the causing scene, option and verb")
    Do $$$AssertEquals(tRow.units _ "|" _ +tRow.amount, "-902|" _ (-tCost), "of minus 902 units and minus their cost")
    Do $$$AssertEquals({}.%FromJSON(tRow.payload).%ToJSON(), "{""lot"":""" _ tLot _ """,""item"":""PART010"",""share"":50,""decidedDay"":1}", "its payload names the lot, the part, the share and the day of the choice")
    Do $$$AssertEquals(..Rows(tRun), tScene.id _ "|1|whole-lot-keep|2|applied|1", "the row is applied")
    Do $$$AssertEquals(tTwo.overnight.day _ "|" _ tTwo.overnight.date _ "|" _ tTwo.overnight.consequences.%Size(), "2|2026-12-15|1", "day 2's overnight holds one consequence")
    Set tLaterReads = {}.%FromJSON(##class(OcuRush.Test.ApiCase).CallRows(tRun, 2, tScene.id))
    Do $$$AssertTrue(tLaterReads.%Size() > 0, "the write-off's product reads are in the call log under the causing scene's uid and day 2: " _ tLaterReads.%Size())
    Do $$$AssertTrue(tTwo.scenes.%Size() > 0, "day 2 has scenes to list the reads")
    Set tTwoIter = tTwo.scenes.%GetIterator()
    While tTwoIter.%GetNext(, .tTwoScene) {
        Set tText = tTwoScene.real.dayCalls.%ToJSON()
        Set tHolds = 1, tAt = 0, tReadIter = tLaterReads.%GetIterator()
        While tReadIter.%GetNext(, .tRead) {
            Set tFrom = $Find(tText, tRead.%ToJSON(), tAt + 1)
            If tFrom = 0 Set tHolds = 0 Quit
            Set tAt = tFrom - 1
        }
        Do $$$AssertTrue(tHolds, "the day-2 scene " _ tTwoScene.id _ " lists every one of the later effect's reads in dayCalls, in log order")
    }
    Set tEntry = tTwo.overnight.consequences.%Get(0)
    Do ..AssertEntry(tEntry, tScene.id, "whole-lot-keep", "write-off-lot", tUid, "the write-off: ")
    Do $$$AssertEquals(tEntry.text, "Lot " _ tLot _ " stayed on the shelf, too close to its expiry date to ship to customers. Overnight, 902 units of " _ ..PartName(tItem) _ " were pulled and written off, worth " _ ..Dollars(tCost) _ " at cost.", "the line names the lot, the units, the part and the cost")
    Set tIter = tEntry.figures.%GetIterator()
    While tIter.%GetNext(, .tFigure) {
        Set tBy(tFigure.slot) = tFigure
    }
    Do $$$AssertEquals(tBy("units").value _ "|" _ tBy("amount").value, "902|" _ tCost, "the figures' values are the units and the cost")
}

/// AC 3, phase 1 in-process: with the keep and the dry choices of day 1 applied, the day-2 plan and its consequences are worked out (<method>OcuRush.Engine.Later.Work</method>: two entries, the lot's
/// quantity taken from the plan's after-step stock). A phase 1 that is refused (the plan of another run) and one that fails after the world step and the consequences were written (an event whose uid is
/// not a game uid, and a consequence whose row cannot be marked applied, after the world step and the first consequence's writes) each write nothing: the lot, the ledger and the rows are as they were, and the rows stay <b>scheduled</b>. A good phase 1 commits the lot and ledger writes with the game row at
/// <b>raising</b>, and the rows <b>applied</b>; <b>Reset.SyncCubes</b> follows, as after any in-process day. The row a failure is charged to (Story 4.0): a failed work names the row whose work failed, a phase 1
/// that fails in a consequence's write names that consequence's row, and a phase 1 that fails after the consequences were written, a good work and a good phase 1 name none.
Method TestAConsequenceIsPartOfPhaseOne()
{
    If '..Advance(.tOne) Return
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tKeep = ..SceneOf(tOne, "expiry"), tDry = ..SceneOf(tOne, "humidity")
    If '$$$AssertTrue($IsObject(tKeep) && $IsObject(tDry), "day 1 has the expiry and the humidity scene") Return
    Set tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tKeep.id)
    If '..ChooseDay(tOne, 0, "", ..#KEEP, ..#DRY) Return
    Do $$$AssertStatusOK(##class(OcuRush.Engine.World).Plan(2, .tPlan, .tStock), "day 2 is planned")
    If '$IsObject($Get(tPlan)) Return
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Later).Work(tRun, 2, tPlan.date, tStock, .tEntries, .tAfter, .tWorkFailed), "the day's consequences are worked out before the lock")
    Do $$$AssertEquals(tWorkFailed, "", "and the work names no failed row")
    If '$$$AssertEquals(tEntries.%Size(), 2, "two consequences are due on day 2") Return
    Set tFirst = tEntries.%Get(0), tSecond = tEntries.%Get(1)
    Do $$$AssertEquals(tFirst.sceneId _ "|" _ tFirst.take.uid _ "|" _ tFirst.take.before _ "|" _ tFirst.take.after _ "|" _ tFirst.lines.%Size() _ "|" _ $IsObject(tFirst.view), tKeep.id _ "|" _ tLot _ "|1804|902|1|1", "the write-off takes 902 of the 1,804 units the plan's stock holds")
    Do $$$AssertEquals(tSecond.sceneId _ "|" _ tSecond.take _ "|" _ tSecond.lines.%Size() _ "|" _ $IsObject(tSecond.view), tDry.id _ "||1|1", "the fee takes no units")
    Set tQuantity = "", tIter = tAfter.%GetIterator()
    While tIter.%GetNext(, .tLotRecord) {
        If tLotRecord.uid = tLot Set tQuantity = tLotRecord.quantity
    }
    Do $$$AssertEquals(tQuantity, 902, "the stock the detectors read holds the lot as the consequences leave it")
    Set tAltered = [].%FromJSON(tStock.%ToJSON())
    Set tIter = tAltered.%GetIterator()
    While tIter.%GetNext(, .tLotRecord) {
        If tLotRecord.uid = tLot Set tLotRecord.quantity = 1000
    }
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Later).Work(tRun, 2, tPlan.date, tAltered, .tOther, .tOtherAfter), "the consequences are worked out on a stock that holds 1,000 units of the lot")
    Do $$$AssertEquals(tOther.%Get(0).take.before _ "|" _ tOther.%Get(0).take.after, "1000|500", "the write-off works from the stock's quantity, not from the quantity the product holds")
    Set tLevelRows = $TLevel
    TStart
    Try {
        Do ##class(OcuRush.Store.Consequence).Schedule(tKeep.id, 2, tRun, 1, "expiry", "whole-lot-keep", {"verb": "write-off-lot", "share": 50, "after": 1, "overnight": "Lot {lot} lost {units}."})
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Later).Work(tRun, 2, tPlan.date, tStock, .tChained, .tChainedAfter), "three consequences are worked out, two on one lot")
        Do $$$AssertEquals(tChained.%Size() _ "|" _ tChained.%Get(0).take.before _ "|" _ tChained.%Get(0).take.after _ "|" _ tChained.%Get(1).take.before _ "|" _ tChained.%Get(1).take.after, "3|1804|902|902|451", "the second write-off on the lot works from what the first left")
        Do $$$AssertEquals(tChained.%Get(1).lines.%Get(0).uid, tKeep.id _ "-later2-L1", "its line is numbered by its own place")
    } Catch ex {
        Do $$$AssertEquals($System.Status.GetOneStatusText(ex.AsStatus()), "", "the chained row is stored")
    }
    TRollback
    Do $$$AssertEquals($TLevel, tLevelRows, "the transaction level is as it was")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot) _ "|" _ ..Rows(tRun), "1804|" _ tKeep.id _ "|1|whole-lot-keep|2|scheduled|0;" _ tDry.id _ "|1|damp-air-dry|2|scheduled|0", "nothing was written by working them out")
    Set tEmpty = [].%FromJSON(tStock.%ToJSON())
    Set tIter = tEmpty.%GetIterator()
    While tIter.%GetNext(, .tLotRecord) {
        If tLotRecord.uid = tLot Set tLotRecord.quantity = 0
    }
    Set tLevelRows = $TLevel
    TStart
    Try {
        Do ##class(OcuRush.Store.Consequence).Schedule(tKeep.id, 3, tRun, 3, "expiry", "whole-lot-keep", {"verb": "write-off-lot", "share": 50, "after": 1, "overnight": "Lot {lot} lost {units}."})
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Later).Work(tRun, 2, tPlan.date, tEmpty, .tNothing, .tNothingAfter), "the consequences are worked out on a stock that holds none of the kept lot, with one more due after the season")
        Do $$$AssertEquals(tNothing.%Size() _ "|" _ tNothing.%Get(0).take _ "|" _ tNothing.%Get(0).lines.%Size() _ "|" _ tNothing.%Get(0).view _ "|" _ $IsObject(tNothing.%Get(1).view), "2||0||1", "the write-off of an empty lot comes to nothing: no take, no line, no entry, and the fee has its entry")
        $$$ThrowOnError(##class(OcuRush.Engine.Later).Apply(tRun, 2, tPlan.date, tNothing))
        Do $$$AssertEquals(..Rows(tRun), tKeep.id _ "|1|whole-lot-keep|2|applied|0;" _ tKeep.id _ "|3|whole-lot-keep|4|scheduled|0;" _ tDry.id _ "|1|damp-air-dry|2|applied|1", "the row that came to nothing is applied with no entry, the fee's is applied with one, and the row due after the season stays scheduled")
        Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot) _ "|" _ ##class(OcuRush.Test.ChoiceApplied).LedgerRows(tKeep.id).%Size() _ "|" _ ##class(OcuRush.Store.Consequence).Overnight(tRun, 2).%Size(), "1804|0|1", "it wrote no lot and no line, and the night lists only the fee")
    } Catch ex {
        Do $$$AssertEquals($System.Status.GetOneStatusText(ex.AsStatus()), "", "the consequences that come to nothing are applied")
    }
    TRollback
    Do $$$AssertEquals($TLevel, tLevelRows, "the transaction level is as it was after the empty lot")
    TStart
    Try {
        Do ##class(OcuRush.Store.Consequence).Schedule(tKeep.id, 4, tRun, 1, "expiry", "whole-lot-keep", {"verb": "give-away", "share": 50, "after": 1, "overnight": "Lot {lot} lost {units}."})
        Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Later).Work(tRun, 2, tPlan.date, tStock, .tFailed, .tFailedAfter, .tFailedRow), "a due consequence of a verb with no class fails the day's work")
        Do $$$AssertEquals(tFailed.%Size(), 0, "and leaves no entry")
        Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Consequence WHERE ID = ? AND SceneId = ? AND Seq = 4", tFailedRow, tKeep.id), 1, "and names that row as the failed one, not a row worked out before it")
    } Catch ex {
        Do $$$AssertEquals($System.Status.GetOneStatusText(ex.AsStatus()), "", "the row of an unknown verb is stored")
    }
    TRollback
    TStart
    Try {
        Do ##class(OcuRush.Store.Consequence).Schedule("OCR-" _ tRun _ "-D1-zzz-1", 1, tRun, 1, "expiry", "whole-lot-keep", {"verb": "write-off-lot", "share": 50, "after": 1, "overnight": "Lot {lot} lost {units}."})
        Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Later).Work(tRun, 2, tPlan.date, tStock, .tUnread, .tUnreadAfter, .tUnreadRow), "a due consequence whose scene's facts cannot be read fails the day's work")
        Do $$$AssertEquals(tUnread.%Size(), 0, "and leaves no entry, though the two rows before it were worked out")
        Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Consequence WHERE ID = ? AND SceneId = ?", tUnreadRow, "OCR-" _ tRun _ "-D1-zzz-1"), 1, "and names that row as the failed one")
    } Catch ex {
        Do $$$AssertEquals($System.Status.GetOneStatusText(ex.AsStatus()), "", "the row of an unknown scene is stored")
    }
    TRollback
    Do $$$AssertEquals($TLevel, tLevelRows, "the transaction level is as it was after the failed day's work")
    Set tLevel = $TLevel
    Set tStale = {}.%FromJSON(tPlan.%ToJSON())
    Set tStale.run = tRun + 1
    Set tSC = ##class(OcuRush.Engine.Advance).Commit(tStale, [], .tRefusal, tEntries)
    Do $$$AssertStatusNotOK(tSC, "phase 1 of another run's plan is refused")
    Do $$$AssertEquals(tRefusal, "game-moved-on", "with the code game-moved-on")
    Do ..AssertUntouched(tRun, tLot, tKeep.id, tDry.id, tLevel, "after the refusal: ")
    Set tSC = ##class(OcuRush.Engine.Advance).Commit(tPlan, [{"uid": "BAD-1", "kind": "expiry", "scene": "expiry-whole-lot", "facts": {}}], .tRefusal, tEntries, .tCommitFailed)
    Do $$$AssertStatusNotOK(tSC, "phase 1 fails when the event write fails after the world step and the consequences were written")
    Do $$$AssertEquals(tRefusal, "", "the failure is not a refusal")
    Do $$$AssertEquals(tCommitFailed, "", "and no consequence row is named for it: the consequences' writes had succeeded")
    Do ..AssertUntouched(tRun, tLot, tKeep.id, tDry.id, tLevel, "after the failure: ")
    Set tBad = [].%FromJSON(tEntries.%ToJSON())
    Do tBad.%Get(1).%Set("id", "999999")
    Set tSC = ##class(OcuRush.Engine.Advance).Commit(tPlan, [], .tRefusal, tBad, .tBadFailed)
    Do $$$AssertStatusNotOK(tSC, "phase 1 fails when the second consequence's row cannot be marked applied, after the world step, the first consequence's writes and the lot were written")
    Do $$$AssertEquals(tRefusal, "", "the failure is not a refusal either")
    Do $$$AssertEquals(tBadFailed, "999999", "and the row named for it is the second consequence's")
    Do ..AssertUntouched(tRun, tLot, tKeep.id, tDry.id, tLevel, "after the failed consequence: ")
    Set tSC = ##class(OcuRush.Engine.Advance).Commit(tPlan, [], .tRefusal, tEntries, .tGoodFailed)
    Do $$$AssertStatusOK(tSC, "phase 1 commits")
    Do $$$AssertEquals(tGoodFailed, "", "and names no failed row")
    Do $$$AssertEquals(tRefusal, "", "with no refusal")
    Do $$$AssertEquals($TLevel _ "|" _ ##class(OcuRush.Engine.WorldLock).Held(), tLevel _ "|0", "the transaction level is as it was and the lock is released")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Date _ "|" _ tGame.Status, "2|2026-12-15|raising", "the game is at day 2, raising, when the writes are committed")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), 902, "the lot was written down in the same commit")
    Do $$$AssertEquals(..Ledger(tKeep.id), "later1-L1|stock|-902|-4961", "and its ledger line")
    Do $$$AssertEquals($Piece(..Ledger(tDry.id), ";", 2), "later1-L1|fees||-171.6", "and the fee's")
    Do $$$AssertEquals(..Rows(tRun), tKeep.id _ "|1|whole-lot-keep|2|applied|1;" _ tDry.id _ "|1|damp-air-dry|2|applied|1", "the rows are applied, each with its entry")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes(), "the cubes are synchronized after the in-process day")
}

/// Asserts that a failed or refused phase 1 left everything of the consequences as it was (the keep lot at 1,804 units, the two scenes' ledgers at their day-1 lines, the two rows <b>scheduled</b>),
/// the transaction level at <var>level</var> and the lock free. <var>label</var> starts each message.
Method AssertUntouched(run As %Integer, lot As %String, keepId As %String, dryId As %String, level As %Integer, label As %String)
{
    Do $$$AssertEquals($TLevel _ "|" _ ##class(OcuRush.Engine.WorldLock).Held(), level _ "|0", label _ "the transaction level is as it was and the lock is released")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(lot) _ "|" _ ##class(OcuRush.Test.ChoiceApplied).LedgerRows(keepId).%Size() _ "|" _ ##class(OcuRush.Test.ChoiceApplied).LedgerRows(dryId).%Size(), "1804|0|1", label _ "the lot, the write-off's ledger and the fee's ledger are as they were")
    Do $$$AssertEquals(..Rows(run), keepId _ "|1|whole-lot-keep|2|scheduled|0;" _ dryId _ "|1|damp-air-dry|2|scheduled|0", label _ "the two consequences are still scheduled, with no entry")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Status, "1|open", label _ "the game is still at day 1, open")
}

/// AC 6: the keep and the dry choices of day 1 store two rows, and a new game while they are <b>scheduled</b> leaves no consequence row and the starting fingerprint. In the new game a
/// row of another run (an old game's) on this game's own expiry scene, due on day 2, is never applied by this run's advance: with the donation chosen on day 1 (half of the lot stays), day 2's
/// overnight is empty, the old row is still <b>scheduled</b>, and no ledger line or lot write is made for it (the lot and the scene's ledger are as the donation left them). A new game then
/// clears that row too, and the starting fingerprint returns.
Method TestAResetRemovesEveryScheduledConsequence()
{
    If '..Advance(.tOne) Return
    Set tKeep = ..SceneOf(tOne, "expiry"), tDry = ..SceneOf(tOne, "humidity")
    If '$$$AssertTrue($IsObject(tKeep) && $IsObject(tDry), "day 1 has the expiry and the humidity scene") Return
    If '..ChooseDay(tOne, 0, "", ..#KEEP, ..#DRY) Return
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Consequence WHERE Status = 'scheduled'"), 2, "the choices of day 1 stored two scheduled consequences")
    Do ##class(OcuRush.Test.SupplierOnTimeGame).Settle()
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Consequence"), 0, "no consequence row is left")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tNow), "the fingerprint is read")
    Do $$$AssertEquals(##class(OcuRush.Engine.Snapshot).Differences(tNow, ##class(OcuRush.Engine.Snapshot).Starting()), "", "and is the starting one")
    If '..Advance(.tTwo) Return
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tScene = ..SceneOf(tTwo, "expiry")
    Set tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tScene.id)
    If '..ChooseDay(tTwo, 0, "", ..#DONATE, 0) Return
    Set tOldRun = tRun + 1000
    Do ##class(OcuRush.Store.Consequence).Schedule(tScene.id, 1, tOldRun, 1, "expiry", "whole-lot-keep", {"verb": "write-off-lot", "share": 50, "after": 1, "overnight": "Lot {lot} was lost."})
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Consequence"), 1, "the old run's row, on this game's expiry scene, is the only one stored")
    Set tBefore = ##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot)
    Do $$$AssertEquals(tBefore, 902, "the donation left half of the lot's 1,804 units, which a write-off would halve again")
    If '..Advance(.tThree) Return
    Do $$$AssertEquals(tThree.overnight.day _ "|" _ tThree.overnight.date _ "|" _ tThree.overnight.consequences.%ToJSON(), "2|2026-12-15|[]", "the new game's day 2 applies nothing: its overnight is empty")
    Do $$$AssertEquals(..Rows(tOldRun), tScene.id _ "|1|whole-lot-keep|2|scheduled|0", "the old run's row was not applied: it is still scheduled")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LedgerRows(tScene.id).%Size() _ "|" _ ##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), "1|" _ tBefore, "no ledger line or lot write was made for it: the donation's one line is the scene's only, and the lot is as the donation left it")
    Do ##class(OcuRush.Test.SupplierOnTimeGame).Settle()
    Do $$$AssertEquals(..Post("/game", .tNewer), 200, "a new game is answered 200 again")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.Consequence"), 0, "no consequence row is left, the old run's included")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tAgain), "the fingerprint is read again")
    Do $$$AssertEquals(##class(OcuRush.Engine.Snapshot).Differences(tAgain, ##class(OcuRush.Engine.Snapshot).Starting()), "", "and is the starting one again")
}

}
