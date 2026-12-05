/// Pins the day step's slips (Story 3.1b, DW-8, AD-14) on an installed instance whose active season is <b>fixture-3day</b>: its design names four
/// trucks that may run late and its rules slip a named truck by a day when its supplier's on-time share, read before the day, is under 89. The fixture's days
/// advance in-process and each day's slips, landings, arrivals and figures are checked against the supplier shares read just before the day and the
/// product's own records of the trucks; a reset puts every slipped truck back. Each test starts from a reset game and leaves one.
Class OcuRush.Test.Slip Extends OcuRush.Test.GameCase
{

/// The named truck that Cocoa Ridge keeps on day 1 and slips on day 2.
Parameter SLIPPED = "822ba292-11dc-4e01-a12c-ea9845c23082";

/// The named truck of Prairie Crunch, slipped past the season on day 3.
Parameter PASTSEASON = "deb80f67-33ec-4ed7-ad3d-f3abb1e9ebde";

/// The named trucks that the gate keeps, by the day they are due: Cocoa Ridge's on day 1 and Ribbon &amp; Box's on day 2.
Parameter KEPT = "f4d42743-8302-4e8e-b8ee-ae50ae402518,70a70c59-a128-498b-b322-008e583038dc";

/// The record of the truck <var>uid</var>, "" when it cannot be read.
ClassMethod Truck(uid As %String) As %DynamicObject
{
    Set tSC = ##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", uid, .tRecord)
    Return $Select($$$ISOK(tSC) && $IsObject($Get(tRecord)): tRecord, 1: "")
}

/// The uids of the trucks <var>list</var> (slips or arrivals) holds, in order, comma separated.
ClassMethod Uids(list As %DynamicArray) As %String
{
    Set tText = "", tIter = list.%GetIterator()
    While tIter.%GetNext(, .tItem) {
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tItem.uid
    }
    Return tText
}

/// As the fixture's days 1 to 3 advance, each day's slips are exactly the named trucks due that day whose supplier's value, read before the day, is under 89, each
/// quoting that value: none on day 1 (Cocoa Ridge is at 90 and its truck lands), the first named truck on day 2 (Cocoa Ridge at 87; the Ribbon &amp; Box truck lands),
/// the Prairie Crunch truck on day 3. A slipped truck reads <b>Shipped</b> with its <b>updatedEta</b>, a day after its due day at its estimate's time of day, until
/// it lands: the first on day 3 at that time, with its supplier still under 89, and it slips no more; the second stays in transit with its time after the season.
/// The unnamed trucks of suppliers under 89 land. 89, 7 and 6 trucks land, 21, 14 and 8 stay in transit and the delivered total goes 1756, 1763, 1769; a slipped truck that
/// lands a day late does not raise its supplier's on-time count.
Method TestTheDayStepSlipsTheNamedTrucksOfSuppliersUnderTheThreshold()
{
    Set tNamed = ..#KEPT _ "," _ ..#SLIPPED _ "," _ ..#PASTSEASON
    Set tRequested = {}
    Set tIter = ##class(OcuRush.Test.SupplierOnTime).InTransit().%GetIterator()
    While tIter.%GetNext(, .tTruck) {
        Do tRequested.%Set(tTruck.uid, tTruck.requestedTimeOfArrival)
    }
    Set tSlippedTruck = ..Truck(..#SLIPPED)
    Set tSupplier = tSlippedTruck.supplierId
    Set tWantSlips = $ListBuild("", ..#SLIPPED, ..#PASTSEASON)
    Set tWantLanded = $ListBuild(89, 7, 6), tWantLeft = $ListBuild(21, 14, 8), tWantTotal = $ListBuild(1756, 1763, 1769)
    Set tUnnamedUnder = 0, tKeptSeen = 0
    For tDay = 1:1:3 {
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTimeById(.tShares), "day " _ tDay _ "'s shares are read before the day")
        If '$IsObject($Get(tShares)) Return
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tBefore), "day " _ tDay _ "'s counts are read before the day")
        Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceDouble).Advance(.tSummary), "day " _ tDay _ " advances")
        If '$IsObject($Get(tSummary)) || '$IsObject(tSummary.world) Return
        Set tWorld = tSummary.world
        Do $$$AssertEquals(..Uids(tWorld.slips), $List(tWantSlips, tDay), "day " _ tDay _ " slips exactly the named trucks of suppliers under 89")
        Set tIter = tWorld.slips.%GetIterator()
        While tIter.%GetNext(, .tSlip) {
            Set tShare = tShares.%Get(tSlip.supplierId)
            Do $$$AssertTrue($IsObject(tShare) && (tShare.value = tSlip.value) && (tSlip.value < 89), "the slip of day " _ tDay _ " quotes its supplier's value from before the day, under 89")
            Do $$$AssertEquals(tSlip.updatedEta, $ZDate($ZDateH(tWorld.date, 3) + 1, 3) _ $Extract(tSlip.eta, 11, *), "the slip of day " _ tDay _ " is a day after the day's date, at its estimate's time of day")
        }
        Set tArrivals = ..Uids(tWorld.arrivals)
        Set tSlipUids = ..Uids(tWorld.slips)
        Set tIter = tWorld.arrivals.%GetIterator()
        While tIter.%GetNext(, .tArrival) {
            Set tShare = tShares.%Get(tArrival.supplierId)
            If '$IsObject(tShare) Continue
            If (tNamed '[ tArrival.uid) && (tShare.value < 89) Set tUnnamedUnder = tUnnamedUnder + 1
        }
        Do $$$AssertEquals(+(tSlipUids [ ..#SLIPPED) _ "|" _ +(tArrivals [ ..#SLIPPED), +(tDay = 2) _ "|" _ +(tDay = 3), "the first named truck slips on day 2, lands on day 3 and is no landing on the days it does not")
        If tDay < 3 {
            Set tKept = $Piece(..#KEPT, ",", tDay), tKeptValue = ""
            Set tIter = tWorld.arrivals.%GetIterator()
            While tIter.%GetNext(, .tArrival) {
                If tArrival.uid = tKept Set tKeptValue = tShares.%Get(tArrival.supplierId).value
            }
            Do $$$AssertTrue((tKeptValue '= "") && (tKeptValue >= 89), "day " _ tDay _ ": the named truck of a supplier at or above 89 lands")
            Set tKeptSeen = tKeptSeen + 1
        }
        Do $$$AssertEquals(tWorld.arrivals.%Size(), $List(tWantLanded, tDay), "day " _ tDay _ " lands " _ $List(tWantLanded, tDay) _ " trucks")
        Do $$$AssertEquals(##class(OcuRush.Test.SupplierOnTime).InTransit().%Size(), $List(tWantLeft, tDay), "after day " _ tDay _ " " _ $List(tWantLeft, tDay) _ " trucks are in transit")
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tAfter), "day " _ tDay _ "'s counts are read after the day")
        If '$IsObject($Get(tAfter)) Return
        Do $$$AssertEquals(##class(OcuRush.Test.SupplierOnTime).Delivered(tAfter), $List(tWantTotal, tDay), "the delivered total after day " _ tDay)
        If tDay = 2 {
            Set tRecord = ..Truck(..#SLIPPED)
            Do $$$AssertEquals(tRecord.status _ "|" _ tRecord.%Get("updatedEta"), "Shipped|2026-12-16T09:00:00Z", "after day 2 the product holds the slip of the first named truck")
            Do $$$AssertEquals(tRecord.estimatedTimeOfArrival, "2026-12-15T09:00:00Z", "and keeps its estimate")
        }
        If tDay = 3 {
            Set tRecord = ..Truck(..#SLIPPED)
            Do $$$AssertEquals(tRecord.status _ "|" _ tRecord.actualTimeOfArrival, "Delivered|2026-12-16T09:00:00Z", "on day 3 the first named truck is delivered at its updated time")
            Do $$$AssertTrue(tShares.%Get(tSupplier).value < 89, "although its supplier is still under 89")
            Do $$$AssertTrue(tArrivals [ ..#SLIPPED, "and it is among the arrivals")
            Set tIter = tWorld.arrivals.%GetIterator()
            While tIter.%GetNext(, .tArrival) {
                If tArrival.uid = ..#SLIPPED Do $$$AssertEquals(tArrival.arrivedAt, "2026-12-16T09:00:00Z", "with its updated time as its arrival")
            }
            Set tDelta = tAfter.%Get(tShares.%Get(tSupplier).name).delivered - tBefore.%Get(tShares.%Get(tSupplier).name).delivered
            Set tOnDelta = tAfter.%Get(tShares.%Get(tSupplier).name).onTime - tBefore.%Get(tShares.%Get(tSupplier).name).onTime
            Set tOnTime = 0, tCount = 0
            Set tIter = tWorld.arrivals.%GetIterator()
            While tIter.%GetNext(, .tArrival) {
                If tArrival.supplierId '= tSupplier Continue
                Set tCount = tCount + 1
                If ##class(OcuRush.Test.SupplierOnTime).Seconds(tArrival.arrivedAt) <= (##class(OcuRush.Test.SupplierOnTime).Seconds(tRequested.%Get(tArrival.uid)) + ##class(OcuRush.Test.SupplierOnTime).#ONTIMESECONDS) Set tOnTime = tOnTime + 1
            }
            Do $$$AssertEquals(tDelta, tCount, "the supplier's delivered count rises by its trucks landed on day 3")
            Do $$$AssertEquals(tOnDelta, tOnTime, "and its on-time count by those that landed within 8 hours of the requested time")
            Do $$$AssertTrue(##class(OcuRush.Test.SupplierOnTime).Seconds("2026-12-16T09:00:00Z") > (##class(OcuRush.Test.SupplierOnTime).Seconds(tRequested.%Get(..#SLIPPED)) + ##class(OcuRush.Test.SupplierOnTime).#ONTIMESECONDS), "the slipped truck arrived more than 8 hours after the requested time, so it is not one of those")
            Set tLast = ..Truck(..#PASTSEASON)
            Do $$$AssertEquals(tLast.status _ "|" _ tLast.%Get("updatedEta"), "Shipped|2026-12-17T09:00:00Z", "the second named truck is still in transit with its time after the season")
        }
    }
    Do $$$AssertTrue(tUnnamedUnder > 0, "unnamed trucks of suppliers under 89 landed")
    Do $$$AssertEquals(tKeptSeen, 2, "both kept trucks were checked")
}

/// After the three days, a reset puts every truck back: 110 trucks are in transit, none lists an <b>updatedEta</b>, and the fingerprint equals the start.
Method TestAResetPutsTheSlippedTrucksBack()
{
    Set tStart = ##class(OcuRush.Engine.Snapshot).Starting()
    For tDay = 1:1:3 {
        Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceDouble).Advance(.tSummary), "day " _ tDay _ " advances")
    }
    Do $$$AssertEquals(..Truck(..#PASTSEASON).%Get("updatedEta"), "2026-12-17T09:00:00Z", "a truck is slipped before the reset")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the game is reset")
    Set tInTransit = ##class(OcuRush.Test.SupplierOnTime).InTransit()
    Set tListed = 0
    Set tIter = tInTransit.%GetIterator()
    While tIter.%GetNext(, .tTruck) {
        If tTruck.%Get("updatedEta") '= "" Set tListed = tListed + 1
    }
    Do $$$AssertEquals(tInTransit.%Size() _ "|" _ tListed, "110|0", "110 trucks are in transit and none lists an updated arrival time")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tNow), "the fingerprint is read")
    Do $$$AssertEquals(tNow.%ToJSON(), tStart.%ToJSON(), "the fingerprint equals the start")
}

}
