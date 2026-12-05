/// Pins two rules of the day's plan (<method>OcuRush.Engine.World.Build</method>, DW-1 and DW-9) that the real kit cannot show:
/// the kit has one location, so the numbering of a day's lots in part and then location order, and the fields of a plan's packing
/// entry when good stock falls short of the need (the kit never falls short), are pinned here on values the test builds. It reads
/// only those values, so it runs anywhere the classes are compiled.
Class OcuRush.Test.WorldPlan Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// A lot as the data API lists it (<method>OcuRush.Test.WorldRule.Lot</method>).
ClassMethod Lot(uid As %String, item As %String, location As %String, quantity As %Integer, expires As %String) As %DynamicObject
{
    Return ##class(OcuRush.Test.WorldRule).Lot(uid, item, location, quantity, expires)
}

/// The lots of <var>landed</var> as text, one entry per lot, uid first, in plan order.
ClassMethod Landed(landed As %DynamicArray) As %String
{
    Set tText = ""
    Set tIter = landed.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tLot.uid _ "=" _ tLot.productId _ "@" _ tLot.siteLocationId _ ":" _ tLot.quantity
    }
    Return tText
}

/// A day's lots are numbered from 1 in part order and, within a part, location order, whatever order the trucks list their lines
/// in, and the numbering starts again on the next day.
Method TestLotsAreNumberedInPartThenLocationOrder()
{
    Set tShipments = [
        {"status": "Shipped", "estimatedTimeOfArrival": "2026-12-14T09:00:00Z", "destinationLocationId": "LOC-B", "lineItems": [{"productId": "PARTY", "quantityShipped": 7}, {"productId": "PARTX", "quantityShipped": 3}]},
        {"status": "Shipped", "estimatedTimeOfArrival": "2026-12-14T09:00:00Z", "destinationLocationId": "LOC-A", "lineItems": [{"productId": "PARTY", "quantityShipped": 2}, {"productId": "PARTX", "quantityShipped": 4}]},
        {"status": "Shipped", "estimatedTimeOfArrival": "2026-12-15T09:00:00Z", "destinationLocationId": "LOC-B", "lineItems": [{"productId": "PARTY", "quantityShipped": 6}, {"productId": "PARTX", "quantityShipped": 5}]}
    ]
    Set tKit = [(..Lot("kit-1", "PARTX", "LOC-A", 5, "2027-01-10T00:00:00Z")), (..Lot("kit-2", "PARTY", "LOC-A", 5, "2027-01-10T00:00:00Z"))]
    Set tPlan = ##class(OcuRush.Engine.World).Build(7, 1, "2026-12-14", "2026-12-11", "2026-12-11", tShipments, [], [], tKit)
    Do $$$AssertEquals(..Landed(tPlan.landed), "OCR-7-D1-lot-1=PARTX@LOC-A:4,OCR-7-D1-lot-2=PARTX@LOC-B:3,OCR-7-D1-lot-3=PARTY@LOC-A:2,OCR-7-D1-lot-4=PARTY@LOC-B:7", "day 1 numbers its four lots by part and then location")
    Set tKit = [(..Lot("kit-1", "PARTX", "LOC-A", 5, "2027-01-10T00:00:00Z")), (..Lot("kit-2", "PARTY", "LOC-A", 5, "2027-01-10T00:00:00Z"))]
    Set tPlan = ##class(OcuRush.Engine.World).Build(7, 2, "2026-12-15", "2026-12-14", "2026-12-11", tShipments, [], [], tKit)
    Do $$$AssertEquals(..Landed(tPlan.landed), "OCR-7-D2-lot-1=PARTX@LOC-B:5,OCR-7-D2-lot-2=PARTY@LOC-B:6", "day 2 numbers from 1 again")
}

/// When good stock falls short of the need, the plan's packing entry reports the need, the units packed and the shortfall, and takes only
/// from the good lot: a part with no stock at all packs nothing, and neither a short-dated nor an expired lot is taken from.
Method TestThePlanReportsAShortfall()
{
    Set tBom = [
        {"productId": "PROD1", "itemId": "PARTX", "isAlternate": 0, "quantity": 1},
        {"productId": "PROD2", "itemId": "PARTW", "isAlternate": 0, "quantity": 1}
    ]
    Set tDemand = [
        {"locationId": "LOC-A", "productId": "PROD1", "startDate": "2026-12-10T09:00:00Z", "timeFrameDays": 7, "quantity": 70},
        {"locationId": "LOC-A", "productId": "PROD2", "startDate": "2026-12-10T09:00:00Z", "timeFrameDays": 7, "quantity": 35}
    ]
    Set tStock = [
        (..Lot("kit-good", "PARTX", "LOC-A", 4, "2027-02-01T09:00:00Z")),
        (..Lot("kit-short", "PARTX", "LOC-A", 99, "2026-12-30T09:00:00Z")),
        (..Lot("kit-expired", "PARTX", "LOC-A", 99, "2026-12-01T09:00:00Z"))
    ]
    Set tPlan = ##class(OcuRush.Engine.World).Build(7, 1, "2026-12-14", "2026-12-13", "2026-12-11", [], tDemand, tBom, tStock)
    Do $$$AssertEquals(tPlan.landed.%Size(), 0, "no truck lands")
    Do $$$AssertEquals(tPlan.packing.%ToJSON(), "[{""productId"":""PARTW"",""siteLocationId"":""LOC-A"",""need"":5,""packed"":0,""shortfall"":5,""takes"":[]},{""productId"":""PARTX"",""siteLocationId"":""LOC-A"",""need"":10,""packed"":4,""shortfall"":6,""takes"":[{""uid"":""kit-good"",""before"":4,""after"":0}]}]", "the entries report the need, what was packed and the shortfall, and take only the good lot")
}

}
