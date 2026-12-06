/// Pins the rules of the day's world step that need no instance (DW-1, AD-14): the good-lot function and the next lot, its head
/// (<class>OcuRush.Engine.Lots</class>), the shortfall of a take (<method>OcuRush.Engine.World.Draw</method>), the need of a part over a
/// window of dates (<method>OcuRush.Engine.World.Need</method>), the trucks that land in a window
/// (<method>OcuRush.Engine.World.Landings</method>), the shelf life of a part (<method>OcuRush.Engine.World.ShelfLife</method>) and the
/// lots and the trucks a day's plan lands (<method>OcuRush.Engine.World.Build</method>). It reads only the values it builds, so it runs anywhere the classes are
/// compiled.
Class OcuRush.Test.WorldRule Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// A lot as the data API lists it: <var>uid</var>, <var>item</var> at <var>location</var> holding <var>quantity</var> and
/// expiring at <var>expires</var>.
ClassMethod Lot(uid As %String, item As %String, location As %String, quantity As %Integer, expires As %String) As %DynamicObject
{
    Return {"uid": (uid), "productId": (item), "siteLocationId": (location), "quantity": (quantity), "expirationDate": (expires)}
}

/// The uids of <var>lots</var> in order, comma separated.
ClassMethod Uids(lots As %DynamicArray) As %String
{
    Set tText = ""
    Set tIter = lots.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tLot.uid
    }
    Return tText
}

/// Good lots come back earliest expiry first, then lowest uid. A lot that is expired, holds nothing, expires on the game
/// date plus 21 days or belongs to another part is left out, and one that expires a day later is in; a location keeps only
/// its lots; a smaller <b>minDays</b> lets a shorter-dated lot in.
Method TestGoodLotsComeInExpiryOrder()
{
    Set tLots = [
        (..Lot("c-late", "PART1", "LOC-A", 10, "2027-02-01T09:00:00Z")),
        (..Lot("b-tie", "PART1", "LOC-A", 10, "2027-01-10T09:00:00Z")),
        (..Lot("a-tie", "PART1", "LOC-B", 10, "2027-01-10T09:00:00Z")),
        (..Lot("d-edge-out", "PART1", "LOC-A", 10, "2027-01-04T23:00:00Z")),
        (..Lot("e-edge-in", "PART1", "LOC-A", 10, "2027-01-05T00:00:00Z")),
        (..Lot("f-expired", "PART1", "LOC-A", 10, "2026-12-01T09:00:00Z")),
        (..Lot("g-empty", "PART1", "LOC-A", 0, "2027-03-01T09:00:00Z")),
        (..Lot("h-other-part", "PART2", "LOC-A", 10, "2027-03-01T09:00:00Z"))
    ]
    Set tGood = ##class(OcuRush.Engine.Lots).Good(tLots, "PART1", "2026-12-14")
    Do $$$AssertEquals(..Uids(tGood), "e-edge-in,a-tie,b-tie,c-late", "good lots: expiry order, uid on a tie, and the 21-day edge is out at +21 and in at +22")
    Do $$$AssertEquals(..Uids(##class(OcuRush.Engine.Lots).Good(tLots, "PART1", "2026-12-14", , "LOC-A")), "e-edge-in,b-tie,c-late", "a location keeps only its lots")
    Do $$$AssertEquals(..Uids(##class(OcuRush.Engine.Lots).Good(tLots, "PART1", "2026-12-14", 0)), "d-edge-out,e-edge-in,a-tie,b-tie,c-late", "with no minimum, every lot that is not expired and holds some is good")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).#MINDAYS, 21, "the default is 21 days")
}

/// <method>OcuRush.Engine.Lots.Next</method> is the head of <method>OcuRush.Engine.Lots.Good</method> (AD-14): for each part, date and number of
/// days it names the first good lot, whatever the location (the head of a tie is the lot of the other location, which a location filter would
/// skip), and it is "" for a part with no good lot, for a date past every expiry and for no lots at all.
Method TestTheNextLotIsTheFirstGoodLot()
{
    Set tLots = [
        (..Lot("c-late", "PART1", "LOC-A", 10, "2027-02-01T09:00:00Z")),
        (..Lot("b-tie", "PART1", "LOC-A", 10, "2027-01-10T09:00:00Z")),
        (..Lot("a-tie", "PART1", "LOC-B", 10, "2027-01-10T09:00:00Z")),
        (..Lot("d-edge-out", "PART1", "LOC-A", 10, "2027-01-04T23:00:00Z")),
        (..Lot("e-edge-in", "PART1", "LOC-A", 10, "2027-01-05T00:00:00Z")),
        (..Lot("f-expired", "PART1", "LOC-A", 10, "2026-12-01T09:00:00Z")),
        (..Lot("g-empty", "PART1", "LOC-A", 0, "2027-03-01T09:00:00Z")),
        (..Lot("h-only", "PART2", "LOC-B", 10, "2027-03-01T09:00:00Z"))
    ]
    Set tChecked = 0, tFaults = 0
    For tItem = "PART1", "PART2", "PART3" {
        For tAsOf = "2026-12-14", "2026-12-01", "2027-01-09", "2027-02-01", "2030-01-01" {
            For tDays = 0, 21 {
                Set tGood = ##class(OcuRush.Engine.Lots).Good(tLots, tItem, tAsOf, tDays)
                Set tNext = ##class(OcuRush.Engine.Lots).Next(tLots, tItem, tAsOf, tDays)
                Set tWant = $Select(tGood.%Size(): tGood.%Get(0).uid, 1: "")
                Set tChecked = tChecked + 1
                If $Select($IsObject(tNext): tNext.uid, 1: tNext) '= tWant Set tFaults = tFaults + 1
            }
        }
        Set tNext = ##class(OcuRush.Engine.Lots).Next(tLots, tItem, "2026-12-14")
        Set tGood = ##class(OcuRush.Engine.Lots).Good(tLots, tItem, "2026-12-14")
        Do $$$AssertEquals($Select($IsObject(tNext): tNext.uid, 1: tNext), $Select(tGood.%Size(): tGood.%Get(0).uid, 1: ""), "the default days give Good's head for " _ tItem)
    }
    Do $$$AssertEquals(tChecked, 30, "30 combinations of part, date and days were compared")
    Do $$$AssertEquals(tFaults, 0, "Next is Good's head in each of them")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).Next(tLots, "PART1", "2026-12-14").uid, "e-edge-in", "the part's next lot at 2026-12-14 is the one that expires first after the 21 days")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).Next(tLots, "PART1", "2026-12-14", 0).uid, "d-edge-out", "at 0 days it is the first lot that is not expired")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).Next([(..Lot("a-tie", "PART1", "LOC-B", 10, "2027-01-10T09:00:00Z")), (..Lot("b-tie", "PART1", "LOC-A", 10, "2027-01-10T09:00:00Z"))], "PART1", "2026-12-14").uid, "a-tie", "a tie goes to the lowest uid, whatever the location")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).Next(tLots, "PART3", "2026-12-14"), "", "a part with no lot has no next lot")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).Next(tLots, "PART1", "2030-01-01"), "", "a date past every expiry has no next lot")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).Next(tLots, "PART2", "2027-02-15"), "", "a part whose only lot expires within the days has no next lot")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).Next([], "PART1", "2026-12-14"), "", "no lots at all have no next lot")
}

/// Good stock of 50 against a need of 80 takes every good lot in expiry order and reports a shortfall of 30; the expired,
/// short-dated and empty lots are not taken from; a need that good stock covers has no shortfall and takes only what it
/// needs.
Method TestPackingReportsTheShortfall()
{
    Set tLots = [
        (..Lot("late", "PART1", "LOC-A", 20, "2027-03-01T09:00:00Z")),
        (..Lot("early", "PART1", "LOC-A", 30, "2027-02-01T09:00:00Z")),
        (..Lot("short", "PART1", "LOC-A", 99, "2026-12-30T09:00:00Z")),
        (..Lot("expired", "PART1", "LOC-A", 99, "2026-12-01T09:00:00Z")),
        (..Lot("empty", "PART1", "LOC-A", 0, "2027-04-01T09:00:00Z"))
    ]
    Set tShortfall = ##class(OcuRush.Engine.World).Draw(tLots, "PART1", "LOC-A", 80, "2026-12-14", .tTakes)
    Do $$$AssertEquals(tShortfall, 30, "the shortfall is the need that good stock cannot cover")
    Do $$$AssertEquals(tTakes.%ToJSON(), "[{""uid"":""early"",""before"":30,""after"":0},{""uid"":""late"",""before"":20,""after"":0}]", "every good lot is taken in expiry order, and no other")
    Set tShortfall = ##class(OcuRush.Engine.World).Draw(tLots, "PART1", "LOC-A", 40, "2026-12-14", .tTakes)
    Do $$$AssertEquals(tShortfall, 0, "a need that good stock covers has no shortfall")
    Do $$$AssertEquals(tTakes.%ToJSON(), "[{""uid"":""early"",""before"":30,""after"":0},{""uid"":""late"",""before"":20,""after"":10}]", "the last lot is taken as far as the need goes")
}

/// The need sums every covered date: a row that starts inside the window counts from its start, one that ends inside it stops
/// at its end, a row outside it counts nothing, only the lines of the basket that are not alternates count, and two lines of one
/// part in a basket add up. The sum is rounded half up once for the window, from exact fractions: one unit over two days for one
/// date is 1, and 4 units over 7 days for three dates is 2, not 1 + 1 + 1.
Method TestNeedCoversEveryDateAndRoundsHalfUp()
{
    Set tBom = [
        {"productId": "PROD1", "itemId": "PARTX", "isAlternate": 0, "quantity": 3},
        {"productId": "PROD1", "itemId": "PARTY", "isAlternate": 1, "quantity": 5},
        {"productId": "PROD2", "itemId": "PARTZ", "isAlternate": 0, "quantity": 1},
        {"productId": "PROD3", "itemId": "PARTW", "isAlternate": 0, "quantity": 1}
    ]
    Set tDemand = [
        {"locationId": "LOC-A", "productId": "PROD1", "startDate": "2026-12-10T09:00:00Z", "timeFrameDays": 7, "quantity": 7},
        {"locationId": "LOC-A", "productId": "PROD1", "startDate": "2026-12-14T09:00:00Z", "timeFrameDays": 2, "quantity": 4},
        {"locationId": "LOC-A", "productId": "PROD1", "startDate": "2026-12-06T09:00:00Z", "timeFrameDays": 8, "quantity": 8},
        {"locationId": "LOC-A", "productId": "PROD1", "startDate": "2026-12-15T09:00:00Z", "timeFrameDays": 7, "quantity": 700},
        {"locationId": "LOC-B", "productId": "PROD2", "startDate": "2026-12-14T09:00:00Z", "timeFrameDays": 2, "quantity": 1},
        {"locationId": "LOC-A", "productId": "PROD3", "startDate": "2026-12-01T09:00:00Z", "timeFrameDays": 7, "quantity": 4}
    ]
    Set tNeed = ##class(OcuRush.Engine.World).Need(tDemand, tBom, "2026-12-11", "2026-12-14")
    Do $$$AssertEquals(tNeed.%Get("PARTX|LOC-A"), 21, "dates 12, 13, 14: the row active on all three gives 9, the row that starts on the 14th 6 and the row that ends on the 13th 6")
    Do $$$AssertEquals(tNeed.%IsDefined("PARTY|LOC-A"), 0, "an alternate line adds no need")
    Do $$$AssertEquals(tNeed.%Get("PARTZ|LOC-B"), 1, "one unit over two days for one date is a half, which rounds up to 1")
    Do $$$AssertEquals(tNeed.%IsDefined("PARTW|LOC-A"), 0, "a row that ended before the window adds no need")
    Do $$$AssertEquals(tNeed.%ToJSON(), "{""PARTX|LOC-A"":21,""PARTZ|LOC-B"":1}", "a need of 0 is not listed")
    Set tNeed = ##class(OcuRush.Engine.World).Need([{"locationId": "LOC-A", "productId": "PROD3", "startDate": "2026-12-10T09:00:00Z", "timeFrameDays": 7, "quantity": 4}], tBom, "2026-12-11", "2026-12-14")
    Do $$$AssertEquals(tNeed.%Get("PARTW|LOC-A"), 2, "4 units over 7 days for three dates is 12/7, which rounds to 2")
    Set tNeed = ##class(OcuRush.Engine.World).Need([{"locationId": "LOC-A", "productId": "PROD3", "startDate": "2026-12-01T09:00:00Z", "timeFrameDays": 30, "quantity": 5}, {"locationId": "LOC-A", "productId": "PROD3", "startDate": "2026-12-01T09:00:00Z", "timeFrameDays": 7, "quantity": 7}], tBom, "2026-12-03", "2026-12-06")
    Do $$$AssertEquals(tNeed.%Get("PARTW|LOC-A"), 4, "5/30 and 7/7 over three dates add to exactly 3.5, which rounds up to 4")
    Set tNeed = ##class(OcuRush.Engine.World).Need([{"locationId": "LOC-A", "productId": "PROD4", "startDate": "2026-12-12T09:00:00Z", "timeFrameDays": 3, "quantity": 3}], [{"productId": "PROD4", "itemId": "PARTV", "isAlternate": 0, "quantity": 3}, {"productId": "PROD4", "itemId": "PARTV", "isAlternate": 0, "quantity": 2}], "2026-12-11", "2026-12-14")
    Do $$$AssertEquals(tNeed.%Get("PARTV|LOC-A"), 15, "two lines of one part in a basket add up: 3 units over 3 days for three dates, times 3 + 2")
}


/// A need is taken only from the lots at its own location: the lots of another location are left alone, even when they expire
/// sooner.
Method TestPackingTakesOnlyFromTheLotsOfItsLocation()
{
    Set tLots = [
        (..Lot("b-sooner", "PART1", "LOC-B", 40, "2027-02-01T09:00:00Z")),
        (..Lot("a-later", "PART1", "LOC-A", 40, "2027-03-01T09:00:00Z"))
    ]
    Set tShortfall = ##class(OcuRush.Engine.World).Draw(tLots, "PART1", "LOC-A", 25, "2026-12-14", .tTakes)
    Do $$$AssertEquals(tShortfall, 0, "the lot at the location covers the need")
    Do $$$AssertEquals(tTakes.%ToJSON(), "[{""uid"":""a-later"",""before"":40,""after"":15}]", "the lot of the other location, which expires sooner, is not taken from")
}

/// Packing draws from the lots <method>OcuRush.Engine.Lots.Good</method> names, at the edge of its rule too (Story 3.2b, AD-14: the detector, the route and
/// packing are one rule): on 2026-12-14 the lot that expires 21 days later (2027-01-04) is not drawn from, and the one that expires 22 days later is. A need
/// that good stock covers takes the lot at +22 first and then the later one, and the lots drawn from, in order, are the uids of the rule's own list.
Method TestPackingDrawsFromTheEdgeOfTheGoodLotRule()
{
    Set tLots = [
        (..Lot("late", "PART1", "LOC-A", 10, "2027-02-01T09:00:00Z")),
        (..Lot("edge-in", "PART1", "LOC-A", 10, "2027-01-05T00:00:00Z")),
        (..Lot("edge-out", "PART1", "LOC-A", 10, "2027-01-04T23:00:00Z"))
    ]
    Set tShortfall = ##class(OcuRush.Engine.World).Draw(tLots, "PART1", "LOC-A", 15, "2026-12-14", .tTakes)
    Do $$$AssertEquals(tShortfall, 0, "good stock covers the need")
    Do $$$AssertEquals(tTakes.%ToJSON(), "[{""uid"":""edge-in"",""before"":10,""after"":0},{""uid"":""late"",""before"":10,""after"":5}]", "the lot 22 days out is drawn first, the lot 21 days out is left alone")
    Set tShortfall = ##class(OcuRush.Engine.World).Draw(tLots, "PART1", "LOC-A", 100, "2026-12-14", .tAll)
    Set tUids = "", tIter = tAll.%GetIterator()
    While tIter.%GetNext(, .tTake) {
        Set tUids = tUids _ $Select(tUids = "": "", 1: ",") _ tTake.uid
    }
    Do $$$AssertEquals(tShortfall _ "|" _ tUids, "80|" _ ..Uids(##class(OcuRush.Engine.Lots).Good(tLots, "PART1", "2026-12-14", , "LOC-A")), "a need past good stock draws from every lot of the rule's list, in its order, and the shortfall is what is left")
    Do $$$AssertEquals(tUids, "edge-in,late", "and that list is the lot at +22 and the later one")
}

/// The trucks of a window are the shipments whose status is Shipped in any case and whose date of arrival is after the window's
/// start and on or before its end; with no start there is no lower bound. Their lines add up by part and location, and a shipment
/// with no lines adds nothing.
Method TestLandingsTakeTheShippedTrucksOfTheWindow()
{
    Set tShipments = [
        {"status": "Shipped", "estimatedTimeOfArrival": "2026-12-13T09:00:00Z", "destinationLocationId": "LOC-A", "lineItems": [{"productId": "PARTX", "quantityShipped": 5}, {"productId": "PARTY", "quantityShipped": 1}]},
        {"status": "shipped", "estimatedTimeOfArrival": "2026-12-14T23:00:00Z", "destinationLocationId": "LOC-A", "lineItems": [{"productId": "PARTX", "quantityShipped": 3}]},
        {"status": "Shipped", "estimatedTimeOfArrival": "2026-12-14T09:00:00Z", "destinationLocationId": "LOC-B", "lineItems": [{"productId": "PARTX", "quantityShipped": 2}]},
        {"status": "Delivered", "estimatedTimeOfArrival": "2026-12-13T09:00:00Z", "destinationLocationId": "LOC-A", "lineItems": [{"productId": "PARTX", "quantityShipped": 100}]},
        {"status": "Cancelled", "estimatedTimeOfArrival": "2026-12-13T09:00:00Z", "destinationLocationId": "LOC-A", "lineItems": [{"productId": "PARTX", "quantityShipped": 200}]},
        {"status": "Shipped", "estimatedTimeOfArrival": "2026-12-15T09:00:00Z", "destinationLocationId": "LOC-A", "lineItems": [{"productId": "PARTX", "quantityShipped": 400}]},
        {"status": "Shipped", "estimatedTimeOfArrival": "2026-12-11T09:00:00Z", "destinationLocationId": "LOC-A", "lineItems": [{"productId": "PARTX", "quantityShipped": 800}]},
        {"status": "Shipped", "estimatedTimeOfArrival": "2026-12-13T09:00:00Z", "destinationLocationId": "LOC-A"}
    ]
    Set tLanded = ##class(OcuRush.Engine.World).Landings(tShipments, "2026-12-12", "2026-12-14")
    Do $$$AssertEquals(tLanded.%Get("PARTX|LOC-A").quantity, 8, "Shipped in any case lands, and the lines of a part at a location add up")
    Do $$$AssertEquals(tLanded.%Get("PARTX|LOC-B").quantity, 2, "a part lands at each location")
    Do $$$AssertEquals(tLanded.%Get("PARTY|LOC-A").quantity, 1, "each part of a truck lands")
    Do $$$AssertEquals(tLanded.%ToJSON(), "{""PARTX|LOC-A"":{""productId"":""PARTX"",""siteLocationId"":""LOC-A"",""quantity"":8},""PARTY|LOC-A"":{""productId"":""PARTY"",""siteLocationId"":""LOC-A"",""quantity"":1},""PARTX|LOC-B"":{""productId"":""PARTX"",""siteLocationId"":""LOC-B"",""quantity"":2}}", "no other truck lands: not a Delivered or Cancelled one, not one after the window or on its start date, and not a truck with no lines")
    Set tLanded = ##class(OcuRush.Engine.World).Landings(tShipments, "", "2026-12-14")
    Do $$$AssertEquals(tLanded.%Get("PARTX|LOC-A").quantity, 808, "with no start, the trucks dated before the window land too")
}

/// The shelf life of a part is the days from day 0 to the latest expiry among its lots that the game did not insert; a lot
/// of the game never counts, and a part with only such lots has no shelf life.
Method TestTheShelfLifeComesFromTheKitLotsOnly()
{
    Set tLots = [
        (..Lot("kit-1", "PARTX", "LOC-A", 5, "2027-01-05T00:00:00Z")),
        (..Lot("kit-2", "PARTX", "LOC-A", 5, "2027-01-10T00:00:00Z")),
        (..Lot("OCR-1-D1-lot-1", "PARTX", "LOC-A", 5, "2027-03-01T00:00:00Z")),
        (..Lot("OCR-1-D1-lot-2", "PARTY", "LOC-A", 5, "2027-03-01T00:00:00Z"))
    ]
    Set tLife = ##class(OcuRush.Engine.World).ShelfLife(tLots, "2026-12-11")
    Do $$$AssertEquals(tLife.%ToJSON(), "{""PARTX"":30}", "PARTX keeps 30 days, from December 11 to its latest kit expiry, and PARTY has none")
}

/// A day's plan lands one lot per part and location, numbered in part order, expiring after the part's shelf life; a landing of
/// no units makes no lot; a part that lands with no kit lot fails the plan with an error that names it.
Method TestThePlanLandsOneLotPerPartAndLocation()
{
    Set tShipments = [
        {"status": "Shipped", "estimatedTimeOfArrival": "2026-12-14T09:00:00Z", "destinationLocationId": "LOC-A", "lineItems": [{"productId": "PARTX", "quantityShipped": 5}, {"productId": "PARTX", "quantityShipped": 4}, {"productId": "PARTZ", "quantityShipped": 0}]}
    ]
    Set tKit = [(..Lot("kit-1", "PARTX", "LOC-A", 5, "2027-01-10T00:00:00Z")), (..Lot("kit-2", "PARTZ", "LOC-A", 5, "2027-01-10T00:00:00Z"))]
    Set tPlan = ##class(OcuRush.Engine.World).Build(7, 1, "2026-12-14", "2026-12-11", "2026-12-11", tShipments, [], [], tKit)
    Do $$$AssertEquals(tPlan.landed.%ToJSON(), "[{""uid"":""OCR-7-D1-lot-1"",""productId"":""PARTX"",""siteLocationId"":""LOC-A"",""quantity"":9,""expirationDate"":""2027-01-13""}]", "the lines of PARTX make one lot that expires after the 30 days of its shelf life, and the landing of no units makes none")
    Do $$$AssertEquals(tKit.%Size(), 3, "the new lot is added to the stock that packing takes from")
    Set tShipment = tShipments.%Get(0)
    Set tShipment.lineItems = [{"productId": "PARTN", "quantityShipped": 5}]
    Set tFailed = 0
    Try {
        Set tPlan = ##class(OcuRush.Engine.World).Build(7, 1, "2026-12-14", "2026-12-11", "2026-12-11", tShipments, [], [], tKit)
    } Catch ex {
        Set tFailed = 1
        Set tText = $System.Status.GetOneStatusText(ex.AsStatus())
    }
    Do $$$AssertTrue(tFailed, "a part with no kit lot fails the plan")
    Do $$$AssertTrue($Get(tText) [ "PARTN", "the error names the part: " _ $Get(tText))
}


/// A plan's arrivals are the trucks that land in the window, in uid order, each with its supplier. A truck whose estimate falls in the
/// window arrives at that time; on day 1 a truck whose estimate was on or before day 0 arrives on the first covered date at the estimate's
/// time of day; a truck of another status, one past the window and, after day 1, one before the window do not arrive.
Method TestATruckArrivesOnItsEtaOrOnTheFirstDayItCanLand()
{
    Set tShipments = [
        {"uid": "SH-3", "supplierId": "SUP-B", "status": "Shipped", "estimatedTimeOfArrival": "2026-12-14T09:00:00Z", "destinationLocationId": "LOC-A", "lineItems": [{"productId": "PARTX", "quantityShipped": 1}]},
        {"uid": "SH-1", "supplierId": "SUP-A", "status": "Shipped", "estimatedTimeOfArrival": "2026-12-11T17:45:30Z", "destinationLocationId": "LOC-A", "lineItems": [{"productId": "PARTX", "quantityShipped": 1}]},
        {"uid": "SH-2", "supplierId": "SUP-A", "status": "shipped", "estimatedTimeOfArrival": "2026-12-13T21:30:00Z", "destinationLocationId": "LOC-A"},
        {"uid": "SH-4", "supplierId": "SUP-A", "status": "Shipped", "estimatedTimeOfArrival": "2026-12-15T09:00:00Z", "destinationLocationId": "LOC-A", "lineItems": [{"productId": "PARTX", "quantityShipped": 1}]},
        {"uid": "SH-5", "supplierId": "SUP-A", "status": "Delivered", "estimatedTimeOfArrival": "2026-12-13T09:00:00Z", "destinationLocationId": "LOC-A", "lineItems": [{"productId": "PARTX", "quantityShipped": 1}]}
    ]
    Set tKit = [(..Lot("kit-1", "PARTX", "LOC-A", 5, "2027-01-10T00:00:00Z"))]
    Set tPlan = ##class(OcuRush.Engine.World).Build(7, 1, "2026-12-14", "2026-12-11", "2026-12-11", tShipments, [], [], tKit)
    Do $$$AssertEquals(tPlan.arrivals.%ToJSON(), "[{""uid"":""SH-1"",""supplierId"":""SUP-A"",""arrivedAt"":""2026-12-12T17:45:30Z""},{""uid"":""SH-2"",""supplierId"":""SUP-A"",""arrivedAt"":""2026-12-13T21:30:00Z""},{""uid"":""SH-3"",""supplierId"":""SUP-B"",""arrivedAt"":""2026-12-14T09:00:00Z""}]", "day 1: the overdue truck arrives on the first covered date at its time of day, the others at their estimates, in uid order")
    Set tKit = [(..Lot("kit-1", "PARTX", "LOC-A", 5, "2027-01-10T00:00:00Z"))]
    Set tPlan = ##class(OcuRush.Engine.World).Build(7, 2, "2026-12-15", "2026-12-14", "2026-12-11", tShipments, [], [], tKit)
    Do $$$AssertEquals(tPlan.arrivals.%ToJSON(), "[{""uid"":""SH-4"",""supplierId"":""SUP-A"",""arrivedAt"":""2026-12-15T09:00:00Z""}]", "day 2: only the truck of the window arrives, at its estimate")
    Set tPlan = ##class(OcuRush.Engine.World).Build(7, 3, "2026-12-16", "2026-12-15", "2026-12-11", tShipments, [], [], [])
    Do $$$AssertEquals(tPlan.arrivals.%Size(), 0, "day 3: no truck arrives")
}

/// A share as <method>OcuRush.Engine.Suppliers.OnTimeById</method> answers it: <var>name</var>, <var>value</var>, the on-time and the delivered count.
ClassMethod Share(name As %String, value As %Integer, onTime As %Integer, delivered As %Integer) As %DynamicObject
{
    Return {"name": (name), "value": (value), "onTime": (onTime), "delivered": (delivered)}
}

/// A shipment in transit as the data API lists it, with one line of PARTX.
ClassMethod Truck(uid As %String, supplier As %String, eta As %String, updatedEta As %String = "") As %DynamicObject
{
    Set tTruck = {"uid": (uid), "supplierId": (supplier), "status": "Shipped", "estimatedTimeOfArrival": (eta), "destinationLocationId": "LOC-A", "lineItems": [{"productId": "PARTX", "quantityShipped": 1}]}
    If updatedEta '= "" Set tTruck.updatedEta = updatedEta
    Return tTruck
}

/// The slip rule <b>Build</b> takes: the threshold, the days, the named trucks (by uid, comma separated) and the shares by supplier.
ClassMethod Rule(threshold As %Integer, days As %Integer, named As %String, shares As %DynamicObject) As %DynamicObject
{
    Set tTrucks = {}
    For i = 1:1:$Length(named, ",") {
        Do tTrucks.%Set($Piece(named, ",", i), 1)
    }
    Return {"threshold": (threshold), "days": (days), "trucks": (tTrucks), "shares": (shares)}
}

/// A named truck slips when its supplier's value is strictly under the threshold, and only then:
/// <ul><li>under: it is in the plan's slips, in uid order, with the supplier's name, value and counts, its estimate and its new time (the day's date plus
/// the days, at the estimate's time of day), and it is in neither the arrivals nor the lots;</li>
/// <li>at the threshold, above it, not named, a supplier with no share or a share whose value is not a number do not slip, and land when they are due; a truck that is not <b>Shipped</b> neither slips nor lands;</li>
/// <li>an overdue truck on day 1 slips to the date of day 1 plus the days, not to its estimate plus the days;</li>
/// <li>a rule of 2 days moves the date by 2;</li>
/// <li>a truck that already has an <b>updatedEta</b> does not slip again;</li>
/// <li>no rule, or a named truck that is not due, gives no slip, and <b>Due</b> lists only the named, shipped trucks with no <b>updatedEta</b> in the window.</li></ul>
Method TestANamedTruckSlipsOnlyWhenItsSupplierIsUnderTheThreshold()
{
    Set tShares = {"SUP-A": (..Share("Alpha", 60, 3, 5)), "SUP-B": (..Share("Beta", 89, 8, 9)), "SUP-C": (..Share("Gamma", 100, 5, 5))}
    Set tShipments = [
        (..Truck("T-1-UNDER", "SUP-A", "2026-12-15T09:00:00Z")),
        (..Truck("T-2-AT", "SUP-B", "2026-12-15T10:00:00Z")),
        (..Truck("T-3-ABOVE", "SUP-C", "2026-12-15T11:00:00Z")),
        (..Truck("T-4-UNNAMED", "SUP-A", "2026-12-15T12:00:00Z")),
        (..Truck("T-5-NOSHARE", "SUP-D", "2026-12-15T13:00:00Z")),
        (..Truck("T-6-SLIPPED", "SUP-A", "2026-12-14T13:00:00Z", "2026-12-15T14:00:00Z")),
        (..Truck("T-7-UNDER", "SUP-A", "2026-12-15T07:30:00Z")),
        (..Truck("T-8-LATER", "SUP-A", "2026-12-16T09:00:00Z"))
    ]
    Set tNamed = "T-1-UNDER,T-2-AT,T-3-ABOVE,T-5-NOSHARE,T-6-SLIPPED,T-7-UNDER,T-8-LATER"
    Set tDelivered = ..Truck("T-9-DELIVERED", "SUP-A", "2026-12-15T15:00:00Z")
    Set tDelivered.status = "Delivered"
    Do tShipments.%Push(tDelivered)
    Set tNamed = tNamed _ ",T-9-DELIVERED"
    Set tKit = [(..Lot("kit-1", "PARTX", "LOC-A", 5, "2027-01-10T00:00:00Z"))]
    Set tRule = ..Rule(89, 1, tNamed, tShares)
    Set tPlan = ##class(OcuRush.Engine.World).Build(7, 2, "2026-12-15", "2026-12-14", "2026-12-11", tShipments, [], [], tKit, tRule)
    Do $$$AssertEquals(tPlan.slips.%ToJSON(), "[{""uid"":""T-1-UNDER"",""supplierId"":""SUP-A"",""supplier"":""Alpha"",""eta"":""2026-12-15T09:00:00Z"",""updatedEta"":""2026-12-16T09:00:00Z"",""units"":1,""value"":60,""onTime"":3,""delivered"":5},{""uid"":""T-7-UNDER"",""supplierId"":""SUP-A"",""supplier"":""Alpha"",""eta"":""2026-12-15T07:30:00Z"",""updatedEta"":""2026-12-16T07:30:00Z"",""units"":1,""value"":60,""onTime"":3,""delivered"":5}]", "the two named trucks of the supplier under the threshold slip a day, at their estimate's time of day, in uid order")
    Do $$$AssertEquals(..Uids(tPlan.arrivals), "T-2-AT,T-3-ABOVE,T-4-UNNAMED,T-5-NOSHARE,T-6-SLIPPED", "at the threshold, above it, not named, with no share and already slipped (to a time of this day) all land")
    Do $$$AssertEquals(tPlan.landed.%Get(0).quantity, 5, "and only they make the lot: one unit for each of the five")
    Set tPlan = ##class(OcuRush.Engine.World).Build(7, 2, "2026-12-15", "2026-12-14", "2026-12-11", tShipments, [], [], tKit, ..Rule(89, 2, tNamed, tShares))
    Do $$$AssertEquals(tPlan.slips.%Get(0).updatedEta _ "|" _ tPlan.slips.%Get(1).updatedEta, "2026-12-17T09:00:00Z|2026-12-17T07:30:00Z", "a rule of 2 days moves the date by 2")
    Do $$$AssertEquals(##class(OcuRush.Engine.World).Slips(tShipments, "2026-12-14", "2026-12-15", ..Rule(90, 1, tNamed, tShares)).%Size(), 3, "a threshold of 90 puts the supplier at 89 under it")
    Do $$$AssertEquals(##class(OcuRush.Engine.World).Slips(tShipments, "2026-12-14", "2026-12-15", ..Rule(89, 1, tNamed, tShares)).%Size(), 2, "and 89 puts it at the threshold, not under it")
    Set tDue = ##class(OcuRush.Engine.World).Due(tShipments, "2026-12-14", "2026-12-15", ..Rule(89, 1, tNamed, tShares).trucks)
    Do $$$AssertEquals(..Uids(tDue), "T-1-UNDER,T-2-AT,T-3-ABOVE,T-5-NOSHARE,T-7-UNDER", "only the named, shipped trucks with no updated time that are due in the window are due")
    Set tPlan = ##class(OcuRush.Engine.World).Build(7, 2, "2026-12-15", "2026-12-14", "2026-12-11", tShipments, [], [], tKit)
    Do $$$AssertEquals(tPlan.slips.%ToJSON() _ "|" _ tPlan.arrivals.%Size(), "[]|7", "with no rule, no truck slips and every truck of the window lands")
    Set tNone = ##class(OcuRush.Engine.World).Build(7, 2, "2026-12-15", "2026-12-14", "2026-12-11", tShipments, [], [], tKit, ..Rule(89, 1, "T-NOT-HERE", tShares))
    Do $$$AssertEquals(tNone.slips.%Size(), 0, "a rule that names no truck of the window slips none")
    Set tOverdue = [(..Truck("T-OLD", "SUP-A", "2026-12-10T08:00:00Z")), (..Truck("T-SAT", "SUP-A", "2026-12-12T16:00:00Z"))]
    Set tKit = [(..Lot("kit-1", "PARTX", "LOC-A", 5, "2027-01-10T00:00:00Z"))]
    Set tPlan = ##class(OcuRush.Engine.World).Build(7, 1, "2026-12-14", "2026-12-11", "2026-12-11", tOverdue, [], [], tKit, ..Rule(89, 1, "T-OLD,T-SAT", tShares))
    Do $$$AssertEquals(tPlan.slips.%Get(0).updatedEta _ "|" _ tPlan.slips.%Get(1).updatedEta, "2026-12-15T08:00:00Z|2026-12-15T16:00:00Z", "on day 1 an overdue truck and a weekend truck slip to day 1's date plus the days, not to their estimate plus the days")
    Do $$$AssertEquals(tPlan.arrivals.%Size() _ "|" _ tPlan.landed.%Size(), "0|0", "and nothing lands that day")
    Set tBlank = ##class(OcuRush.Engine.World).Build(7, 2, "2026-12-15", "2026-12-14", "2026-12-11", [(..Truck("T-B", "SUP-E", "2026-12-15T09:00:00Z"))], [], [], [(..Lot("kit-1", "PARTX", "LOC-A", 5, "2027-01-10T00:00:00Z"))], ..Rule(89, 1, "T-B", {"SUP-E": (..Share("Epsilon", "", 0, 0))}))
    Do $$$AssertEquals(tBlank.slips.%Size() _ "|" _ tBlank.arrivals.%Size(), "0|1", "a supplier whose share has no value does not slip its truck, and the truck lands")
    Set tWord = ##class(OcuRush.Engine.World).Build(7, 2, "2026-12-15", "2026-12-14", "2026-12-11", [(..Truck("T-W", "SUP-F", "2026-12-15T09:00:00Z"))], [], [], [(..Lot("kit-1", "PARTX", "LOC-A", 5, "2027-01-10T00:00:00Z"))], ..Rule(89, 1, "T-W", {"SUP-F": (..Share("Zeta", "n/a", 0, 0))}))
    Do $$$AssertEquals(tWord.slips.%Size() _ "|" _ tWord.arrivals.%Size(), "0|1", "nor does a supplier whose share's value is not a number, and the truck lands")
}

/// A truck with an <b>updatedEta</b> lands on the game day whose window holds the date of that time, at that time and not at its estimate, and it does not
/// land before; with a rule that would slip its supplier it does not slip again; a truck whose time is after the last day's date stays in transit.
Method TestASlippedTruckLandsOnItsUpdatedEta()
{
    Set tShares = {"SUP-A": (..Share("Alpha", 60, 3, 5))}
    Set tShipments = [(..Truck("T-1", "SUP-A", "2026-12-15T09:00:00Z", "2026-12-16T09:30:00Z")), (..Truck("T-2", "SUP-A", "2026-12-15T11:00:00Z", "2026-12-17T11:00:00Z"))]
    Set tRule = ..Rule(89, 1, "T-1,T-2", tShares)
    Set tKit = [(..Lot("kit-1", "PARTX", "LOC-A", 5, "2027-01-10T00:00:00Z"))]
    Set tPlan = ##class(OcuRush.Engine.World).Build(7, 2, "2026-12-15", "2026-12-14", "2026-12-11", tShipments, [], [], tKit, tRule)
    Do $$$AssertEquals(tPlan.arrivals.%Size() _ "|" _ tPlan.slips.%Size() _ "|" _ tPlan.landed.%Size(), "0|0|0", "day 2: neither truck lands at its estimate, and neither slips again")
    Set tPlan = ##class(OcuRush.Engine.World).Build(7, 3, "2026-12-16", "2026-12-15", "2026-12-11", tShipments, [], [], tKit, tRule)
    Do $$$AssertEquals(tPlan.arrivals.%ToJSON(), "[{""uid"":""T-1"",""supplierId"":""SUP-A"",""arrivedAt"":""2026-12-16T09:30:00Z""}]", "day 3: the first truck lands at its updated time")
    Do $$$AssertEquals(tPlan.slips.%Size(), 0, "and slips no more")
    Do $$$AssertEquals(tPlan.landed.%Size(), 1, "with its lot")
    Set tPlan = ##class(OcuRush.Engine.World).Build(7, 3, "2026-12-16", "2026-12-15", "2026-12-11", tShipments, [], [], tKit)
    Do $$$AssertEquals(tPlan.arrivals.%Size(), 1, "with no rule the first truck lands the same, and the second, dated after the season, stays in transit")
}

}
