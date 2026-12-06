/// Pins the late-truck scene (Story 3.1c, AD-2, AD-8, AD-14, AD-16) over real HTTP as the unprivileged web user, on an installed instance whose
/// active season is <b>fixture-3day</b>: the day step turns the day's slipped truck into one <b>supplier</b> event, the product's KPI
/// <b>OcuRushSupplierLate</b> raises its issue, and the scene quotes the task-1 KPI for the truck's supplier and the truck's own figures. Choosing the
/// scene's second option (rush the truck) lands the truck today, stocks its parts and writes the fee; choosing the third (cancel it and buy
/// elsewhere) cancels the truck, so it never lands, and stocks the parts and writes the cost and the fees; and a new game gives the starting fingerprint back. Each
/// test starts from a reset game and waits for the product's confirmations before the clean-up resets it.
Class OcuRush.Test.SupplierScene Extends OcuRush.Test.ApiCase
{

/// The truck of Cocoa Ridge that slips on day 2.
Parameter TRUCKTWO = "822ba292-11dc-4e01-a12c-ea9845c23082";

/// The truck of Prairie Crunch that slips on day 3.
Parameter TRUCKTHREE = "deb80f67-33ec-4ed7-ad3d-f3abb1e9ebde";

/// The supplier of the truck of day 2, Cocoa Ridge.
Parameter SUPPLIERTWO = "SUP-0003";

/// Waits for the product's confirmations before the base class's clean-up resets the game.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Test.SupplierOnTimeGame).Settle()
    Return ##super(testname)
}

/// Advances the game one day through <b>POST /day/advance</b> and reads the state until its scenes are ready; <var>state</var> returns the state.
/// Returns 1 when the day reached its scenes, every one of them ready.
Method Advance(Output state) As %Boolean
{
    Do $$$AssertEquals(..AdvanceDay(.tAdvance), 200, "the day is advanced")
    Do ..ReadUntilScenes(.state)
    If '$IsObject($Get(state)) || '$IsObject(state.%Get("game")) || '$IsObject(state.%Get("scenes")) Return 0
    If '$$$AssertEquals(state.game.phase, "scenes", "the day reaches its scenes") Return 0
    Set tNotReady = 0, tIter = state.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        If tScene.status '= "ready" Set tNotReady = tNotReady + 1
    }
    Return $$$AssertEquals(tNotReady, 0, "every scene of the day is ready")
}

/// The scene of the kind <var>kind</var> in <var>state</var>, "" when it has none.
ClassMethod SceneOf(state As %DynamicObject, kind As %String) As %DynamicObject
{
    Set tIter = state.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        If tScene.kind = kind Return tScene
    }
    Return ""
}

/// Chooses an option in each scene of <var>state</var> through <b>POST /scenes/&lt;id&gt;/choice</b>, the option at index <var>supplierOption</var> (0 to 2) in
/// a <b>supplier</b> scene and the first in any other, except in the scene <var>skip</var> ("" for none), and reads the state until every
/// choice reads applied. Returns 1 when all were chosen and applied.
Method ChooseDay(state As %DynamicObject, supplierOption As %Integer, skip As %String = "") As %Boolean
{
    Set tChosen = 0, tIter = state.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        If tScene.id = skip Continue
        Set tIndex = $Select(tScene.kind = "supplier": supplierOption, 1: 0)
        Do $$$AssertEquals(..Choose(tScene.id, tScene.options.%Get(tIndex).id), 202, "the scene " _ tScene.id _ " is chosen")
        Set tChosen = tChosen + 1
    }
    Return ..WaitApplied(tChosen + $Select(skip = "": 0, 1: 1))
}

/// Reads the state until <var>count</var> scenes hold an applied decision (at most 20 seconds). Returns 1 when they do.
Method WaitApplied(count As %Integer) As %Boolean
{
    For i = 1:1:400 {
        Set tStatus = ..Get("/state", .tState)
        Set tApplied = 0
        If (tStatus = 200) && $IsObject(tState.%Get("scenes")) {
            Set tScenes = tState.scenes.%GetIterator()
            While tScenes.%GetNext(, .tScene) {
                If $IsObject(tScene.%Get("decision")) && (tScene.decision.%Get("status") = "applied") Set tApplied = tApplied + 1
            }
        }
        If tApplied >= count Quit
        Hang 0.05
    }
    Return $$$AssertEquals(tApplied, count, "every choice of the day is applied")
}

/// The figure of the slot <var>slot</var> of <var>scene</var> (a scene of the state), "" when it has none.
ClassMethod Figure(scene As %DynamicObject, slot As %String) As %DynamicObject
{
    Set tIter = scene.real.figures.%GetIterator()
    While tIter.%GetNext(, .tFigure) {
        If tFigure.slot = slot Return tFigure
    }
    Return ""
}

/// The product's record of the truck <var>uid</var>, "" when it cannot be read.
ClassMethod Truck(uid As %String) As %DynamicObject
{
    Return ##class(OcuRush.Test.Slip).Truck(uid)
}

/// The share of Cocoa Ridge as <method>OcuRush.Engine.Suppliers.OnTimeById</method> reads it now, "" when it cannot be read.
ClassMethod Share() As %DynamicObject
{
    Set tSC = ##class(OcuRush.Engine.Suppliers).OnTimeById(.tShares)
    Return $Select($$$ISOK(tSC) && $IsObject($Get(tShares)): tShares.%Get(..#SUPPLIERTWO), 1: "")
}

/// The expiration date a lot of <var>part</var> that is stored on <var>gameDate</var> (ISO) must carry: the game date plus the part's shelf life, which is
/// the whole days from the season's day zero to the latest expiration date among the part's kit lots (the lots whose uid does not start <b>OCR-</b>). "" when it cannot be read.
ClassMethod ExpectedExpiry(part As %String, gameDate As %String) As %String
{
    If $$$ISERR(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tLots, 1000, , {"productId": (part)})) Return ""
    If $$$ISERR(##class(OcuRush.Season.Active).Copy(.tSeason)) Return ""
    Set tLatest = "", tIter = tLots.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        If $Extract(tLot.uid, 1, 4) = "OCR-" Continue
        Set tDate = $Extract(tLot.expirationDate, 1, 10)
        If (tDate '= "") && (tDate ] tLatest) Set tLatest = tDate
    }
    If tLatest = "" Return ""
    Return $ZDate($ZDateH(gameDate, 3) + ($ZDateH(tLatest, 3) - $ZDateH(tSeason.dayZero, 3)), 3)
}

/// Asserts the dates of the lot <var>lotUid</var> that the scene <var>sceneId</var> stocked: it was stored on the game date of the scene's event row (<var>gameDate</var>
/// when given, to pin that date) and it expires on that date plus the shelf life of <var>part</var>.
Method AssertLotDates(sceneId As %String, lotUid As %String, part As %String, gameDate As %String = "")
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("rushevents", sceneId, .tEvent), "the event row of the scene is read")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("productinventories", lotUid, .tLot), "the lot is read")
    If '$IsObject($Get(tEvent)) || '$IsObject($Get(tLot)) Return
    Set tDate = $Extract(tEvent.gameDate, 1, 10)
    If gameDate '= "" Do $$$AssertEquals(tDate, gameDate, "the event row holds the date of day 2")
    Set tExpected = ..ExpectedExpiry(part, tDate)
    Do $$$AssertTrue(tExpected '= "", "the shelf life of the part is read from its kit lots")
    Do $$$AssertEquals($Extract(tLot.storageDate, 1, 10), tDate, "the lot is stored on the game date")
    Do $$$AssertEquals($Extract(tLot.expirationDate, 1, 10), tExpected, "the lot expires on the game date plus the part's shelf life")
}

/// The ledger rows of the scene <var>sceneId</var> as one text, <b>line;line</b>, each line <b>uid|account|units|amount</b> with the scene id taken out of the uid.
ClassMethod Ledger(sceneId As %String) As %String
{
    Set tText = "", tIter = ##class(OcuRush.Test.ChoiceApplied).LedgerRows(sceneId).%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tText = tText _ $Select(tText = "": "", 1: ";") _ $Piece(##class(OcuRush.Test.ChoiceApplied).Line(tRow), sceneId _ "-", 2, *)
    }
    Return tText
}

/// The late truck of day 2 is a scene, <b>OCR-&lt;run&gt;-D2-supplier-1</b>, ready with three options, whose issue the KPI <b>OcuRushSupplierLate</b> raised. Its
/// <b>share</b>, <b>onTime</b> and <b>delivered</b> figures are the task-1 KPI's value and counts for Cocoa Ridge as <method>OcuRush.Engine.Suppliers.OnTimeById</method> reads
/// them right after, and the source of <b>share</b> is the KPI's REST path. The truck's figures are its units (250), its cost ($625.00) and its due and
/// new dates. Rushing the truck, chosen through a request under an application set up like <b>/ocurush/api</b>, leaves that request's roles as they were and the engine
/// role's access as it was, and is applied: the truck reads <b>Delivered</b> at its due time of day on the game date, a lot of its part (250 units at the
/// warehouse) is in stock, one ledger line writes the fee (10 percent of the cost), and, once the cubes are synchronized, Cocoa Ridge's on-time and delivered counts
/// are each one higher.
Method TestTheLateTruckIsASceneThatQuotesTheKpiAndRushingItLandsItToday()
{
    Set tAccess = ##class(OcuRush.Product.Security).EngineAccessState().%ToJSON()
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    If '..Advance(.tOne) Return
    Do $$$AssertEquals(..SceneOf(tOne, "supplier"), "", "day 1 has no supplier scene")
    If '..ChooseDay(tOne, 0) Return
    If '..Advance(.tTwo) Return
    Set tId = "OCR-" _ tRun _ "-D2-supplier-1"
    Set tScene = ..SceneOf(tTwo, "supplier")
    If '$$$AssertTrue($IsObject(tScene), "day 2 has a supplier scene") Return
    Do $$$AssertEquals(tScene.id _ "|" _ tScene.kind _ "|" _ tScene.status _ "|" _ tScene.options.%Size(), tId _ "|supplier|ready|3", "it is the one event of the day, ready with three options")
    Do $$$AssertEquals(tTwo.scenes.%Size(), 2, "the day has the supplier scene and the expiry scene")
    Do $$$AssertEquals(tScene.real.issue.kpi, "OcuRushSupplierLate", "its issue is raised by the supplier KPI")
    Set tShare = ..Share()
    If '$$$AssertTrue($IsObject(tShare), "the share of Cocoa Ridge is read") Return
    Do $$$AssertEquals(tShare.name, "Cocoa Ridge Chocolatiers", "it is Cocoa Ridge")
    Set tPath = ##class(OcuRush.Engine.Suppliers).Path()
    For tSlot = "share", "onTime", "delivered" {
        Set tFigure = ..Figure(tScene, tSlot)
        Do $$$AssertEquals(tFigure.value, $Case(tSlot, "share": tShare.value, "onTime": tShare.onTime, : tShare.delivered), "the " _ tSlot _ " figure is the KPI's entry for the truck's supplier")
        Do $$$AssertEquals(tFigure.source.path, tPath, "the source of " _ tSlot _ " is the KPI's REST path")
        Do $$$AssertEquals(tFigure.source.field, $Case(tSlot, "share": "value", "onTime": "details.rawValue", : "details.baseValue"), "and its field")
    }
    Set tTexts = ""
    For tSlot = "units", "worth", "due", "arrives" {
        Set tTexts = tTexts _ ..Figure(tScene, tSlot).text _ "|"
    }
    Do $$$AssertEquals(tTexts, "250|$625.00|December 15, 2026|December 16, 2026|", "the truck's units, cost, due date and new date")
    Do $$$AssertEquals(tScene.text.situation, "A truck from " _ tShare.name _ " carrying 250 units of parts was due on December 15, 2026. It is now expected on December 16, 2026.", "the situation is filled from the figures")
    Do $$$AssertEquals(tScene.text.stakes, "Its parts are worth $625.00 at cost. Of the " _ tShare.delivered _ " trucks " _ tShare.name _ " has delivered, " _ tShare.onTime _ " arrived on time, which is " _ tShare.value _ " percent.", "and so are the stakes")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes(), "the cubes are synchronized")
    Set tBefore = ..Share()
    Set tDeliveredBefore = tBefore.delivered, tOnTimeBefore = tBefore.onTime
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged), "the probe application is made like /ocurush/api")
    Set tStatus = ..Request("POST", ..#PROBEAPP _ "/engine/choice/" _ tId _ "/" _ tScene.options.%Get(1).id, .tAnswer, , , 60)
    Do $$$AssertEquals(tStatus, 200, "the probe's choice of the rush is answered 200")
    If '$IsObject(tAnswer) Return
    Do $$$AssertTrue(tAnswer.ok && (tAnswer.refusal = ""), "the rush was chosen under the request")
    Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "the request's roles after the choice are the roles before")
    If '..ChooseDay(tTwo, 0, tId) Return
    Set tTruck = ..Truck(..#TRUCKTWO)
    Do $$$AssertEquals(tTruck.status _ "|" _ tTruck.%Get("actualTimeOfArrival"), "Delivered|2026-12-15T09:00:00Z", "the truck is delivered on the game date at its due time of day")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("productinventories", tId _ "-lot-1", .tLot), "the lot of the truck's part is in stock")
    If $IsObject($Get(tLot)) Do $$$AssertEquals(tLot.productId _ "|" _ +tLot.quantity _ "|" _ tLot.siteLocationId, "PART001|250|LOC-WARE-001", "it is 250 units of PART001 at the warehouse")
    Do ..AssertLotDates(tId, tId _ "-lot-1", "PART001", "2026-12-15")
    Do $$$AssertEquals(..Ledger(tId), "L1|fees||-62.5", "one ledger line writes the fee, 10 percent of the cost")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes(), "the cubes are synchronized again")
    Set tAfter = ..Share()
    Do $$$AssertEquals((tAfter.delivered - tDeliveredBefore) _ "|" _ (tAfter.onTime - tOnTimeBefore), "1|1", "Cocoa Ridge's delivered and on-time counts are each one higher")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).EngineAccessState().%ToJSON(), tAccess, "the engine role's access is the same after the choice as before")
}

/// Canceling the truck and buying elsewhere (option C) cancels the truck of day 2, puts its 250 units into stock and writes four ledger lines in order: the cancel's fee
/// (5 percent of $625.00), the units into stock at cost, the purchase at cost (minus $625.00) and the reorder's fee (20 percent). With option A in every scene of day 3, 5 trucks
/// land (one fewer than without the cancel), the canceled truck is still <b>Canceled</b> with no arrival time, and day 3's supplier scene leads with the Prairie Crunch truck (770
/// units, $2,915.00). A new game gives the starting fingerprint back, and the canceled truck is in transit again with no updated arrival time.
Method TestCancelingAndBuyingElsewhereStocksThePartsAndTheTruckNeverComes()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    If '..Advance(.tOne) Return
    If '..ChooseDay(tOne, 0) Return
    If '..Advance(.tTwo) Return
    Set tId = "OCR-" _ tRun _ "-D2-supplier-1"
    If '$$$AssertTrue($IsObject(..SceneOf(tTwo, "supplier")), "day 2 has a supplier scene") Return
    If '..ChooseDay(tTwo, 2) Return
    Do $$$AssertEquals(..Truck(..#TRUCKTWO).status, "Canceled", "the truck is canceled")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("productinventories", tId _ "-lot-1", .tLot), "the lot of the truck's part is in stock")
    If $IsObject($Get(tLot)) Do $$$AssertEquals(+tLot.quantity, 250, "it holds 250 units")
    Do ..AssertLotDates(tId, tId _ "-lot-1", "PART001", "2026-12-15")
    Do $$$AssertEquals(..Ledger(tId), "L1|fees||-31.25;L2|stock|250|625;L3|purchases||-625;L4|fees||-125", "the four ledger lines are the cancel's fee, the stock, the purchase and the reorder's fee")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes(), "the cubes are synchronized")
    Set tInTransit = ##class(OcuRush.Test.SupplierOnTime).InTransit().%Size()
    If '..Advance(.tThree) Return
    Set tIdThree = "OCR-" _ tRun _ "-D3-supplier-1"
    Set tScene = ..SceneOf(tThree, "supplier")
    If '$$$AssertTrue($IsObject(tScene), "day 3 has a supplier scene") Return
    Do $$$AssertEquals(tScene.id, tIdThree, "it is the one event of the day")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("rushevents", tIdThree, .tEvent), "its event row is read")
    If $IsObject($Get(tEvent)) Do $$$AssertEquals({}.%FromJSON(tEvent.payload).truck, ..#TRUCKTHREE, "the event leads with the Prairie Crunch truck")
    Do $$$AssertEquals(..Figure(tScene, "units").text _ "|" _ ..Figure(tScene, "worth").text, "770|$2,915.00", "its units and cost are the truck's")
    If '..ChooseDay(tThree, 0) Return
    Do $$$AssertEquals(..Ledger(tIdThree) _ "|" _ ..Truck(..#TRUCKTHREE).status, "|Shipped", "waiting for day 3's truck writes no ledger line and leaves the truck in transit")
    Do $$$AssertEquals(tInTransit - ##class(OcuRush.Test.SupplierOnTime).InTransit().%Size(), 5, "5 trucks landed on day 3")
    Set tTruck = ..Truck(..#TRUCKTWO)
    Do $$$AssertEquals(tTruck.status _ "|" _ tTruck.%IsDefined("actualTimeOfArrival"), "Canceled|0", "the canceled truck is still canceled and has no arrival time")
    Do ##class(OcuRush.Test.SupplierOnTimeGame).Settle()
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tFingerprint), "the fingerprint is read")
    Do $$$AssertTrue($IsObject($Get(tFingerprint)) && (tFingerprint.%ToJSON() = ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON()), "the fingerprint is the starting one")
    Set tTruck = ..Truck(..#TRUCKTWO)
    Do $$$AssertEquals(tTruck.status _ "|" _ tTruck.%IsDefined("updatedEta") _ "|" _ tTruck.%IsDefined("actualTimeOfArrival"), "Shipped|0|0", "the truck is in transit again with no updated arrival time")
}

}
