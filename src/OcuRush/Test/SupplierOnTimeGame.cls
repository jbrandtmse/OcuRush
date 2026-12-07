/// Pins the supplier on-time KPI of task 1 (Story 3.1, AD-14, AD-5) over a whole game played through the real HTTP routes of
/// <b>/ocurush/api</b>, as a player plays it, on an installed instance whose active season is <b>fixture-3day</b>: <b>POST /day/advance</b>
/// for each of the fixture's three days, the first option chosen in every scene of the day through <b>POST /scenes/&lt;id&gt;/choice</b> and read
/// applied through <b>GET /state</b>, and <b>POST /game</b> for a new game. No route shows the suppliers' figures, so each figure is read
/// from <method>OcuRush.Engine.Suppliers.OnTime</method> after the route's call, and each landed truck's arrival from the product's record of it.
/// The figures of each supplier equal day 0 plus the trucks that left transit that day, each counted on time when the arrival the product holds
/// is at most 8 hours after the time requested; a new game gives every supplier's day-0 figures back; and two games in a row land the same trucks at
/// the same times and give the same figures; the fixture's table of slips (which named truck lands or is held back on which day) holds in each of two games. A day the player cannot play stops the test at once, so that each failure names the step.
/// Each test starts from a reset game and, whatever happened, waits for the product's confirmations and puts the KPI definition back
/// before the clean-up resets it. It also pins the error guards of <method>OcuRush.Engine.Suppliers.OnTime</method> through the one seam
/// that needs no production change, the definition the product stores: a definition with no dimension answers an entry labeled
/// <b>kpi</b>, and a base condition that matches no shipment answers a zero denominator, which the product refuses with HTTP 500.
Class OcuRush.Test.SupplierOnTimeGame Extends OcuRush.Test.ApiCase
{

/// The days of the fixture.
Parameter DAYS = 3;

/// The number of trucks that leave transit on each day of the fixture.
Parameter LANDED = "89,7,6";

/// Waits for the product's confirmations and puts the stored KPI definition back as the list gives it, also after a failed test, before the
/// base class's clean-up resets the game.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ..Settle()
    Return $$$ADDSC(##class(OcuRush.Test.SupplierOnTime).PutTheKpiBack(), ##super(testname))
}

/// Waits (at most 40 seconds) until no decision awaits the product and no scene process waits, so that the next reset waits on nothing.
ClassMethod Settle()
{
    For i = 1:1:160 {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.Decision WHERE ProductStatus = 'awaiting'")
        Do tRS.%Next()
        If 'tRS.%GetData(1) && (##class(OcuRush.Product.Analysis).WaitingProcessCount() = 0) Quit
        Hang 0.25
    }
}

/// The trucks in transit as a dynamic object of truck uid to <b>{supplier, requestedAt, updatedEta}</b>, the supplier by name and
/// <b>updatedEta</b> "" for a truck that has none.
ClassMethod ShippedMap() As %DynamicObject
{
    Set tNames = ##class(OcuRush.Test.SupplierOnTime).SupplierNames()
    Set tMap = {}
    Set tIter = ##class(OcuRush.Test.SupplierOnTime).InTransit().%GetIterator()
    While tIter.%GetNext(, .tTruck) {
        Do tMap.%Set(tTruck.uid, {"supplier": (tNames.%Get(tTruck.supplierId)), "requestedAt": (tTruck.requestedTimeOfArrival), "updatedEta": (tTruck.%Get("updatedEta"))})
    }
    Return tMap
}

/// Plays the day <var>day</var> as a player does: <b>POST /day/advance</b>, a read of the state until the scenes are ready, the first option
/// chosen in every scene of the day and a read of the state until every decision reads applied. Returns 1 when the day was played
/// to its end; every step is asserted, and a step that failed ends the day with 0. <var>scenes</var> returns the day's scenes as read from the state
/// (<method>SceneTexts</method>).
Method PlayDay(day As %Integer, Output scenes As %DynamicArray) As %Boolean
{
    Set scenes = []
    Do $$$AssertEquals(..AdvanceDay(.tAdvance), 200, "day " _ day _ " is advanced")
    If '$IsObject($Get(tAdvance)) || '$IsObject(tAdvance.%Get("game")) Return 0
    If '$$$AssertEquals(tAdvance.game.day, day, "the game is on day " _ day) Return 0
    Do ..ReadUntilScenes(.tState)
    If '$IsObject($Get(tState)) || '$IsObject(tState.%Get("game")) || '$IsObject(tState.%Get("scenes")) Return 0
    If '$$$AssertEquals(tState.game.phase, "scenes", "day " _ day _ " reaches its scenes") Return 0
    Set scenes = ..SceneTexts(tState)
    Set tChosen = 0, tRefused = 0
    Set tIter = tState.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        If tScene.status '= "ready" Set tRefused = tRefused + 1 Continue
        Do $$$AssertEquals(..Choose(tScene.id, tScene.options.%Get(0).id, .tBody), 202, "a scene of day " _ day _ " is chosen")
        Set tChosen = tChosen + 1
    }
    If '$$$AssertEquals(tRefused, 0, "every scene of day " _ day _ " is ready") Return 0
    If '$$$AssertTrue(tChosen > 0, "day " _ day _ " has a scene") Return 0
    For i = 1:1:400 {
        Set tStatus = ..Get("/state", .tState)
        Set tApplied = 0
        If (tStatus = 200) && $IsObject(tState.%Get("scenes")) {
            Set tScenes = tState.scenes.%GetIterator()
            While tScenes.%GetNext(, .tScene) {
                If $IsObject(tScene.%Get("decision")) && (tScene.decision.%Get("status") = "applied") Set tApplied = tApplied + 1
            }
        }
        If tChosen && (tApplied = tChosen) Quit
        Hang 0.05
    }
    Do $$$AssertEquals(tApplied, tChosen, "every choice of day " _ day _ " is applied")
    Return (tApplied = tChosen)
}

/// The scenes of <var>state</var> as a dynamic array of <b>{id, kind, content, figures}</b>, in the state's order: the id with the game's
/// run taken out (<b>OCR-&lt;run&gt;-</b>), the kind, the content scene's id from the store, and, for a <b>supplier</b> scene, each figure's slot and text (<b>slot=text;</b>), the figures
/// that a second game must give again; "" for another kind.
ClassMethod SceneTexts(state As %DynamicObject) As %DynamicArray
{
    Set tList = [], tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tIter = state.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ContentId FROM OcuRush_Store.Scene WHERE SceneId = ?", tScene.id)
        Do tRS.%Next()
        Set tFigures = ""
        If tScene.kind = "supplier" {
            Set tFigureIter = tScene.real.figures.%GetIterator()
            While tFigureIter.%GetNext(, .tFigure) {
                Set tFigures = tFigures _ tFigure.slot _ "=" _ tFigure.text _ ";"
            }
        }
        Do tList.%Push({"id": ($Replace(tScene.id, "OCR-" _ tRun _ "-", "")), "kind": (tScene.kind), "content": (tRS.%GetData(1)), "figures": (tFigures)})
    }
    Return tList
}

/// Plays the fixture's three days through <method>PlayDay</method> and records each in <var>days</var>, a dynamic array of
/// <b>{day, scenes, inTransit, slipped, landed, figures}</b>: the day's scenes (<method>SceneTexts</method>), the number of trucks in transit after the day, the uid and <b>updatedEta</b> of each truck in transit that has
/// one, the trucks that left transit that day, in uid order, each
/// <b>{uid, supplier, requestedAt, arrivedAt, status}</b> from the product's record of it, and the figures of
/// <method>OcuRush.Engine.Suppliers.OnTime</method> after it. <var>start</var> returns the figures at the start as JSON text. Returns 1 when all days were played.
Method PlayGame(Output days As %DynamicArray, Output start As %String) As %Boolean
{
    Set days = [], start = ""
    If '$$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tZero), "the figures at the start are read") Return 0
    Set start = tZero.%ToJSON()
    Set tBefore = ..ShippedMap()
    For tDay = 1:1:..#DAYS {
        If '..PlayDay(tDay, .tScenes) Return 0
        Set tAfter = ..ShippedMap()
        Kill tLeft
        Set tIter = tBefore.%GetIterator()
        While tIter.%GetNext(.tUid, .tInfo) {
            If 'tAfter.%IsDefined(tUid) Set tLeft(tUid) = tInfo
        }
        Set tSlipped = {}
        Set tIter = tAfter.%GetIterator()
        While tIter.%GetNext(.tUid, .tInfo) {
            If tInfo.updatedEta '= "" Do tSlipped.%Set(tUid, tInfo.updatedEta)
        }
        Set tLanded = [], tUnread = 0
        Set tUid = ""
        For {
            Set tUid = $Order(tLeft(tUid))
            Quit:tUid=""
            Set tRead = ##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", tUid, .tRecord)
            If $$$ISERR(tRead) || '$IsObject($Get(tRecord)) Set tUnread = tUnread + 1 Continue
            Set tInfo = tLeft(tUid)
            Do tLanded.%Push({"uid": (tUid), "supplier": (tInfo.supplier), "requestedAt": (tInfo.requestedAt), "arrivedAt": (tRecord.%Get("actualTimeOfArrival")), "status": (tRecord.%Get("status"))})
        }
        If '$$$AssertEquals(tUnread, 0, "every truck landed on day " _ tDay _ " is read") Return 0
        If '$$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tNow), "the figures after day " _ tDay _ " are read") Return 0
        Do days.%Push({"day": (tDay), "scenes": (tScenes), "inTransit": (tAfter.%Size()), "slipped": (tSlipped), "landed": (tLanded), "figures": (tNow)})
        Set tBefore = tAfter
    }
    Return 1
}

/// The figures of <var>shares</var> as text, one <b>onTime/delivered/value</b> triple per supplier.
ClassMethod Figures(shares As %DynamicObject) As %String
{
    Set tText = "", tIter = shares.%GetIterator()
    While tIter.%GetNext(.tName, .tShare) {
        Set tText = tText _ tName _ " " _ tShare.onTime _ "/" _ tShare.delivered _ "/" _ tShare.value _ ";"
    }
    Return tText
}

/// A player plays the three days through the routes: after each, 89, 7 and 6 trucks have left transit, every landed truck reads <b>Delivered</b> with an
/// arrival time, and each supplier's on-time and delivered counts equal the counts of the day before plus its landed trucks (a truck on time when its
/// arrival is at most 8 hours after the time requested); the figures change every day, and the delivered total goes 1667, 1756, 1763, 1769.
/// The season's slip rule holds two named trucks back: the product's record of <b>822ba292</b> carries its <b>updatedEta</b> after day 2 and it
/// is delivered on day 3 at that time, and the record of <b>deb80f67</b> still reads <b>Shipped</b> with its <b>updatedEta</b> after day 3.
/// Then <b>POST /game</b> is answered 200, every supplier's figures are the day-0 figures again and the 110 trucks are in transit with no <b>updatedEta</b>; day 1
/// is played again, and the advance of day 2, which writes the slip of the Cocoa Ridge truck, made by a request under an application set up like
/// <b>/ocurush/api</b>, leaves that request's roles as they were; and the engine role's access is the same after the game as before it.
Method TestAGameOverHttpMovesEachSuppliersFiguresAndANewGameBringsDayZeroBack()
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tZero), "day 0 is read")
    If '$IsObject($Get(tZero)) Return
    Do $$$AssertEquals(##class(OcuRush.Test.SupplierOnTime).Delivered(tZero), 1667, "the suppliers have 1,667 delivered trucks at day 0")
    Set tIter = tZero.%GetIterator()
    While tIter.%GetNext(.tName, .tShare) {
        Set tOn(tName) = tShare.onTime, tDelivered(tName) = tShare.delivered
    }
    Set tAccess = ##class(OcuRush.Product.Security).EngineAccessState().%ToJSON()
    If '..PlayGame(.tDays) Return
    Set tSlipOne = "822ba292-11dc-4e01-a12c-ea9845c23082", tSlipTwo = "deb80f67-33ec-4ed7-ad3d-f3abb1e9ebde"
    Do $$$AssertEquals(tDays.%Get(0).slipped.%Size(), 0, "no truck is slipped after day 1")
    Do $$$AssertEquals(tDays.%Get(1).slipped.%Get(tSlipOne), "2026-12-16T09:00:00Z", "the product's record of the Cocoa Ridge truck holds its updated arrival after day 2")
    Do $$$AssertEquals(tDays.%Get(1).slipped.%Size(), 1, "and no other truck has one")
    Do $$$AssertEquals(tDays.%Get(2).slipped.%Size(), 1, "one truck in transit holds an updated arrival after day 3")
    Do $$$AssertEquals(tDays.%Get(2).slipped.%Get(tSlipTwo), "2026-12-17T09:00:00Z", "the product's record of the Prairie Crunch truck holds its updated arrival after the season")
    Set tLandedOne = ""
    Set tIter = tDays.%Get(2).landed.%GetIterator()
    While tIter.%GetNext(, .tTruck) {
        If tTruck.uid = tSlipOne Set tLandedOne = tTruck.arrivedAt _ "|" _ tTruck.status
    }
    Do $$$AssertEquals(tLandedOne, "2026-12-16T09:00:00Z|Delivered", "the Cocoa Ridge truck is delivered on day 3 at its updated arrival")
    Set tWanted = $ListFromString(..#LANDED), tTotal = 1667, tPrevious = ..Figures(tZero)
    For tDay = 1:1:..#DAYS {
        Set tRecord = tDays.%Get(tDay - 1)
        Do $$$AssertEquals(tRecord.landed.%Size(), $List(tWanted, tDay), $List(tWanted, tDay) _ " trucks left transit on day " _ tDay)
        Set tNotDelivered = 0, tNoArrival = 0, tUnknown = 0
        Set tTrucks = tRecord.landed.%GetIterator()
        While tTrucks.%GetNext(, .tTruck) {
            If tTruck.status '= "Delivered" Set tNotDelivered = tNotDelivered + 1
            If tTruck.arrivedAt = "" Set tNoArrival = tNoArrival + 1 Continue
            If '$Data(tDelivered(tTruck.supplier)) Set tUnknown = tUnknown + 1 Continue
            Set tDelivered(tTruck.supplier) = tDelivered(tTruck.supplier) + 1
            If ##class(OcuRush.Test.SupplierOnTime).Seconds(tTruck.arrivedAt) <= (##class(OcuRush.Test.SupplierOnTime).Seconds(tTruck.requestedAt) + ##class(OcuRush.Test.SupplierOnTime).#ONTIMESECONDS) Set tOn(tTruck.supplier) = tOn(tTruck.supplier) + 1
        }
        Do $$$AssertEquals(tNotDelivered, 0, "every truck landed on day " _ tDay _ " reads Delivered")
        Do $$$AssertEquals(tNoArrival, 0, "every truck landed on day " _ tDay _ " holds an arrival time")
        Do $$$AssertEquals(tUnknown, 0, "every truck landed on day " _ tDay _ " has a known supplier")
        Set tTotal = tTotal + tRecord.landed.%Size()
        Do $$$AssertEquals(##class(OcuRush.Test.SupplierOnTime).Delivered(tRecord.figures), tTotal, "the delivered total after day " _ tDay _ " is " _ tTotal)
        Do $$$AssertEquals(tRecord.figures.%Size(), tZero.%Size(), "every supplier is answered after day " _ tDay)
        Set tWrong = 0
        Set tIter = tRecord.figures.%GetIterator()
        While tIter.%GetNext(.tName, .tShare) {
            If '$Data(tOn(tName)) || (tShare.onTime '= $Get(tOn(tName))) || (tShare.delivered '= $Get(tDelivered(tName))) Set tWrong = tWrong + 1
        }
        Do $$$AssertEquals(tWrong, 0, "after day " _ tDay _ " every supplier's counts are the day before plus its landed trucks")
        Set tNow = ..Figures(tRecord.figures)
        Do $$$AssertTrue(tNow '= tPrevious, "day " _ tDay _ " changed the figures")
        Set tPrevious = tNow
    }
    Do ..Settle()
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tAgain), "the figures after the new game are read")
    Do $$$AssertTrue($IsObject($Get(tAgain)) && (tAgain.%ToJSON() = tZero.%ToJSON()), "every supplier's figures are the day-0 figures again")
    Do $$$AssertEquals(##class(OcuRush.Test.SupplierOnTime).InTransit().%Size() _ "|" _ ##class(OcuRush.Test.Slip).Slipped(), "110|0", "every truck is in transit again and none holds an updated arrival")
    If '..PlayDay(1) Return
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged), "the probe application is made like /ocurush/api")
    Set tStatus = ..Request("GET", ..#PROBEAPP _ "/engine/advance", .tAnswer, , , 60)
    Do $$$AssertEquals(tStatus, 200, "the probe's advance of day 2 is answered 200")
    Do $$$AssertTrue($IsObject(tAnswer) && tAnswer.ok && (tAnswer.refusal = ""), "day 2 was advanced under the request")
    If $IsObject(tAnswer) Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "the request's roles after an advance that writes a slip are the roles before")
    Do $$$AssertEquals(##class(OcuRush.Test.Slip).Truck(tSlipOne).%Get("updatedEta"), "2026-12-16T09:00:00Z", "that advance slipped the Cocoa Ridge truck under the request")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).EngineAccessState().%ToJSON(), tAccess, "the engine role's access is the same after the game as before it")
}

/// Two games in a row, a new game between them: each day of the second game lands the same trucks, with the same arrival times, and gives the same
/// figures as that day of the first, with the same scenes (their ids with the run taken out, kinds and content ids) and, in the supplier scenes of days 2 and 3, the same figure
/// texts, and the figures after the new game are those at the start of the first. The first game's days land 89, 7 and 6 trucks and
/// two trucks hold an updated arrival, so that the equality is not between two empty games; each day's map of updated arrivals is part of what is compared.
Method TestTwoGamesInARowLandTheSameTrucksAndGiveTheSameFigures()
{
    If '..PlayGame(.tFirst, .tStart) Return
    Do ..Settle()
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tBack), "the figures after the new game are read")
    Do $$$AssertTrue($IsObject($Get(tBack)) && (tBack.%ToJSON() = tStart), "the figures after the new game are those at the start of the first game")
    If '..PlayGame(.tSecond, .tStartAgain) Return
    Do $$$AssertTrue(tStartAgain = tStart, "the second game starts from the same figures")
    Set tWanted = $ListFromString(..#LANDED), tDiffer = 0, tEmpty = 0
    For tDay = 1:1:..#DAYS {
        Set tOne = tFirst.%Get(tDay - 1), tTwo = tSecond.%Get(tDay - 1)
        If tOne.landed.%Size() '= $List(tWanted, tDay) Set tEmpty = tEmpty + 1
        If (tOne.%ToJSON() '= tTwo.%ToJSON()) Set tDiffer = tDiffer + 1
    }
    Do $$$AssertEquals(tEmpty, 0, "the first game landed 89, 7 and 6 trucks")
    Do $$$AssertEquals(tFirst.%Get(1).slipped.%Size() + tFirst.%Get(2).slipped.%Size(), 2, "and two trucks held an updated arrival after days 2 and 3")
    Do $$$AssertEquals(tDiffer, 0, "no day of the second game differs from that day of the first in its scenes, trucks, arrival times or figures")
    Set tSupplierScenes = ""
    For tDay = 1:1:..#DAYS {
        Set tCount = 0, tScenes = tFirst.%Get(tDay - 1).scenes.%GetIterator()
        While tScenes.%GetNext(, .tScene) {
            If (tScene.kind = "supplier") && (tScene.content = "supplier-late-truck") && (tScene.figures [ "share=") Set tCount = tCount + 1
        }
        Set tSupplierScenes = tSupplierScenes _ $Select(tSupplierScenes = "": "", 1: ",") _ tCount
    }
    Do $$$AssertEquals(tSupplierScenes, "0,1,1", "the games' scenes hold the late truck of days 2 and 3 with its figures, so that the comparison is not between two games with none: " _ tSupplierScenes)
}

/// Asserts the table of the fixture's slips on <var>days</var> (<method>PlayGame</method>'s record of a game), each assertion starting with <var>label</var>:
/// by day, the trucks that left transit, the trucks in transit and the trucks that hold an <b>updatedEta</b>, from the product's own records.
/// Day 1 lands the first named truck (Cocoa Ridge at 90), day 2 lands the Ribbon &amp; Box truck and holds the Cocoa Ridge truck back to December 16, day 3 lands
/// that truck 24 hours after its requested time and holds the Prairie Crunch truck back past the season; 89, 7 and 6 trucks leave, 21, 14 and 8 stay, and an unnamed truck
/// is never held back.
Method AssertTable(days As %DynamicArray, label As %String)
{
    Set tKept = "f4d42743-8302-4e8e-b8ee-ae50ae402518", tRibbon = "70a70c59-a128-498b-b322-008e583038dc"
    Set tCocoa = "822ba292-11dc-4e01-a12c-ea9845c23082", tPrairie = "deb80f67-33ec-4ed7-ad3d-f3abb1e9ebde"
    Set tWantLeft = $ListBuild(21, 14, 8), tWantLanded = $ListFromString(..#LANDED)
    For tDay = 1:1:..#DAYS {
        Set tRecord = days.%Get(tDay - 1)
        Kill tLanded
        Set tIter = tRecord.landed.%GetIterator()
        While tIter.%GetNext(, .tTruck) {
            Set tLanded(tTruck.uid) = tTruck.arrivedAt _ "|" _ tTruck.requestedAt _ "|" _ tTruck.status
        }
        Do $$$AssertEquals(tRecord.landed.%Size() _ "|" _ tRecord.inTransit, $List(tWantLanded, tDay) _ "|" _ $List(tWantLeft, tDay), label _ "day " _ tDay _ " lands " _ $List(tWantLanded, tDay) _ " trucks and leaves " _ $List(tWantLeft, tDay) _ " in transit")
        Do $$$AssertEquals($Data(tLanded(tKept)) _ "|" _ $Data(tLanded(tRibbon)) _ "|" _ $Data(tLanded(tCocoa)) _ "|" _ $Data(tLanded(tPrairie)), $Case(tDay, 1: "1|0|0|0", 2: "0|1|0|0", 3: "0|0|1|0"), label _ "day " _ tDay _ " lands the named trucks the table gives")
        Set tSlipped = tRecord.slipped
        Set tWantSlipped = $Case(tDay, 1: "0|", 2: "1|" _ tCocoa _ "=2026-12-16T09:00:00Z", 3: "1|" _ tPrairie _ "=2026-12-17T09:00:00Z")
        Set tGot = tSlipped.%Size() _ "|"
        Set tNext = tSlipped.%GetIterator()
        While tNext.%GetNext(.tUid, .tAt) {
            Set tGot = tGot _ tUid _ "=" _ tAt
        }
        Do $$$AssertEquals(tGot, tWantSlipped, label _ "after day " _ tDay _ " the trucks holding an updated arrival time are the table's")
    }
    Set tIter = days.%Get(2).landed.%GetIterator()
    Set tLate = ""
    While tIter.%GetNext(, .tTruck) {
        If tTruck.uid = tCocoa Set tLate = ##class(OcuRush.Test.SupplierOnTime).Seconds(tTruck.arrivedAt) - ##class(OcuRush.Test.SupplierOnTime).Seconds(tTruck.requestedAt)
    }
    Do $$$AssertEquals(tLate, 86400, label _ "the Cocoa Ridge truck lands on day 3, 24 hours after its requested time")
}

/// The table of the fixture's slips holds over real HTTP, in a game and again in the game after a new game: <method>AssertTable</method> on each game, and after
/// the new game every truck is in transit with no <b>updatedEta</b> (110 trucks, none slipped) before the second game's day 1.
Method TestTheSlipTableHoldsOverHttpInEachOfTwoGames()
{
    If '..PlayGame(.tFirst) Return
    Do ..AssertTable(tFirst, "game 1: ")
    Do ..Settle()
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200")
    Do $$$AssertEquals(##class(OcuRush.Test.SupplierOnTime).InTransit().%Size() _ "|" _ ##class(OcuRush.Test.Slip).Slipped(), "110|0", "after the new game 110 trucks are in transit and none holds an updated arrival time")
    If '..PlayGame(.tSecond) Return
    Do ..AssertTable(tSecond, "game 2: ")
}

/// A stored definition that is not expanded by supplier, and one whose base matches no shipment (a zero denominator), each make
/// <method>OcuRush.Engine.Suppliers.OnTime</method> return an error and "" in <b>shares</b>: the first names the answer as not expanded,
/// the second carries the product's HTTP 500 and not the "no entries" text. The definition is put back, and the figures with it (the six suppliers).
Method TestAnAnswerNotBySupplierOrRefusedByTheProductIsAnErrorWithNoShares()
{
    Set tWant = ##class(OcuRush.Install.KpiDefinitions).ForTask(##class(OcuRush.Engine.Suppliers).#TASK)
    Set tPlain = {}.%FromJSON(tWant.%ToJSON())
    Set tPlain.deepseeKpiSpec.kpiDimensions = []
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).EnsureKpiDefinition(tPlain, .tChange), "the stored definition has no dimension")
    Do $$$AssertEquals(tChange, "updated", "the change is stored")
    Set tShares = "unset"
    Set tSC = ##class(OcuRush.Engine.Suppliers).OnTime(.tShares)
    Do $$$AssertStatusNotOK(tSC, "an answer not expanded by supplier is an error")
    Do $$$AssertTrue($$$ISERR(tSC) && ($System.Status.GetErrorText(tSC) [ "is not expanded"), "which names the answer as not expanded")
    Do $$$AssertEquals(tShares, "", "and no shares are returned")
    Set tEmpty = {}.%FromJSON(tWant.%ToJSON())
    Do tEmpty.deepseeKpiSpec.baseConditions.%Set(0, "[actualTimeOfArrival].[H1].[value].&[NoSuchValue]")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).EnsureKpiDefinition(tEmpty, .tChange), "the stored base matches no shipment")
    Do $$$AssertEquals(tChange, "updated", "the change is stored")
    Set tShares = "unset"
    Set tSC = ##class(OcuRush.Engine.Suppliers).OnTime(.tShares)
    Do $$$AssertStatusNotOK(tSC, "a zero denominator is an error")
    Do $$$AssertTrue($$$ISERR(tSC) && ($System.Status.GetErrorText(tSC) [ "HTTP 500"), "which carries the product's HTTP 500")
    Do $$$AssertEquals(tShares, "", "and no shares are returned")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).EnsureKpiDefinition(tWant, .tChange), "the definition is put back")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tBack), "the figures are read again")
    Do $$$AssertEquals($Select($IsObject($Get(tBack)): tBack.%Size(), 1: -1), 6, "for the six suppliers")
}

}
