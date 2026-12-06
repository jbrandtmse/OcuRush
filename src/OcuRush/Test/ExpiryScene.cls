/// Pins the expiry scene's next good lot and its three verbs (Story 3.2b, AD-14, AD-8, AD-1), over real unauthenticated HTTP on an installed
/// instance whose active season is <b>fixture-3day</b>. Each day's expiry scene names the lot that <b>GET /ocurush/api/lots/next/&lt;lead part&gt;</b>
/// answers for the same date, in its four next-lot figures with their sources, in its situation and in its event row's payload, and the lot is
/// the one that <method>OcuRush.Test.SeasonActivation.Figures</method> computes independently from the stock as the product holds it then. The
/// choices over HTTP write each verb's ledger lines and change the lot's units: of the fingerprint's tables only <b>SC_Data.ProductInventory</b>, whose
/// units move by the lot's change, and <b>SC_Data.RushLedger</b> differ. Each test starts from a reset game and waits for the product's confirmations
/// before the clean-up resets it.
Class OcuRush.Test.ExpiryScene Extends OcuRush.Test.SupplierSceneCase
{

/// The lead part of the expiry event of day 1 of the fixture.
Parameter PARTONE = "PART010";

/// The lead part of the expiry event of day 2.
Parameter PARTTWO = "PART012";

/// The lead part of the expiry event of day 3.
Parameter PARTTHREE = "PART011";

/// The next good lot of <var>scene</var> (the day's expiry scene of <var>state</var>) as the scene, the route and the stock say it: asserts that the route
/// <b>GET /lots/next/&lt;part&gt;?asOf=&lt;game date&gt;</b> answers the lot whose uid the independent reference computes from the stock, that the four next-lot
/// figures are that lot's uid, quantity, expiry date and days left, in the texts of the composer's forms and with their sources, that the event's payload
/// names the same lot, that the situation names it, and that the call log holds one read of its record with the run, the day and the scene id.
/// Returns the lot's uid, "" when it could not be read.
Method AssertNamesTheRoutesLot(state As %DynamicObject, scene As %DynamicObject, day As %Integer, part As %String) As %String
{
    Set tLabel = "day " _ day _ ": "
    Set tDate = state.game.date
    Set tData = ##class(OcuRush.Product.Dataset).#DATAPATH
    Do $$$AssertEquals(..Get("/lots/next/" _ part _ "?asOf=" _ tDate, .tBody), 200, tLabel _ "the route answers the lead part's next lot")
    If '$$$AssertTrue($IsObject($Get(tBody)) && $IsObject(tBody.%Get("lot")), tLabel _ "the route's answer holds a lot") Return ""
    Set tLot = tBody.lot, tUid = tLot.uid
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tRows), tLabel _ "the stock is read as it stands now")
    If '$IsObject($Get(tRows)) Return ""
    Do $$$AssertEquals(tUid, ##class(OcuRush.Test.SeasonActivation).Figures(tRows, tDate).next.%Get(part), tLabel _ "the route answers the lot the independent reference computes")
    Set tPath = tData _ "productinventories/" _ tUid
    Set tExpires = $Extract(tLot.expirationDate, 1, 10)
    Set tUnitsText = ##class(OcuRush.Engine.Composer).FormatUnits(+tLot.quantity)
    Set tDaysText = ##class(OcuRush.Engine.Composer).FormatUnits(+tLot.daysLeft)
    Set tDateText = ##class(OcuRush.Engine.Composer).FormatDate(tExpires)
    Set tWanted = $ListBuild(tUid _ "|" _ tUid, +tLot.quantity _ "|" _ tUnitsText, tExpires _ "|" _ tDateText, +tLot.daysLeft _ "|" _ tDaysText)
    Set tIndex = 0
    For tSlot = "nextLot", "nextUnits", "nextExpiresOn", "nextDaysLeft" {
        Set tIndex = tIndex + 1
        Set tFigure = ..Figure(scene, tSlot)
        If '$$$AssertTrue($IsObject(tFigure), tLabel _ "the scene has a figure for " _ tSlot) Continue
        Do $$$AssertEquals(tFigure.value _ "|" _ tFigure.text, $List(tWanted, tIndex), tLabel _ "the figure " _ tSlot _ " is the route's lot, in the composer's form")
    }
    Do $$$AssertEquals(..SourceText(..Figure(scene, "nextLot").source), "rule " _ tData _ "productinventories?pageSize=1000," _ tPath, tLabel _ "the lot's source is the rule over the stock list and the lot's record")
    Do $$$AssertEquals(..SourceText(..Figure(scene, "nextUnits").source), "GET " _ tPath _ " quantity", tLabel _ "the units are the lot's quantity")
    Do $$$AssertEquals(..SourceText(..Figure(scene, "nextExpiresOn").source), "GET " _ tPath _ " expirationDate", tLabel _ "the expiry date is the lot's expiration date")
    Do $$$AssertEquals(..SourceText(..Figure(scene, "nextDaysLeft").source), "rule " _ tPath, tLabel _ "the days left are a rule over the lot's record")
    Set tRule = ..Figure(scene, "nextLot").source.%Get("rule")
    Do $$$AssertTrue(tRule [ "GET /ocurush/api/lots/next/<itemId>", tLabel _ "the lot's rule names the route")
    Do $$$AssertTrue(tRule [ (##class(OcuRush.Engine.Lots).#MINDAYS _ " days"), tLabel _ "and the days of the good-lot rule")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("rushevents", scene.id, .tEvent), tLabel _ "the event row is read")
    If $IsObject($Get(tEvent)) {
        Set tNext = {}.%FromJSON(tEvent.payload).%Get("next")
        If $$$AssertTrue($IsObject(tNext), tLabel _ "the event's payload names a next lot") {
            Do $$$AssertEquals(tNext.lot _ "|" _ tNext.location _ "|" _ tNext.units _ "|" _ tNext.expiresOn _ "|" _ tNext.daysLeft, tUid _ "|" _ tLot.siteLocationId _ "|" _ +tLot.quantity _ "|" _ tExpires _ "|" _ +tLot.daysLeft, tLabel _ "it is the route's lot, with its location, units, expiry date and days left")
        }
    }
    Set tSituation = scene.text.situation
    Set tSentence = $Select(day = 1: tUid _ ": " _ tUnitsText _ " units with " _ tDaysText _ " days left.", 1: tUid _ ", which expires on " _ tDateText _ ".")
    Do $$$AssertTrue(tSituation [ ("Packing now takes the next good lot, " _ tSentence), tLabel _ "the situation names the lot")
    Set tReads = 0, tCalls = [].%FromJSON(..CallRows(##class(OcuRush.Engine.Reset).Run(), day, scene.id)).%GetIterator()
    While tCalls.%GetNext(, .tCall) {
        If (tCall.method = "GET") && (tCall.path = tPath) Set tReads = tReads + 1
    }
    Do $$$AssertEquals(tReads, 1, tLabel _ "the call log holds one read of the next lot's record with the run, the day and the scene id")
    Return tUid
}

/// The tables of the fingerprint <var>after</var> whose figures differ from those of <var>before</var>, as <method>OcuRush.Engine.Snapshot.Differences</method> names
/// them (in order, separated by a comma and a space). Only the tables are compared: the counts of issues, analyses, tasks and processes move with the
/// product's confirmation.
ClassMethod Changed(before As %DynamicObject, after As %DynamicObject) As %String
{
    Return ##class(OcuRush.Engine.Snapshot).Differences({"tables": (after.tables)}, {"tables": (before.tables)})
}

/// The figure <var>key</var> (<b>rows</b>, <b>units</b> or <b>dollars</b>) of the table <var>table</var> of the fingerprint <var>after</var>, less that of <var>before</var>.
ClassMethod Delta(before As %DynamicObject, after As %DynamicObject, table As %String, key As %String) As %Numeric
{
    Return +after.tables.%Get(table).%Get(key) - before.tables.%Get(table).%Get(key)
}

/// The fingerprint now, "" when it cannot be read.
Method Fingerprint() As %DynamicObject
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tFingerprint), "the fingerprint is read")
    Return $Get(tFingerprint)
}

/// Days 1 to 3 over HTTP, each with the first expiry scene's lead part: after each advance the expiry scene names the lot the route answers for the
/// same date (<method>AssertNamesTheRoutesLot</method>). Day 1: option B, <b>donate-lot</b> of half of the 1,804 units, leaves 902 and writes one
/// <b>stock</b> line of -902 units at cost; of the fingerprint's tables only the inventory (units -902) and the ledger (rows +1) differ, and the
/// route still answers the same lot. Day 2: option A, <b>write-off-lot</b> of all 762 units, with the same two differences; the supplier scene of the
/// day states its stakes as the ruled sentence over the KPI's counts. Day 3: option B, keep, writes no line and changes no table.
Method TestEachDaysExpirySceneNamesTheLotTheRouteServes()
{
    Set tComposer = "OcuRush.Engine.Composer"
    If '..Advance(.tState) Return
    Set tScene = ..SceneOf(tState, "expiry")
    If '$$$AssertTrue($IsObject(tScene), "day 1 has an expiry scene") Return
    Set tNextOne = ..AssertNamesTheRoutesLot(tState, tScene, 1, ..#PARTONE)
    Set tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tScene.id)
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), 1804, "day 1: the crossing lot holds 1,804 units")
    Set tBefore = ..Fingerprint()
    If '$IsObject(tBefore) Return
    If '..ChooseDay(tState, 0, "", 1) Return
    Set tAfter = ..Fingerprint()
    If '$IsObject(tAfter) Return
    Set tRows = ##class(OcuRush.Test.ChoiceApplied).LedgerRows(tScene.id)
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), 902, "day 1: donating half leaves the lot 902 units")
    Do $$$AssertEquals(tRows.%Size(), 1, "day 1: the ledger lists one line of the scene")
    If tRows.%Size() = 1 {
        Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Line(tRows.%Get(0)), tScene.id _ "-L1|stock|-902|-4961", "day 1: the line is a stock line of -902 units at cost, -4961.00")
        Do $$$AssertEquals(tRows.%Get(0).verb _ "|" _ tRows.%Get(0).optionId, "donate-lot|whole-lot-donate", "day 1: its verb is donate-lot, of the option that names it")
    }
    Do $$$AssertEquals(..Changed(tBefore, tAfter), "SC_Data.ProductInventory, SC_Data.RushLedger", "day 1: only the inventory and the ledger tables differ")
    Do $$$AssertEquals(..Delta(tBefore, tAfter, "SC_Data.ProductInventory", "units") _ "|" _ ..Delta(tBefore, tAfter, "SC_Data.ProductInventory", "rows"), "-902|0", "day 1: the inventory lost 902 units and no row")
    Do $$$AssertEquals(..Delta(tBefore, tAfter, "SC_Data.RushLedger", "rows"), 1, "day 1: the ledger gained one row")
    Do $$$AssertEquals(..Get("/lots/next/" _ ..#PARTONE _ "?asOf=" _ tState.game.date, .tBody), 200, "day 1: the route still answers")
    If $IsObject($Get(tBody)) && $IsObject(tBody.%Get("lot")) Do $$$AssertEquals(tBody.lot.uid, tNextOne, "day 1: after the choice the route answers the same lot, since the crossing lot was never good")
    If '..Advance(.tState) Return
    Set tScene = ..SceneOf(tState, "expiry"), tSupplier = ..SceneOf(tState, "supplier")
    If '$$$AssertTrue($IsObject(tScene) && $IsObject(tSupplier), "day 2 has an expiry scene and a supplier scene") Return
    Do ..AssertNamesTheRoutesLot(tState, tScene, 2, ..#PARTTWO)
    Set tShare = ..Share()
    If $$$AssertTrue($IsObject(tShare), "day 2: the supplier's share is read") {
        Do $$$AssertEquals(tSupplier.text.stakes, "Its parts are worth $625.00 at cost. " _ tShare.name _ " has delivered " _ $ClassMethod(tComposer, "FormatUnits", tShare.delivered) _ " trucks, " _ $ClassMethod(tComposer, "FormatUnits", tShare.onTime) _ " of them on time, and its on-time score stands at " _ $ClassMethod(tComposer, "FormatUnits", tShare.value) _ ".", "day 2: the supplier stakes are the ruled sentence over the KPI's counts and score")
    }
    Set tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tScene.id)
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), 762, "day 2: the crossing lot holds 762 units")
    Set tBefore = ..Fingerprint()
    If '$IsObject(tBefore) Return
    If '..ChooseDay(tState, 0, "", 0) Return
    Set tAfter = ..Fingerprint()
    If '$IsObject(tAfter) Return
    Set tRows = ##class(OcuRush.Test.ChoiceApplied).LedgerRows(tScene.id)
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), 0, "day 2: writing off the lot leaves it empty")
    Do $$$AssertEquals(tRows.%Size(), 1, "day 2: the ledger lists one line of the scene")
    If tRows.%Size() = 1 {
        Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Line(tRows.%Get(0)), tScene.id _ "-L1|stock|-762|" _ (-##class(OcuRush.Test.Scene).UnitValue(..#PARTTWO, 762)), "day 2: the line is a stock line of -762 units at the part's cost")
        Do $$$AssertEquals(tRows.%Get(0).verb, "write-off-lot", "day 2: its verb is write-off-lot")
    }
    Do $$$AssertEquals(..Changed(tBefore, tAfter), "SC_Data.ProductInventory, SC_Data.RushLedger", "day 2: only the inventory and the ledger tables differ")
    Do $$$AssertEquals(..Delta(tBefore, tAfter, "SC_Data.ProductInventory", "units") _ "|" _ ..Delta(tBefore, tAfter, "SC_Data.ProductInventory", "rows"), "-762|0", "day 2: the inventory lost 762 units and no row")
    Do $$$AssertEquals(..Delta(tBefore, tAfter, "SC_Data.RushLedger", "rows"), 1, "day 2: the ledger gained one row")
    If '..Advance(.tState) Return
    Set tScene = ..SceneOf(tState, "expiry")
    If '$$$AssertTrue($IsObject(tScene), "day 3 has an expiry scene") Return
    Set tNextThree = ..AssertNamesTheRoutesLot(tState, tScene, 3, ..#PARTTHREE)
    Set tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tScene.id)
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), 164, "day 3: the crossing lot holds 164 units")
    Set tBefore = ..Fingerprint()
    If '$IsObject(tBefore) Return
    If '..ChooseDay(tState, 0, "", 1) Return
    Set tAfter = ..Fingerprint()
    If '$IsObject(tAfter) Return
    Do $$$AssertEquals(..Get("/state", .tRead), 200, "day 3: the state is read after the choice")
    Set tKept = $Select($IsObject($Get(tRead)) && $IsObject(tRead.%Get("scenes")): ..SceneOf(tRead, "expiry"), 1: "")
    If $$$AssertTrue($IsObject(tKept) && $IsObject(tKept.%Get("decision")), "day 3: the expiry scene holds its decision") {
        Do $$$AssertEquals(tKept.decision.outcome, "The lot stays in stock, and packing still takes lot " _ tNextThree _ " first.", "day 3: the keep outcome names the next good lot")
    }
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LedgerRows(tScene.id).%Size(), 0, "day 3: keeping the lot writes no ledger line")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), 164, "day 3: and leaves the lot as it was")
    Do $$$AssertEquals(..Changed(tBefore, tAfter), "", "day 3: no table of the fingerprint differs")
}

/// Day 1, option A: <b>sell-lot</b> of the whole lot at 60 percent writes a <b>stock</b> line of -1,804 units at cost (-9922.00) and a <b>sales</b> line of
/// +5953.20, empties the lot, and, of the fingerprint's tables, changes only the inventory (units -1,804) and the ledger (rows +2).
Method TestMarkingTheWholeLotDownChangesOnlyItsLot()
{
    If '..Advance(.tState) Return
    Set tScene = ..SceneOf(tState, "expiry")
    If '$$$AssertTrue($IsObject(tScene), "day 1 has an expiry scene") Return
    Set tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tScene.id)
    Set tBefore = ..Fingerprint()
    If '$IsObject(tBefore) Return
    If '..ChooseDay(tState, 0, "", 0) Return
    Set tAfter = ..Fingerprint()
    If '$IsObject(tAfter) Return
    Set tRows = ##class(OcuRush.Test.ChoiceApplied).LedgerRows(tScene.id)
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), 0, "marking the whole lot down sells all of it")
    Do $$$AssertEquals(tRows.%Size(), 2, "the ledger lists two lines of the scene")
    If tRows.%Size() = 2 {
        Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Line(tRows.%Get(0)), tScene.id _ "-L1|stock|-1804|-9922", "the first is the stock line, -1804 units and -9922.00")
        Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Line(tRows.%Get(1)), tScene.id _ "-L2|sales||5953.2", "the second is the sales line, no units and +5953.20")
        Do $$$AssertEquals(tRows.%Get(0).verb _ "|" _ tRows.%Get(1).verb, "sell-lot|sell-lot", "both are of the verb sell-lot")
    }
    Do $$$AssertEquals(..Changed(tBefore, tAfter), "SC_Data.ProductInventory, SC_Data.RushLedger", "only the inventory and the ledger tables differ")
    Do $$$AssertEquals(..Delta(tBefore, tAfter, "SC_Data.ProductInventory", "units") _ "|" _ ..Delta(tBefore, tAfter, "SC_Data.ProductInventory", "rows"), "-1804|0", "the inventory lost 1,804 units and no row")
    Do $$$AssertEquals(..Delta(tBefore, tAfter, "SC_Data.RushLedger", "rows"), 2, "the ledger gained two rows")
}

/// The verbs of the ledger lines of the scene <var>sceneId</var> in order, comma separated.
ClassMethod Verbs(sceneId As %String) As %String
{
    Set tText = "", tIter = ##class(OcuRush.Test.ChoiceApplied).LedgerRows(sceneId).%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tRow.verb
    }
    Return tText
}

/// Plays one game to the expiry scene of day <var>expiryDay</var> (1 or 2) over HTTP and chooses the option at index <var>option</var> there, so that the verb it
/// names runs in a game of its own. Before that day it keeps the lot (day 1's third option). Asserts that the lot holds <var>before</var> units, that after the
/// choice it holds <var>after</var>, that the ledger lines of the scene are of the verbs <var>verbs</var> (comma separated) and that only the inventory and the
/// ledger tables of the fingerprint differ; then starts a new game through <b>POST /game</b> and asserts that the fingerprint is the starting one, that the lot
/// holds the units of the starting snapshot again and that the ledger holds no line of the scene. On day 2 it also asserts the supplier stakes of the day as U-51's sentence
/// with the figures of the fixture (293 trucks delivered, 255 on time, a score of 88), and the supplier's scene is chosen as in the other tests (its first option).
/// Returns 1 when the game ended in a new game answered 200, so that the next game starts at day 0; 0 when it stopped before that.
Method AssertVerbInItsOwnGame(verb As %String, expiryDay As %Integer, option As %Integer, before As %Integer, after As %Integer, verbs As %String) As %Boolean
{
    Set tLabel = verb _ ": "
    For tDay = 1:1:expiryDay {
        If '..Advance(.tState) Return 0
        Set tScene = ..SceneOf(tState, "expiry")
        If '$$$AssertTrue($IsObject(tScene), tLabel _ "day " _ tDay _ " has an expiry scene") Return 0
        If tDay < expiryDay {
            If '..ChooseDay(tState, 0, "", 2) Return 0
        }
    }
    If expiryDay = 2 {
        Set tSupplier = ..SceneOf(tState, "supplier")
        If $$$AssertTrue($IsObject(tSupplier), tLabel _ "day 2 has a supplier scene") {
            Do $$$AssertEquals(tSupplier.text.stakes, "Its parts are worth $625.00 at cost. Cocoa Ridge Chocolatiers has delivered 293 trucks, 255 of them on time, and its on-time score stands at 88.", tLabel _ "the supplier stakes are U-51's sentence with the fixture's figures")
        }
    }
    Set tLot = ##class(OcuRush.Test.ChoiceApplied).LotOf(tScene.id)
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), before, tLabel _ "the crossing lot holds its units before the choice")
    Set tBefore = ..Fingerprint()
    If '$IsObject(tBefore) Return 0
    If '..ChooseDay(tState, 0, "", option) Return 0
    Set tAfter = ..Fingerprint()
    If '$IsObject(tAfter) Return 0
    Do $$$AssertEquals(..Verbs(tScene.id), verbs, tLabel _ "the ledger lines of the scene are of the verb chosen")
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), after, tLabel _ "the lot holds its units after the choice")
    Do $$$AssertEquals(..Changed(tBefore, tAfter), "SC_Data.ProductInventory, SC_Data.RushLedger", tLabel _ "only the inventory and the ledger tables differ")
    Do ##class(OcuRush.Test.SupplierOnTimeGame).Settle()
    If '$$$AssertEquals(..Post("/game", .tNew), 200, tLabel _ "a new game is answered 200") Return 0
    Set tSC = ##class(OcuRush.Engine.Snapshot).Fingerprint(.tNow)
    If '$$$AssertStatusOK(tSC, tLabel _ "the fingerprint is read after the new game") Return 1
    Set tStarting = ##class(OcuRush.Engine.Snapshot).Starting()
    Do $$$AssertEquals(tNow.%ToJSON() = tStarting.%ToJSON(), 1, tLabel _ "the new game's fingerprint is the starting one (differs in '" _ ##class(OcuRush.Engine.Snapshot).Differences(tNow, tStarting) _ "')")
    Set tRow = ##class(OcuRush.Engine.Snapshot).Row("SC_Data.ProductInventory", tLot)
    If $$$AssertTrue($IsObject(tRow), tLabel _ "the starting snapshot holds the lot") {
        Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LotQuantity(tLot), +tRow.quantity, tLabel _ "the lot holds the units of the starting snapshot again")
    }
    Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).LedgerRows(tScene.id).%Size(), 0, tLabel _ "the ledger holds no line of the old game")
    Return 1
}

/// Each expiry verb in a game of its own, over HTTP (Story 3.2b, AC 4): <b>sell-lot</b> and <b>donate-lot</b> on day 1 (options A and B), <b>write-off-lot</b> on
/// day 2 after day 1's keep. Each writes lines of its own verb and changes the lot's units and the ledger and no other table of the fingerprint, and a new game
/// returns the starting fingerprint with the lot's units back (<method>AssertVerbInItsOwnGame</method>). Day 2's supplier stakes are U-51's sentence with the
/// fixture's figures. A game that stops before its new game ends the test, so the next verb never starts mid-season.
Method TestEachExpiryVerbInItsOwnGameLeavesOnlyItsLinesAndANewGameClearsThem()
{
    If '..AssertVerbInItsOwnGame("sell-lot", 1, 0, 1804, 0, "sell-lot,sell-lot") Return
    If '..AssertVerbInItsOwnGame("donate-lot", 1, 1, 1804, 902, "donate-lot") Return
    Do ..AssertVerbInItsOwnGame("write-off-lot", 2, 0, 762, 0, "write-off-lot")
}

}
