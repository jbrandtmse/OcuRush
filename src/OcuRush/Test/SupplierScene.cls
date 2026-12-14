/// Pins the late-truck scene (Story 3.1c, AD-2, AD-8, AD-14, AD-16) over real HTTP as the unprivileged web user, on an installed instance whose
/// active season is <b>fixture-3day</b>: the day step turns the day's slipped truck into one <b>supplier</b> event, the product's KPI
/// <b>OcuRushSupplierLate</b> raises its issue, and the scene quotes the task-1 KPI for the truck's supplier and the truck's own figures. Choosing the
/// scene's second option (rush the truck) lands the truck today, stocks its parts and writes the fee; choosing the third (cancel it and buy
/// elsewhere) cancels the truck, so it never lands, and stocks the parts and writes the cost and the fees; a new game gives the starting fingerprint back; and a choice of a truck that is no longer in transit carries nothing out. The helpers are in
/// <class>OcuRush.Test.SupplierSceneCase</class>, and the three options each in a game of their own are in <class>OcuRush.Test.SupplierSceneGames</class>. Each
/// test starts from a reset game and waits for the product's confirmations before the clean-up resets it.
Class OcuRush.Test.SupplierScene Extends OcuRush.Test.SupplierSceneCase
{

/// The late truck of day 2 is a scene, <b>OCR-&lt;run&gt;-D2-supplier-1</b>, ready with three options, whose issue the KPI <b>OcuRushSupplierLate</b> raised and whose
/// event row leads with the Cocoa Ridge truck (250 units, its only truck). Its
/// <b>share</b>, <b>onTime</b> and <b>delivered</b> figures are the task-1 KPI's value and counts for Cocoa Ridge as <method>OcuRush.Engine.Suppliers.OnTimeById</method> reads
/// them right after, and their source is the KPI's REST path. The truck's figures are its units (250), its cost ($625.00) and its due and
/// new dates, and each names its source: the supplier list, the truck's record and field, or a rule over the truck and its part's purchase order lines. Rushing the truck, chosen through a request under an application set up like <b>/ocurush/api</b>, leaves that request's roles as they were and the engine
/// role's access as it was, and is applied: the truck reads <b>Delivered</b> at its due time of day on the game date, a lot of its part (250 units at the
/// warehouse) is in stock, one ledger line writes the fee (10 percent of the cost), and, once the cubes are synchronized, Cocoa Ridge's on-time and delivered counts
/// are each one higher. Rushing day 3's three-part truck stocks one lot per part, in part order, each with its own units and its own part's shelf life, lands the truck
/// and writes the fee (10 percent of $2,915.00).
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
    Do $$$AssertEquals(tPath, "/api/SC/scbi/v1/kpi/values/OcuRushSupplierOnTime?expandDimension=supplier", "the KPI's REST path is the task-1 KPI's values by supplier")
    Set tShip = "/api/SC/scdata/v1/supplyshipments/" _ ..#TRUCKTWO, tSources = ""
    For tSlot = "supplier", "units", "worth", "due", "arrives" {
        Set tSources = tSources _ tSlot _ "=" _ ..SourceText(..Figure(tScene, tSlot).source) _ ";"
    }
    Do $$$AssertEquals(tSources, "supplier=GET /api/SC/scdata/v1/suppliers?pageSize=1000 name;units=rule " _ tShip _ ";worth=rule " _ tShip _ ",/api/SC/scdata/v1/purchaseorderlines?pageSize=1000&productId=PART001;due=GET " _ tShip _ " estimatedTimeOfArrival;arrives=GET " _ tShip _ " updatedEta;", "each figure of the truck names its source")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("rushevents", tId, .tEvent), "the event row of the scene is read")
    If $IsObject($Get(tEvent)) Do $$$AssertEquals(..Lead(tEvent), ..#TRUCKTWO _ "|250|1", "the event leads with the Cocoa Ridge truck, of 250 units, its only truck")
    Set tTexts = ""
    For tSlot = "units", "worth", "due", "arrives" {
        Set tTexts = tTexts _ ..Figure(tScene, tSlot).text _ "|"
    }
    Do $$$AssertEquals(tTexts, "250|$625.00|December 15, 2026|December 16, 2026|", "the truck's units, cost, due date and new date")
    Do $$$AssertEquals(tScene.text.situation, "A truck from " _ tShare.name _ " carrying 250 units of parts was due on December 15, 2026. It is now expected on December 16, 2026.", "the situation is filled from the figures")
    Do $$$AssertEquals(tScene.text.stakes, "Its parts are worth $625.00 at cost. " _ tShare.name _ " has delivered " _ ##class(OcuRush.Engine.Composer).FormatUnits(tShare.delivered) _ " trucks, " _ ##class(OcuRush.Engine.Composer).FormatUnits(tShare.onTime) _ " of them on time, and its on-time score stands at " _ ##class(OcuRush.Engine.Composer).FormatUnits(tShare.value) _ ".", "and so are the stakes")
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
    Set tIdThree = "OCR-" _ tRun _ "-D3-supplier-1"
    If '..Advance(.tThree) Return
    If '$$$AssertTrue($IsObject(..SceneOf(tThree, "supplier")), "day 3 has a supplier scene") Return
    If '..ChooseDay(tThree, 1) Return
    Set tTruck = ..Truck(..#TRUCKTHREE)
    Do $$$AssertEquals(tTruck.status _ "|" _ tTruck.%Get("actualTimeOfArrival"), "Delivered|2026-12-16T09:00:00Z", "day 3's truck is rushed in on the game date at its due time of day")
    Set tLots = ""
    For tN = 1:1:3 {
        Kill tLot
        Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("productinventories", tIdThree _ "-lot-" _ tN, .tLot), "lot " _ tN _ " of day 3's truck is in stock")
        If '$IsObject($Get(tLot)) Continue
        Set tLots = tLots _ tLot.productId _ ":" _ +tLot.quantity _ ":" _ (tLot.siteLocationId = tTruck.destinationLocationId) _ ";"
        Do ..AssertLotDates(tIdThree, tIdThree _ "-lot-" _ tN, tLot.productId, "2026-12-16")
    }
    Do $$$AssertEquals(tLots, "PART003:350:1;PART004:50:1;PART008:370:1;", "one lot per part, in part order, each with the part's units at the truck's destination")
    Do $$$AssertEquals(..Ledger(tIdThree), "L1|fees||-291.5", "one ledger line writes the fee, 10 percent of the cost")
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
    If $IsObject($Get(tEvent)) Do $$$AssertEquals(..Lead(tEvent), ..#TRUCKTHREE _ "|770|1", "the event leads with the Prairie Crunch truck, of 770 units, its only truck")
    Do $$$AssertEquals(tScene.real.issue.kpi, "OcuRushSupplierLate", "its issue is raised by the supplier KPI")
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

/// A choice whose truck is no longer in transit when it is carried out carries nothing out, in three cases of one game on day 2, each through a pending decision applied
/// through <method>OcuRush.Engine.Choice.Apply</method>: the rush when another process lands the truck after the facts were read (through <class>OcuRush.Test.ChoiceRaceDouble</class>), so that
/// the lot is written before the landing is refused; the rush when the truck was landed before the choice was read; and the cancel of the landed truck. Each returns an error and counts 1, and
/// the whole transaction is rolled back, so there is no lot and no ledger line, the truck is as the landing left it, the decision is pending and the scene ready, no transaction is open and
/// this process holds no world lock.
Method TestAChoiceOfATruckThatIsNoLongerInTransitCarriesNothingOut()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    If '..Advance(.tOne) Return
    If '..ChooseDay(tOne, 0) Return
    If '..Advance(.tTwo) Return
    Set tId = "OCR-" _ tRun _ "-D2-supplier-1"
    Set tScene = ..SceneOf(tTwo, "supplier")
    If '$$$AssertTrue($IsObject(tScene), "day 2 has a supplier scene") Return
    Set tIssue = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(tId).IssueId
    Set tLevel = $TLevel, tTruck = ""
    For tCase = 1:1:3 {
        Kill tLot
        Set tLabel = "case " _ tCase _ ": ", tOption = $Select(tCase = 3: 2, 1: 1)
        Set tClass = $Select(tCase = 1: "OcuRush.Test.ChoiceRaceDouble", 1: "OcuRush.Engine.Choice")
        Do ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET ApplyErrors = 0 WHERE SceneId = ?", tId)
        Do ..DeleteDecisions(tId)
        Do $$$AssertEquals(..InsertDecision(tId, tRun, tIssue, "A", .tDecision, tScene.options.%Get(tOption).id, 1), 0, tLabel _ "a pending decision of the option is stored, marked sent")
        Do $$$AssertStatusNotOK($ClassMethod(tClass, "Apply", tId, tRun, "A", .tResult), tLabel _ "the choice of a truck that is no longer in transit errors")
        Do $$$AssertEquals(##class(OcuRush.Test.ChoiceApplied).Text("SELECT ApplyErrors FROM OcuRush_Store.Scene WHERE SceneId = ?", tId), 1, tLabel _ "the error is counted")
        Set tNow = $$$ISOK(##class(OcuRush.Product.Dataset).GetRecord("productinventories", tId _ "-lot-1", .tLot)) _ "|" _ ##class(OcuRush.Test.ChoiceApplied).LedgerRows(tId).%Size() _ "|" _ ##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status FROM OcuRush_Store.Decision WHERE SceneId = ?", tId) _ "|" _ ##class(OcuRush.Test.ChoiceApplied).Text("SELECT Status FROM OcuRush_Store.Scene WHERE SceneId = ?", tId)
        Do $$$AssertEquals(tNow, "0|0|pending|ready", tLabel _ "no lot and no ledger line, the decision pending and the scene ready")
        Set tRecord = ..Truck(..#TRUCKTWO)
        If tTruck = "" Set tTruck = tRecord.%ToJSON()
        Do $$$AssertEquals(tRecord.status _ "|" _ tRecord.%Get("actualTimeOfArrival"), "Delivered|" _ ##class(OcuRush.Test.ChoiceRaceDouble).#ARRIVED, tLabel _ "the truck is as the landing left it")
        Do $$$AssertEquals(tRecord.%ToJSON(), tTruck, tLabel _ "and no field of it changed")
        Do $$$AssertEquals($TLevel, tLevel, tLabel _ "no transaction is left open")
        Do $$$AssertNotTrue(##class(OcuRush.Engine.WorldLock).Held(), tLabel _ "this process holds no world lock")
    }
}

}
