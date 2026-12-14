/// Pins the supplier on-time KPI of task 1 (Story 3.1, AD-14, AD-5) over one game played through the real HTTP routes of <b>/ocurush/api</b>, as a player
/// plays it, on an installed instance whose active season is <b>fixture-3day</b>: the figures of each supplier move with the trucks that leave transit, and
/// a new game gives the day-0 figures back. It also pins the error guards of <method>OcuRush.Engine.Suppliers.OnTime</method> through the one seam
/// that needs no production change, the definition the product stores: a definition with no dimension answers an entry labeled
/// <b>kpi</b>, and a base condition that matches no shipment answers a zero denominator, which the product refuses with HTTP 500. The games across a new game
/// and the table of slips are in <class>OcuRush.Test.SupplierOnTimeGames</class> and <class>OcuRush.Test.SupplierOnTimeSlips</class>.
Class OcuRush.Test.SupplierOnTimeGame Extends OcuRush.Test.SupplierOnTimeGameCase
{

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
