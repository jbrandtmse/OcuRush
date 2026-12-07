/// Pins the day step's slips (Story 3.1b, DW-8, AD-14) on an installed instance whose active season is <b>fixture-3day</b>: its design names four
/// trucks that may run late and its rules slip a named truck by a day when its supplier's on-time share, read before the day, is under 89. The fixture's days
/// advance in-process and each day's slips, landings, arrivals and figures are checked against the supplier shares read just before the day and the
/// product's own records of the trucks; a reset puts every slipped truck back; a failed KPI read fails the day, a named truck overdue at day 0 slips on day 1, and a season with no slip rule lands the trucks as before the story. Each test starts from a reset game and leaves one, with the KPI's stored definition as the list gives it.
Class OcuRush.Test.Slip Extends OcuRush.Test.GameCase
{

/// The named truck of Cocoa Ridge due on day 2, which slips that day (its supplier is under 89 after day 1's landings) and lands on day 3.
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
/// quoting that value: none on day 1 (Cocoa Ridge is at 90 and its truck lands), the Cocoa Ridge truck due on day 2 (Cocoa Ridge at 87; the Ribbon &amp; Box truck lands),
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
        Do $$$AssertEquals(+(tSlipUids [ ..#SLIPPED) _ "|" _ +(tArrivals [ ..#SLIPPED), +(tDay = 2) _ "|" _ +(tDay = 3), "the Cocoa Ridge truck slips on day 2, lands on day 3 and is no landing on the days it does not")
        If tDay < 3 {
            Set tKept = $Piece(..#KEPT, ",", tDay), tKeptValue = ""
            Set tIter = tWorld.arrivals.%GetIterator()
            While tIter.%GetNext(, .tArrival) {
                If tArrival.uid = tKept Set tKeptValue = tShares.%Get(tArrival.supplierId).value
            }
            Do $$$AssertTrue((tKeptValue '= "") && (tKeptValue >= 89), "day " _ tDay _ ": the named truck of a supplier at or above 89 lands")
            If tKeptValue '= "" Set tKeptSeen = tKeptSeen + 1
        }
        Do $$$AssertEquals(tWorld.arrivals.%Size(), $List(tWantLanded, tDay), "day " _ tDay _ " lands " _ $List(tWantLanded, tDay) _ " trucks")
        Do $$$AssertEquals(##class(OcuRush.Test.SupplierOnTime).InTransit().%Size(), $List(tWantLeft, tDay), "after day " _ tDay _ " " _ $List(tWantLeft, tDay) _ " trucks are in transit")
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tAfter), "day " _ tDay _ "'s counts are read after the day")
        If '$IsObject($Get(tAfter)) Return
        Do $$$AssertEquals(##class(OcuRush.Test.SupplierOnTime).Delivered(tAfter), $List(tWantTotal, tDay), "the delivered total after day " _ tDay)
        If tDay = 2 {
            Set tRecord = ..Truck(..#SLIPPED)
            Do $$$AssertEquals(tRecord.status _ "|" _ tRecord.%Get("updatedEta"), "Shipped|2026-12-16T09:00:00Z", "after day 2 the product holds the slip of the Cocoa Ridge truck")
            Do $$$AssertEquals(tRecord.estimatedTimeOfArrival, "2026-12-15T09:00:00Z", "and keeps its estimate")
        }
        If tDay = 3 {
            Set tRecord = ..Truck(..#SLIPPED)
            Do $$$AssertEquals(tRecord.status _ "|" _ tRecord.actualTimeOfArrival, "Delivered|2026-12-16T09:00:00Z", "on day 3 the Cocoa Ridge truck is delivered at its updated time")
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
            Do $$$AssertEquals(tLast.status _ "|" _ tLast.%Get("updatedEta"), "Shipped|2026-12-17T09:00:00Z", "the Prairie Crunch truck is still in transit with its time after the season")
        }
    }
    Do $$$AssertTrue(tUnnamedUnder > 0, "unnamed trucks of suppliers under 89 landed")
    Do $$$AssertEquals(tKeptSeen, 2, "both kept trucks were checked")
}

/// Puts the stored KPI definition back, also after a failed test, then the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    Return $$$ADDSC(##class(OcuRush.Test.SupplierOnTime).PutTheKpiBack(), ##super(testname))
}

/// The reads <method>OcuRush.Test.ScratchCase.ReadsSince</method> expects of the plan of day 1 in run <var>run</var>: the shipments in transit, then, when
/// <var>kpi</var> is 1, the task-1 KPI and the suppliers, then the demand plan, the bill of materials and the stock.
ClassMethod DayOneReads(run As %Integer, kpi As %Boolean) As %String
{
    Set tWant = ""
    Set tApis = $ListBuild("supplyshipments") _ $Select(kpi: $ListBuild(##class(OcuRush.Install.KpiDefinitions).ForTask(##class(OcuRush.Engine.Suppliers).#TASK).name, "suppliers"), 1: "") _ $ListBuild("demandplans", "billofmaterials", "productinventories")
    Set tPointer = 0
    While $ListNext(tApis, tPointer, tApi) {
        Set tWant = tWant _ "GET " _ tApi _ "|" _ run _ "|1,"
    }
    Return tWant
}

/// The number of trucks in transit that list an <b>updatedEta</b>.
ClassMethod Slipped() As %Integer
{
    Set tListed = 0
    Set tIter = ##class(OcuRush.Test.SupplierOnTime).InTransit().%GetIterator()
    While tIter.%GetNext(, .tTruck) {
        If tTruck.%Get("updatedEta") '= "" Set tListed = tListed + 1
    }
    Return tListed
}

/// A failed read of the task-1 KPI fails the day (Matrix: "KPI read fails"): with a named truck due and a stored definition whose base matches no shipment (a
/// zero denominator, which the product refuses), <b>Plan</b> of day 1 returns an error and no plan, and the advance returns an error with no day, no world and
/// no event; the game is still on day 0, ready, with 110 trucks in transit, none slipped. With the definition put back the fingerprint (which reads the KPI) equals the start and the same plan is made.
Method TestAFailedKpiReadFailsTheDayAndWritesNothing()
{
    Set tStart = ##class(OcuRush.Engine.Snapshot).Starting()
    Set tWant = ##class(OcuRush.Install.KpiDefinitions).ForTask(##class(OcuRush.Engine.Suppliers).#TASK)
    Set tEmpty = {}.%FromJSON(tWant.%ToJSON())
    Do tEmpty.deepseeKpiSpec.baseConditions.%Set(0, "[actualTimeOfArrival].[H1].[value].&[NoSuchValue]")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).EnsureKpiDefinition(tEmpty, .tChange), "the stored base matches no shipment")
    Set tPlan = "unset", tStock = "unset"
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.World).Plan(1, .tPlan, .tStock), "the plan of day 1 is an error when the KPI read fails")
    Do $$$AssertEquals(tPlan _ "|" _ tStock, "|", "and no plan and no stock come back")
    Set tSummary = ""
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.AdvanceDouble).Advance(.tSummary), "the advance is an error")
    Do $$$AssertEquals($Select($IsObject(tSummary): tSummary.day _ "|" _ tSummary.date _ "|" _ tSummary.world _ "|" _ tSummary.events.%Size(), 1: "none"), "|||0", "and it names no day, no date, no world and no event")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Status, "0|ready", "the game is still on day 0, ready")
    Do $$$AssertEquals(##class(OcuRush.Test.SupplierOnTime).InTransit().%Size() _ "|" _ ..Slipped(), "110|0", "110 trucks are in transit and none is slipped")
    Do $$$AssertStatusOK(##class(OcuRush.Test.SupplierOnTime).PutTheKpiBack(), "the definition is put back")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tNow), "the fingerprint is read")
    Do $$$AssertEquals(tNow.%ToJSON(), tStart.%ToJSON(), "the fingerprint equals the start")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.World).Plan(1, .tPlan), "the plan of day 1 is made again")
    Do $$$AssertEquals($Select($IsObject(tPlan): tPlan.slips.%Size() _ "|" _ tPlan.arrivals.%Size(), 1: "none"), "0|89", "it slips none and lands 89 trucks")
}

/// A season with no slip rule and no late trucks behaves as before the story (Matrix: "No slip rule"): the active season's copy has both removed, the plan of
/// day 1 reads its four tables and neither the KPI nor the suppliers, and the three days land 89, 8 and 6 trucks, leave 21, 13 and 7 in transit and bring the
/// delivered total to 1756, 1764 and 1770 (Story 3.1's figures), with no slip and no truck holding an <b>updatedEta</b>. The base class puts the season record back.
Method TestASeasonWithNoSlipRuleLandsEveryTruckAsBefore()
{
    Set tSeason = {}.%FromJSON(^OcuRush.Season("season"))
    If '$$$AssertTrue($IsObject(tSeason.rules.%Get("slip")) && $IsObject(tSeason.design.%Get("lateTrucks")), "the active season has a slip rule and late trucks") Return
    Do $$$AssertEquals(tSeason.design.lateTrucks.%Size(), 4, "four of them")
    Do tSeason.rules.%Remove("slip")
    Do tSeason.design.%Remove("lateTrucks")
    Set ^OcuRush.Season("season") = tSeason.%ToJSON()
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tCopy), "the season with neither is read")
    Do $$$AssertEquals($IsObject(tCopy.rules.slip) _ "|" _ tCopy.design.lateTrucks.Count(), "0|0", "it has no slip rule and no late truck")
    Do ..MarkCallLog()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.World).Plan(1, .tPlan), "day 1 is planned")
    Do $$$AssertEquals(..ReadsSince(), ..DayOneReads(##class(OcuRush.Engine.Reset).Run(), 0), "the plan reads its four tables and neither the KPI nor the suppliers")
    Do $$$AssertEquals($Select($IsObject($Get(tPlan)): tPlan.slips.%Size() _ "|" _ tPlan.arrivals.%Size(), 1: "none"), "0|89", "it slips none and lands 89 trucks")
    Set tWantLanded = $ListBuild(89, 8, 6), tWantLeft = $ListBuild(21, 13, 7), tWantTotal = $ListBuild(1756, 1764, 1770)
    For tDay = 1:1:3 {
        Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceDouble).Advance(.tSummary), "day " _ tDay _ " advances")
        If '$IsObject($Get(tSummary)) || '$IsObject(tSummary.world) Return
        Do $$$AssertEquals(tSummary.world.slips.%Size() _ "|" _ tSummary.world.arrivals.%Size(), "0|" _ $List(tWantLanded, tDay), "day " _ tDay _ " slips none and lands " _ $List(tWantLanded, tDay) _ " trucks")
        Do $$$AssertEquals(##class(OcuRush.Test.SupplierOnTime).InTransit().%Size() _ "|" _ ..Slipped(), $List(tWantLeft, tDay) _ "|0", "after day " _ tDay _ " " _ $List(tWantLeft, tDay) _ " trucks are in transit and none is slipped")
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tAfter), "day " _ tDay _ "'s counts are read")
        If '$IsObject($Get(tAfter)) Return
        Do $$$AssertEquals(##class(OcuRush.Test.SupplierOnTime).Delivered(tAfter), $List(tWantTotal, tDay), "the delivered total after day " _ tDay)
    }
}

/// A named truck already overdue at day 0 slips on day 1 through <b>Plan</b> (Matrix: "Overdue named truck"): the active season's copy names only the truck in
/// transit with the lowest uid among those whose estimate is dated on or before day 0 and whose supplier's share is under the threshold. The plan of day 1 reads
/// the KPI and the suppliers, slips that truck to the date of day 1 plus the rule's days at its estimate's time of day, not to its estimate plus the days, and does
/// not land it. The base class puts the season record back.
Method TestAnOverdueNamedTruckSlipsOnDayOne()
{
    Set tSeason = {}.%FromJSON(^OcuRush.Season("season"))
    If '$$$AssertTrue($IsObject(tSeason.rules.%Get("slip")), "the active season has a slip rule") Return
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTimeById(.tShares), "the shares are read")
    If '$IsObject($Get(tShares)) Return
    Set tTruck = ""
    Set tIter = ##class(OcuRush.Test.SupplierOnTime).InTransit().%GetIterator()
    While tIter.%GetNext(, .tOne) {
        Set tShare = tShares.%Get(tOne.supplierId)
        If ($Extract(tOne.estimatedTimeOfArrival, 1, 10) ] tSeason.dayZero) || '$IsObject(tShare) || '(tShare.value < tSeason.rules.slip.threshold) Continue
        If '$IsObject(tTruck) || (tTruck.uid ] tOne.uid) Set tTruck = tOne
    }
    If '$$$AssertTrue($IsObject(tTruck), "a truck overdue at day 0, of a supplier under the threshold, is in transit") Return
    Set tSeason.design.lateTrucks = [{"shipment": (tTruck.uid)}]
    Set ^OcuRush.Season("season") = tSeason.%ToJSON()
    Do ..MarkCallLog()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.World).Plan(1, .tPlan), "day 1 is planned")
    Do $$$AssertEquals(..ReadsSince(), ..DayOneReads(##class(OcuRush.Engine.Reset).Run(), 1), "the plan reads the KPI and the suppliers for the overdue named truck")
    If '$IsObject($Get(tPlan)) Return
    Do $$$AssertEquals(..Uids(tPlan.slips), tTruck.uid, "it slips the overdue named truck")
    If tPlan.slips.%Size() Do $$$AssertEquals(tPlan.slips.%Get(0).updatedEta, $ZDate($ZDateH(tPlan.date, 3) + tSeason.rules.slip.days, 3) _ $Extract(tTruck.estimatedTimeOfArrival, 11, *), "to the date of day 1 plus the rule's days, at its estimate's time of day")
    Do $$$AssertNotTrue(..Uids(tPlan.arrivals) [ tTruck.uid, "and does not land it")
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
    Do $$$AssertEquals(##class(OcuRush.Test.SupplierOnTime).InTransit().%Size() _ "|" _ ..Slipped(), "110|0", "110 trucks are in transit and none lists an updated arrival time")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tNow), "the fingerprint is read")
    Do $$$AssertEquals(tNow.%ToJSON(), tStart.%ToJSON(), "the fingerprint equals the start")
}

}
