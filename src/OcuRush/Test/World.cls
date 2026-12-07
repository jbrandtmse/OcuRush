/// Pins the day's world step (<class>OcuRush.Engine.World</class>, DW-1 and DW-9) on an installed instance whose active season
/// is <b>fixture-3day</b> and whose starting snapshot matches it: the first day lands every truck due by Monday, December 14,
/// and the next two land only their own date; the day's need is packed from the oldest good lots, and no lot that expires within
/// 21 days of the game date changes; the same days give the same writes in two games; a reset after three days restores the
/// starting fingerprint within a second; the plan is made before the world lock and applied under it; a lot that changed since
/// the plan, a plan of another run and a write that fails part-way each fail the step and leave the lots as they were; the in-transit
/// shipments are read in one page; and from the class dictionary, the gateway's world writes are the two lot writes of the step, the landing and the slip of a truck, the event write of the advance and the ledger line write of a carried-out choice, and nothing the step runs under
/// the lock calls the product. Each test starts from a reset game, takes the world lock only inside one helper call that
/// releases it on every path, and leaves a game at day 0. It writes lots and resets, so it runs only on a throwaway stack.
Class OcuRush.Test.World Extends OcuRush.Test.GameCase
{

/// The class under test.
Parameter STEP = "OcuRush.Engine.World";

/// Releases any world lock this process still holds, then the base class resets the game.
Method OnAfterOneTest(testname As %String) As %Status
{
    For i = 1:1:10 {
        If $Get(^$LOCK("^OcuRush.Lock(""world"")", "OWNER")) '= $Job Quit
        Lock -^OcuRush.Lock("world")
    }
    Return ##super(testname)
}

/// Applies <var>plan</var> through the class <var>class</var> while this process holds the world lock, and releases the lock
/// on every path. Returns the status of <b>Apply</b>.
ClassMethod ApplyUnderLock(plan As %DynamicObject, class As %String = {..#STEP}) As %Status
{
    Lock +^OcuRush.Lock("world"):10
    If '$Test Return $$$ERROR($$$GeneralError, "The test could not take the world lock.")
    Set tSC = $$$OK
    Try {
        Set tSC = $ClassMethod(class, "Apply", plan)
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Lock -^OcuRush.Lock("world")
    Return tSC
}

/// Plans <var>day</var> while this process holds the world lock, and releases the lock on every path. Returns the status of
/// <b>Plan</b>.
Method PlanUnderLock(day As %Integer, Output plan As %DynamicObject) As %Status
{
    Lock +^OcuRush.Lock("world"):10
    If '$Test Return $$$ERROR($$$GeneralError, "The test could not take the world lock.")
    Set tSC = $$$OK
    Try {
        Set tSC = $ClassMethod(..#STEP, "Plan", day, .plan)
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Lock -^OcuRush.Lock("world")
    Return tSC
}

/// Plans <var>day</var> with no lock held, then applies the plan under the lock. Returns the first error status, else OK.
ClassMethod Step(day As %Integer, Output plan As %DynamicObject) As %Status
{
    Set tSC = $ClassMethod(..#STEP, "Plan", day, .plan)
    If $$$ISERR(tSC) Return tSC
    Return ..ApplyUnderLock(plan)
}

/// The product's lots as the data API lists them now, as a dynamic array.
ClassMethod Stock() As %DynamicArray
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords(..#LOTAPI, .tRows))
    Return tRows
}

/// The sum of <var>column</var> over <var>rows</var> (a dynamic array of objects).
ClassMethod Sum(rows As %DynamicArray, column As %String) As %Integer
{
    Set tSum = 0
    Set tIter = rows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tSum = tSum + tRow.%Get(column)
    }
    Return tSum
}

/// The lots of <var>rows</var> as a dynamic object from each uid to its record.
ClassMethod ByUid(rows As %DynamicArray) As %DynamicObject
{
    Set tByUid = {}
    Set tIter = rows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Do tByUid.%Set(tRow.uid, tRow)
    }
    Return tByUid
}

/// The rows of <var>rows</var> whose uid starts <var>prefix</var>, as a dynamic array.
ClassMethod WithPrefix(rows As %DynamicArray, prefix As %String) As %DynamicArray
{
    Set tFound = []
    Set tIter = rows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        If $Extract(tRow.uid, 1, $Length(prefix)) = prefix Do tFound.%Push(tRow)
    }
    Return tFound
}

/// The date (first ten characters) of <var>text</var>.
ClassMethod DateOf(text As %String) As %String
{
    Return $Extract(text, 1, 10)
}

/// The sum of <var>column</var> over the <b>packing</b> entries of <var>plan</var>.
ClassMethod PackingSum(plan As %DynamicObject, column As %String) As %Integer
{
    Return ..Sum(plan.packing, column)
}

/// Steps days 1 to 3 and asserts that each one worked, synchronizing the cubes after each day as the advance's phase 2 does, so that the
/// on-time shares the next plan reads (which decide its slips) do not depend on when the product's own once-a-minute synchronization runs.
/// Returns the plans, as a dynamic array.
Method ThreeDays() As %DynamicArray
{
    Set tPlans = []
    For tDay = 1:1:3 {
        Do $$$AssertStatusOK(..Step(tDay, .tPlan), "day " _ tDay _ " is planned and applied")
        If $IsObject(tPlan) Do tPlans.%Push(tPlan)
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes(), "the cubes are synchronized after day " _ tDay)
    }
    Return tPlans
}

/// The shipments in transit as the data API lists them (the <b>Shipped</b> filter), a dynamic array.
ClassMethod InTransit() As %DynamicArray
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("supplyshipments", .tRows, 1000, , {"status": "Shipped"}))
    Return tRows
}

/// The trucks in transit as text: for each, its uid, status, estimate and whether the record holds an <b>actualTimeOfArrival</b> and an <b>updatedEta</b>
/// (the record's own update time is left out: the product stamps it on every write).
ClassMethod TransitText() As %String
{
    Set tText = "", tIter = ..InTransit().%GetIterator()
    While tIter.%GetNext(, .tTruck) {
        Set tText = tText _ tTruck.uid _ "|" _ tTruck.status _ "|" _ tTruck.estimatedTimeOfArrival _ "|" _ tTruck.%IsDefined("actualTimeOfArrival") _ "|" _ tTruck.%IsDefined("updatedEta") _ $Char(10)
    }
    Return tText
}

/// The lots of the product as text, one line per lot sorted by uid, with <b>OCR-&lt;run&gt;-</b> taken out of every uid.
ClassMethod LotText(run As %Integer) As %String
{
    Kill tLines
    Set tIter = ..Stock().%GetIterator()
    While tIter.%GetNext(, .tLot) {
        Set tUid = $Replace(tLot.uid, "OCR-" _ run _ "-", "OCR-")
        Set tLines(tUid) = tUid _ "|" _ tLot.productId _ "|" _ tLot.siteLocationId _ "|" _ tLot.quantity _ "|" _ tLot.expirationDate _ "|" _ tLot.storageDate
    }
    Set tText = "", tUid = ""
    For {
        Set tUid = $Order(tLines(tUid), 1, tLine)
        Quit:tUid=""
        Set tText = tText _ tLine _ $Char(10)
    }
    Return tText
}

/// The plan <var>plan</var> as text without its run, with <b>OCR-&lt;run&gt;-</b> taken out of every uid.
ClassMethod PlanText(plan As %DynamicObject) As %String
{
    Set tCopy = {}.%FromJSON(plan.%ToJSON())
    Set tRun = tCopy.run
    Do tCopy.%Remove("run")
    Return $Replace(tCopy.%ToJSON(), "OCR-" _ tRun _ "-", "OCR-")
}

/// Day 1 lands every truck whose date is on or before Monday, December 14 (the weekend and the trucks overdue at day 0), as
/// one lot per part with the part's shelf life: 16 lots with 38,804 units, of which 27,517 were due before December 12, 4,659
/// on December 12, 4,125 on December 13 and 2,503 on December 14. Days 2 and 3 land only their own date's trucks, less the named trucks that slip and plus
/// the one that lands on its updated time: the cubes are synchronized after each day, as the advance's phase 2 does, so the shares each plan reads are the
/// previous day's whatever the product's minute synchronization does; day 2 slips Cocoa Ridge's truck (87 after day 1) and lands 9 lots, day 3 lands it and
/// slips Prairie Crunch's, landing 7 lots. The plan of day 1 also reads the on-time KPI and the suppliers, because a named truck is due.
Method TestDayOneLandsEveryTruckDueByMonday()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("supplyshipments", .tShipments, 1000, , {"status": "Shipped"}), "the shipments in transit are read")
    For tWindow = $ListBuild("", "2026-12-11", 27517), $ListBuild("2026-12-11", "2026-12-12", 4659), $ListBuild("2026-12-12", "2026-12-13", 4125), $ListBuild("2026-12-13", "2026-12-14", 2503) {
        Set tLanded = ##class(OcuRush.Engine.World).Landings(tShipments, $List(tWindow, 1), $List(tWindow, 2))
        Set tUnits = 0
        Set tIter = tLanded.%GetIterator()
        While tIter.%GetNext(.tKey, .tLand) {
            Set tUnits = tUnits + tLand.quantity
        }
        Do $$$AssertEquals(tUnits, $List(tWindow, 3), "the trucks due after '" _ $List(tWindow, 1) _ "' through " _ $List(tWindow, 2) _ " hold " _ $List(tWindow, 3) _ " units")
    }
    Do ..MarkCallLog()
    Do $$$AssertStatusOK($ClassMethod(..#STEP, "Plan", 1, .tPlan), "day 1 is planned")
    Do $$$AssertEquals(..ReadsSince(), ##class(OcuRush.Test.Slip).DayOneReads(tRun, 1), "the plan reads its four tables, and the on-time KPI and the suppliers for the named truck due on day 1, with the run and the day as context")
    Do $$$AssertEquals(tPlan.covers.%ToJSON(), "[""2026-12-12"",""2026-12-13"",""2026-12-14""]", "day 1 covers Saturday, Sunday and Monday")
    Do $$$AssertEquals(tPlan.run _ "|" _ tPlan.day _ "|" _ tPlan.date, tRun _ "|1|2026-12-14", "the plan names its run, day and date")
    Do $$$AssertEquals(tPlan.landed.%Size() _ "|" _ ..Sum(tPlan.landed, "quantity"), "16|38804", "the plan lands 16 lots with 38,804 units")
    Set tLife = ##class(OcuRush.Engine.World).ShelfLife(..Stock(), "2026-12-11")
    Do ..AssertShelfLives(tPlan, tLife)
    Do ..MarkCallLog()
    Do $$$AssertStatusOK(..ApplyUnderLock(tPlan), "day 1 is applied")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "applying sent nothing to the product")
    Do $$$AssertEquals(tPlan.arrivals.%Size(), 89, "the plan lands 89 trucks")
    Do $$$AssertEquals(..InTransit().%Size(), 21, "21 trucks are still in transit after the apply")
    Set tRows = ..Stock()
    Set tNew = ..WithPrefix(tRows, "OCR-" _ tRun _ "-D1-lot-")
    Kill tPacked
    Set tTaken = 0
    Set tIter = tPlan.packing.%GetIterator()
    While tIter.%GetNext(, .tPack) {
        Set tTakes = tPack.takes.%GetIterator()
        While tTakes.%GetNext(, .tTake) {
            Set tPacked(tTake.uid) = tTake.before - tTake.after
            If $Extract(tTake.uid, 1, 4) = "OCR-" Set tTaken = tTaken + tTake.before - tTake.after
        }
    }
    Do $$$AssertEquals(tNew.%Size() _ "|" _ (..Sum(tNew, "quantity") + tTaken), "16|38804", "the data API lists the 16 new lots, which hold 38,804 units before packing")
    Set tByUid = ..ByUid(tRows)
    Set tIter = tPlan.landed.%GetIterator()
    Set tN = 0
    While tIter.%GetNext(, .tLot) {
        Set tN = tN + 1
        Set tRow = tByUid.%Get(tLot.uid)
        Do $$$AssertEquals(tLot.uid, "OCR-" _ tRun _ "-D1-lot-" _ tN, "the lots are numbered in part order")
        Do $$$AssertTrue($IsObject(tRow), tLot.uid _ " is in the product")
        If '$IsObject(tRow) Continue
        Do $$$AssertEquals(tRow.productId _ "|" _ tRow.siteLocationId _ "|" _ tRow.quantity _ "|" _ tRow.expirationDate _ "|" _ tRow.storageDate, tLot.productId _ "|" _ tLot.siteLocationId _ "|" _ (tLot.quantity - $Get(tPacked(tLot.uid), 0)) _ "|" _ tLot.expirationDate _ "T00:00:00Z|2026-12-14T00:00:00Z", tLot.uid _ " is stored at midnight on the game date, expires at midnight and holds what the plan says, less what packing took")
        If tLot.productId = "PART003" Do $$$AssertEquals(tLot.expirationDate, "2027-01-22", "PART003 keeps 39 days")
        If tLot.productId = "PART008" Do $$$AssertEquals(tLot.expirationDate, "2027-02-01", "PART008 keeps 49 days")
    }
    Do $$$AssertEquals(..Sum(tRows, "quantity"), 157714, "the lots hold 157,714 units after day 1")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes(), "the cubes are synchronized after day 1")
    Do $$$AssertStatusOK(..Step(2, .tPlan), "day 2 is planned and applied")
    Do $$$AssertEquals(tPlan.covers.%ToJSON(), "[""2026-12-15""]", "day 2 covers only its own date")
    Do $$$AssertEquals(tPlan.slips.%Size() _ "|" _ tPlan.landed.%Size() _ "|" _ ..Sum(tPlan.landed, "quantity") _ "|" _ ..PackingSum(tPlan, "need"), "1|9|3630|1391", "day 2 slips one truck, lands 9 lots with 3,630 units and packs 1,391")
    Do $$$AssertEquals(..Sum(..Stock(), "quantity"), 159953, "the lots hold 159,953 units after day 2")
    Do ..AssertShelfLives(tPlan, tLife)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes(), "the cubes are synchronized after day 2")
    Do $$$AssertStatusOK(..Step(3, .tPlan), "day 3 is planned and applied")
    Do $$$AssertEquals(tPlan.covers.%ToJSON(), "[""2026-12-16""]", "day 3 covers only its own date")
    Do $$$AssertEquals(tPlan.slips.%Size() _ "|" _ tPlan.landed.%Size() _ "|" _ ..Sum(tPlan.landed, "quantity") _ "|" _ ..PackingSum(tPlan, "need"), "1|7|2250|1093", "day 3 slips one truck, lands 7 lots with 2,250 units and packs 1,093")
    Do $$$AssertEquals(..Sum(..Stock(), "quantity"), 161110, "the lots hold 161,110 units after day 3")
    Do ..AssertShelfLives(tPlan, tLife)
}

/// Asserts that every lot <var>plan</var> lands expires after its part's kit shelf life from <var>life</var> (a dynamic object
/// from each part to its days), counted from the plan's game date.
Method AssertShelfLives(plan As %DynamicObject, life As %DynamicObject)
{
    Set tIter = plan.landed.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        Do $$$AssertEquals(tLot.expirationDate, $ZDate($ZDateH(plan.date, 3) + life.%Get(tLot.productId), 3), tLot.uid _ " expires after the kit shelf life of " _ tLot.productId _ " from " _ plan.date)
    }
}

/// Day 1 packs a need of 3,873 in full from the oldest good lots: PART003 takes 519 from its lot that expires 2027-01-11 and
/// leaves its lots that expire from December 14 to January 4 alone, and PART008 empties its five good kit lots (380 units) and
/// takes 666 of the day's lot. On each of the three days no lot that expires within 21 days of the game date changes, and each lot
/// the plan takes from holds the plan's quantity afterwards.
Method TestPackingTakesTheOldestGoodStockFirst()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    For tDay = 1:1:3 {
        Set tBefore = ..ByUid(..Stock())
        Do $$$AssertStatusOK($ClassMethod(..#STEP, "Plan", tDay, .tPlan), "day " _ tDay _ " is planned")
        Do $$$AssertStatusOK(..ApplyUnderLock(tPlan), "day " _ tDay _ " is applied")
        Set tAfter = ..ByUid(..Stock())
        Set tLimit = $ZDate($ZDateH(tPlan.date, 3) + 21, 3)
        Set tTaken = {}
        Set tIter = tPlan.packing.%GetIterator()
        While tIter.%GetNext(, .tPack) {
            Set tLast = "", tUnits = 0
            Set tTakes = tPack.takes.%GetIterator()
            While tTakes.%GetNext(, .tTake) {
                Do tTaken.%Set(tTake.uid, 1)
                Set tRow = tAfter.%Get(tTake.uid)
                Do $$$AssertEquals(tRow.quantity, tTake.after, tTake.uid _ " holds the planned quantity afterwards")
                Set tExpires = $Select($IsObject(tBefore.%Get(tTake.uid)): tBefore.%Get(tTake.uid).expirationDate, 1: tRow.expirationDate)
                Do $$$AssertTrue(tExpires ] tLast || (tExpires = tLast), tTake.uid _ " is taken in expiry order")
                Do $$$AssertTrue(..DateOf(tExpires) ] tLimit, tTake.uid _ " is good stock: it expires after " _ tLimit)
                Set tLast = tExpires, tUnits = tUnits + tTake.before - tTake.after
            }
            Do $$$AssertEquals(tUnits, tPack.packed, tPack.productId _ " lowers its lots by the units it packs")
        }
        Set tIter = tBefore.%GetIterator()
        While tIter.%GetNext(.tUid, .tRow) {
            If '(..DateOf(tRow.expirationDate) ] tLimit) {
                Do $$$AssertEquals(tAfter.%Get(tUid).quantity, tRow.quantity, tUid _ " expires on or before " _ tLimit _ " and is not changed")
            }
            If 'tTaken.%IsDefined(tUid) {
                Do $$$AssertEquals(tAfter.%Get(tUid).quantity, tRow.quantity, tUid _ " is not taken from and is not changed")
            }
        }
        If tDay '= 1 Continue
        Do $$$AssertEquals(..PackingSum(tPlan, "need") _ "|" _ ..PackingSum(tPlan, "packed") _ "|" _ ..PackingSum(tPlan, "shortfall"), "3873|3873|0", "day 1 needs 3,873 units and packs them all")
        Set tIter = tPlan.packing.%GetIterator()
        While tIter.%GetNext(, .tPack) {
            If tPack.productId = "PART003" {
                Do $$$AssertEquals(tPack.need _ "|" _ tPack.takes.%Size(), "519|1", "PART003 needs 519 and takes from one lot")
                Set tTake = tPack.takes.%Get(0)
                Do $$$AssertEquals(tTake.before - tTake.after, 519, "the lot gives 519")
                Do $$$AssertEquals(..DateOf(tBefore.%Get(tTake.uid).expirationDate), "2027-01-11", "the lot expires 2027-01-11")
            }
            If tPack.productId = "PART008" {
                Do $$$AssertEquals(tPack.need _ "|" _ tPack.takes.%Size(), "1046|6", "PART008 needs 1,046 and takes from six lots")
                Set tEmptied = 0
                For i = 0:1:4 {
                    Set tTake = tPack.takes.%Get(i)
                    Do $$$AssertEquals(tTake.after, 0, "the good kit lot " _ tTake.uid _ " is emptied")
                    Set tEmptied = tEmptied + tTake.before
                }
                Do $$$AssertEquals(tEmptied, 380, "the five good kit lots hold 380 units")
                Set tTake = tPack.takes.%Get(5)
                Do $$$AssertEquals(tTake.uid _ "|" _ tTake.before _ "|" _ tTake.after, "OCR-" _ tRun _ "-D1-lot-8|1528|862", "666 units come from the day's lot")
            }
        }
    }
}

/// Days 1 to 3 in one game and again after a new game write the same lots and make the same plans, once the run is taken out of the
/// uids and the plans.
Method TestTheSameDaysGiveTheSameWrites()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tPlans = ..ThreeDays()
    Set tFirst = ..LotText(tRun)
    Set tFirstPlans = ""
    Set tIter = tPlans.%GetIterator()
    While tIter.%GetNext(, .tPlan) {
        Set tFirstPlans = tFirstPlans _ ..PlanText(tPlan) _ $Char(10)
    }
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).NewGame(.tNew), "a new game starts")
    Do $$$AssertEquals(tNew, tRun + 1, "its run is one higher")
    Set tPlans = ..ThreeDays()
    Set tSecondPlans = ""
    Set tIter = tPlans.%GetIterator()
    While tIter.%GetNext(, .tPlan) {
        Set tSecondPlans = tSecondPlans _ ..PlanText(tPlan) _ $Char(10)
    }
    Do $$$AssertEquals($Length(tFirst, $Char(10)), 153, "the product holds the 120 kit lots and the 32 the days made")
    Do $$$AssertEquals(..LotText(tNew), tFirst, "the lots are the same")
    Do $$$AssertEquals(tSecondPlans, tFirstPlans, "the plans are the same")
}

/// After three days (32 lots inserted, 30 kit lots lowered and 102 trucks landed), a reset restores the starting fingerprint within
/// 2 s, the timing gate's limit (twice AD-17's 1 s target, which the play-through report records).
Method TestAResetAfterThreeDaysGivesTheStartingFingerprint()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tStart = ..ByUid(..Stock())
    Do ..ThreeDays()
    Set tRows = ..Stock()
    Do $$$AssertEquals(..WithPrefix(tRows, "OCR-" _ tRun _ "-").%Size(), 32, "the three days inserted 32 lots")
    Set tChanged = 0
    Set tIter = tStart.%GetIterator()
    While tIter.%GetNext(.tUid, .tRow) {
        If ..ByUid(tRows).%Get(tUid).quantity '= tRow.quantity Set tChanged = tChanged + 1
    }
    Do $$$AssertEquals(tChanged, 30, "the three days lowered 30 kit lots")
    Set tSeconds = ..Timed(.tSC)
    Do $$$AssertStatusOK(tSC, "the reset worked")
    Do $$$AssertTrue(tSeconds <= 2, "the reset took " _ tSeconds _ " seconds, at most 2")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tFingerprint), "the fingerprint is read")
    Do $$$AssertEquals(tFingerprint.%ToJSON(), ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON(), "the fingerprint is the starting one")
}

/// After day 1 is applied, a landed truck reads <b>Delivered</b> through the data API with its arrival time as the plan gave it, the
/// 56 trucks that were overdue at day 0 (an estimate dated on or before 2026-12-11) at the first covered date, 2026-12-12, at the time of day of
/// their estimate, and the others at their estimates, and a truck of a later date is still <b>Shipped</b>.
Method TestALandedTruckIsWrittenDeliveredOnItsArrival()
{
    Set tBefore = ..InTransit()
    Do $$$AssertStatusOK($ClassMethod(..#STEP, "Plan", 1, .tPlan), "day 1 is planned")
    Do $$$AssertStatusOK(..ApplyUnderLock(tPlan), "day 1 is applied")
    Set tEtas = {}
    Set tIter = tBefore.%GetIterator()
    While tIter.%GetNext(, .tShipment) {
        Do tEtas.%Set(tShipment.uid, tShipment.estimatedTimeOfArrival)
    }
    Set tOverdue = 0, tOffDate = 0, tWrong = 0, tNotDelivered = 0
    Set tIter = tPlan.arrivals.%GetIterator()
    While tIter.%GetNext(, .tArrival) {
        Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", tArrival.uid, .tRecord), "the truck " _ tArrival.uid _ " is read")
        If $ZConvert(tRecord.status, "L") '= "delivered" Set tNotDelivered = tNotDelivered + 1
        If tRecord.actualTimeOfArrival '= tArrival.arrivedAt Set tWrong = tWrong + 1
        Set tEta = tEtas.%Get(tArrival.uid)
        If tArrival.arrivedAt '= tEta {
            Set tOverdue = tOverdue + 1
            If ($Extract(tEta, 1, 10) ] "2026-12-11") || (tArrival.arrivedAt '= ("2026-12-12T" _ $Extract(tEta, 12, *))) Set tOffDate = tOffDate + 1
        }
    }
    Do $$$AssertEquals(tNotDelivered _ "|" _ tWrong, "0|0", "every landed truck reads Delivered at its arrival time")
    Do $$$AssertEquals(tOverdue _ "|" _ tOffDate, "56|0", "56 trucks were overdue at day 0 and arrive on 2026-12-12 at their estimate's time of day")
    Set tIter = ..InTransit().%GetIterator()
    Set tLate = 0
    While tIter.%GetNext(, .tShipment) {
        If $Extract(tShipment.estimatedTimeOfArrival, 1, 10) ] "2026-12-14" Set tLate = tLate + 1
    }
    Do $$$AssertEquals(tLate, 21, "the 21 trucks still in transit are all dated after Monday")
}

/// A truck that is not in transit is not written: <b>LandShipment</b> refuses a kit row that is already <b>Delivered</b>, a uid the product
/// does not hold and an arrival that is not an ISO time, each with an error and no change, and the truck of a bad arrival stays
/// <b>Shipped</b>.
Method TestLandingATruckNotInTransitWritesNothing()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("supplyshipments", .tDelivered, 2000, , {"status": "Delivered"}), "the delivered kit trucks are read")
    Set tKit = tDelivered.%Get(0)
    Set tStatus = tKit.status, tAt = tKit.actualTimeOfArrival
    Set tSC = ##class(OcuRush.Product.World).LandShipment(tKit.uid, "2026-12-14T09:00:00Z")
    Do $$$AssertStatusNotOK(tSC, "a delivered truck is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ tKit.uid, "the error names the truck")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", tKit.uid, .tAfter), "the truck is read again")
    Do $$$AssertEquals(tAfter.status _ "|" _ tAfter.actualTimeOfArrival, tStatus _ "|" _ tAt, "the delivered truck is unchanged")
    Set tSC = ##class(OcuRush.Product.World).LandShipment("NOT-A-SHIPMENT", "2026-12-14T09:00:00Z")
    Do $$$AssertStatusNotOK(tSC, "a truck the product does not hold is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "NOT-A-SHIPMENT", "the error names the missing truck")
    Set tTruck = ..InTransit().%Get(0)
    For tBad = "2026-12-14 09:00:00", "2026-12-14T09:00:00", "2026-13-14T09:00:00Z", "2026-12-14T25:00:00Z", "" {
        Do $$$AssertStatusNotOK(##class(OcuRush.Product.World).LandShipment(tTruck.uid, tBad), "the arrival '" _ tBad _ "' is refused")
    }
    Do $$$AssertEquals(..InTransit().%Size(), 110, "every truck is still in transit")
}

/// A slip is written once and only to a truck in transit: <b>SlipShipment</b> refuses a kit row that is already <b>Delivered</b>, a uid the product
/// does not hold, a time that is not an ISO time and a truck that already has an <b>updatedEta</b>, each with an error that names the truck, and the record is
/// unchanged. The first slip of a truck in transit is written to <b>updatedEta</b> alone: its status and estimate stay. A reset puts it back. With only the named
/// truck due on day 1 slipped, no named truck is due on day 1 (the other three are due on later days, still with no <b>updatedEta</b>), and the plan of day 1 reads no KPI and no suppliers.
Method TestASlipIsWrittenOnceAndOnlyToATruckInTransit()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("supplyshipments", .tDelivered, 2000, , {"status": "Delivered"}), "the delivered kit trucks are read")
    Set tKit = tDelivered.%Get(0)
    Set tSC = ##class(OcuRush.Product.World).SlipShipment(tKit.uid, "2026-12-16T09:00:00Z")
    Do $$$AssertStatusNotOK(tSC, "a delivered truck is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ tKit.uid, "the error names the truck")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", tKit.uid, .tAfter), "the truck is read again")
    Do $$$AssertEquals(tAfter.%ToJSON(), tKit.%ToJSON(), "the delivered truck is unchanged")
    Set tSC = ##class(OcuRush.Product.World).SlipShipment("NOT-A-SHIPMENT", "2026-12-16T09:00:00Z")
    Do $$$AssertStatusNotOK(tSC, "a truck the product does not hold is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "NOT-A-SHIPMENT", "the error names the missing truck")
    Set tTruck = ..InTransit().%Get(0)
    For tBad = "2026-12-16 09:00:00", "2026-12-16T09:00:00", "2026-13-16T09:00:00Z", "2026-12-16T25:00:00Z", "" {
        Set tSC = ##class(OcuRush.Product.World).SlipShipment(tTruck.uid, tBad)
        Do $$$AssertStatusNotOK(tSC, "the time '" _ tBad _ "' is refused")
        Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ tTruck.uid, "the error names the truck for the time '" _ tBad _ "'")
    }
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", tTruck.uid, .tUnchanged), "the truck is read after the refusals")
    Do $$$AssertEquals(tUnchanged.%ToJSON(), tTruck.%ToJSON(), "the truck is unchanged")
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).SlipShipment(tTruck.uid, "2026-12-17T09:00:00Z"), "the first slip of a truck in transit is written")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", tTruck.uid, .tSlipped), "the slipped truck is read")
    Do $$$AssertEquals(tSlipped.status _ "|" _ tSlipped.estimatedTimeOfArrival _ "|" _ tSlipped.%Get("updatedEta"), tTruck.status _ "|" _ tTruck.estimatedTimeOfArrival _ "|2026-12-17T09:00:00Z", "only its updated arrival time is written")
    Set tSC = ##class(OcuRush.Product.World).SlipShipment(tTruck.uid, "2026-12-18T09:00:00Z")
    Do $$$AssertStatusNotOK(tSC, "a second slip of the same truck is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ tTruck.uid, "the error names the truck")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", tTruck.uid, .tTwice), "the truck is read after the second slip")
    Do $$$AssertEquals(tTwice.%Get("updatedEta"), "2026-12-17T09:00:00Z", "its updated arrival time is the first slip's")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the game is reset")
    Do $$$AssertEquals(##class(OcuRush.Test.Slip).Slipped(), 0, "after the reset no truck lists an updated arrival time")
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).SlipShipment("f4d42743-8302-4e8e-b8ee-ae50ae402518", "2026-12-30T09:00:00Z"), "the named truck due on day 1 is slipped, so no named truck is due on day 1")
    Do $$$AssertEquals(##class(OcuRush.Test.Slip).Slipped(), 1, "and the other named trucks, due later, have no updated arrival time")
    Do ..MarkCallLog()
    Do $$$AssertStatusOK($ClassMethod(..#STEP, "Plan", 1, .tPlan), "day 1 is planned with no named truck due")
    Do $$$AssertEquals(..ReadsSince(), ##class(OcuRush.Test.Slip).DayOneReads(tRun, 0), "the plan reads its four tables and neither the on-time KPI nor the suppliers")
    Do $$$AssertEquals($Select($IsObject($Get(tPlan)): tPlan.slips.%Size(), 1: -1), 0, "and it slips no truck")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the game is reset again")
}

/// A cancel is written only to a truck in transit: <b>CancelShipment</b> refuses a kit row that is already <b>Delivered</b> and a uid the product does not hold, each with an
/// error that names the truck, and the record is unchanged. The first cancel of a truck in transit is written to <b>status</b> alone (<b>Canceled</b>): its estimate stays, it has no arrival time,
/// and it leaves the list of trucks in transit. A second cancel of it is refused. A reset puts the truck back.
Method TestACancelIsWrittenOnlyToATruckInTransit()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("supplyshipments", .tDelivered, 2000, , {"status": "Delivered"}), "the delivered kit trucks are read")
    Set tKit = tDelivered.%Get(0)
    Set tSC = ##class(OcuRush.Product.World).CancelShipment(tKit.uid)
    Do $$$AssertStatusNotOK(tSC, "a delivered truck is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ tKit.uid, "the error names the truck")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", tKit.uid, .tAfter), "the truck is read again")
    Do $$$AssertEquals(tAfter.%ToJSON(), tKit.%ToJSON(), "the delivered truck is unchanged")
    Set tSC = ##class(OcuRush.Product.World).CancelShipment("NOT-A-SHIPMENT")
    Do $$$AssertStatusNotOK(tSC, "a truck the product does not hold is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "NOT-A-SHIPMENT", "the error names the missing truck")
    Set tSC = ##class(OcuRush.Product.World).CancelShipment("")
    Do $$$AssertStatusNotOK(tSC, "no uid is refused")
    Set tTruck = ..InTransit().%Get(0)
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).CancelShipment(tTruck.uid), "the first cancel of a truck in transit is written")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", tTruck.uid, .tCanceled), "the canceled truck is read")
    Do $$$AssertEquals(tCanceled.status _ "|" _ tCanceled.estimatedTimeOfArrival _ "|" _ tCanceled.%IsDefined("actualTimeOfArrival") _ "|" _ tCanceled.%IsDefined("updatedEta"), "Canceled|" _ tTruck.estimatedTimeOfArrival _ "|0|0", "only its status is written")
    Do $$$AssertEquals(..InTransit().%Size(), 109, "it is no longer in transit")
    Set tSC = ##class(OcuRush.Product.World).CancelShipment(tTruck.uid)
    Do $$$AssertStatusNotOK(tSC, "a second cancel of the same truck is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ tTruck.uid, "the error names the truck")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the game is reset")
    Do $$$AssertEquals(..InTransit().%Size(), 110, "after the reset every truck is in transit again")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", tTruck.uid, .tBack), "the truck is read after the reset")
    Do $$$AssertEquals(tBack.status _ "|" _ tBack.%IsDefined("actualTimeOfArrival"), "Shipped|0", "it is in transit again")
}

/// A restored truck is in transit again: <b>RestoreShipment</b> puts a truck that was landed (<b>Delivered</b> with an arrival time), a truck that was slipped (an
/// <b>updatedEta</b>) and a truck that was canceled back to the status the snapshot holds, <b>Shipped</b>, with neither an <b>actualTimeOfArrival</b> nor an <b>updatedEta</b>
/// key in the data API's record, and the record is the one it was before. It refuses an empty uid, an empty status, a game row's uid and a uid the product does not hold, each
/// with an error that names the shipment (the missing one) or says what was refused, and writes nothing.
Method TestARestoredShipmentIsInTransitAgain()
{
    Set tTrucks = ..InTransit(), tTransit = ..TransitText()
    Set tLanded = tTrucks.%Get(0), tSlipped = tTrucks.%Get(1), tCanceled = tTrucks.%Get(2)
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).LandShipment(tLanded.uid, "2026-12-14T09:00:00Z"), "a truck is landed")
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).SlipShipment(tSlipped.uid, "2026-12-17T09:00:00Z"), "a truck is slipped")
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).CancelShipment(tCanceled.uid), "a truck is canceled")
    Do $$$AssertEquals(..InTransit().%Size(), 108, "two trucks left the list in transit, the slipped one stays in it")
    For tCase = 1:1:3 {
        Set tTruck = $Case(tCase, 1: tLanded, 2: tSlipped, : tCanceled)
        Do $$$AssertStatusOK(##class(OcuRush.Product.World).RestoreShipment(tTruck.uid, "Shipped"), "the truck " _ tCase _ " is restored")
        Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", tTruck.uid, .tBack), "the restored truck " _ tCase _ " is read")
        Do $$$AssertEquals(tBack.status _ "|" _ tBack.estimatedTimeOfArrival _ "|" _ tBack.%IsDefined("actualTimeOfArrival") _ "|" _ tBack.%IsDefined("updatedEta"), "Shipped|" _ tTruck.estimatedTimeOfArrival _ "|0|0", "truck " _ tCase _ " is in transit again with no arrival time and no updated arrival time")
    }
    Do $$$AssertEquals(..TransitText(), tTransit, "the trucks in transit are the ones there were")
    Set tSC = ##class(OcuRush.Product.World).RestoreShipment("NOT-A-SHIPMENT", "Shipped")
    Do $$$AssertStatusNotOK(tSC, "a truck the product does not hold is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "NOT-A-SHIPMENT", "the error names the missing truck")
    Set tSC = ##class(OcuRush.Product.World).RestoreShipment("", "Shipped")
    Do $$$AssertStatusNotOK(tSC, "no uid is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "restored by its uid", "the refusal of no uid is the guard's")
    Set tSC = ##class(OcuRush.Product.World).RestoreShipment(tLanded.uid, "")
    Do $$$AssertStatusNotOK(tSC, "no status is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "restored by its uid", "the refusal of no status is the guard's")
    Set tSC = ##class(OcuRush.Product.World).RestoreShipment("OCR-9-D1-ship-1", "Shipped")
    Do $$$AssertStatusNotOK(tSC, "a game row's uid is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "is a game row", "the refusal of a game row's uid is the guard's")
    Do $$$AssertEquals(..TransitText(), tTransit, "the refused restores wrote nothing")
}

/// Day 1 is applied normally. Day 2 plans the slip of Cocoa Ridge's named truck due that day (its share, 87 after day 1's landings, is under 89) and is applied through
/// <class>OcuRush.Test.WorldStepDouble</class>, which fails the first take, after the slip was written: the step fails, the transaction level is
/// unchanged and the truck lists no <b>updatedEta</b>.
Method TestAFailedWriteLeavesNoSlip()
{
    Set tTruck = "822ba292-11dc-4e01-a12c-ea9845c23082"
    Do $$$AssertStatusOK(..Step(1, .tPlan), "day 1 is planned and applied")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes(), "the cubes are synchronized")
    Do $$$AssertStatusOK($ClassMethod(..#STEP, "Plan", 2, .tPlan), "day 2 is planned")
    If '$IsObject($Get(tPlan)) Return
    Do $$$AssertEquals(tPlan.slips.%Size() _ "|" _ tPlan.slips.%Get(0).uid, "1|" _ tTruck, "day 2 slips the Cocoa Ridge truck")
    Do $$$AssertTrue(..PackingSum(tPlan, "need") > 0, "and has a take to fail on")
    Set tInTransit = ..InTransit().%Size()
    Set tLevel = $TLevel
    Set tSC = ..ApplyUnderLock(tPlan, "OcuRush.Test.WorldStepDouble")
    Do $$$AssertStatusNotOK(tSC, "the step fails")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ ##class(OcuRush.Test.WorldGatewayDouble).#FAILURE, "the error is the double's")
    Do $$$AssertEquals($TLevel, tLevel, "the transaction level is unchanged")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", tTruck, .tRecord), "the truck is read")
    Do $$$AssertEquals(tRecord.status _ "|" _ tRecord.%Get("updatedEta"), "Shipped|", "the truck lists no updated arrival time")
    Do $$$AssertEquals(..InTransit().%Size(), tInTransit, "no truck left transit")
}

/// A plan made while this process holds the world lock is refused and sends nothing (no call log row); a plan applied with no
/// lock, and under the lock a plan that is not an object, are refused and write nothing; a day outside the season, 0 or 4, or
/// one that is not a plain whole number, "01", is refused and sends nothing.
Method TestThePlanRunsBeforeTheLockAndTheApplyUnderIt()
{
    Set tStart = ..Sum(..Stock(), "quantity")
    Do $$$AssertStatusOK($ClassMethod(..#STEP, "Plan", 1, .tPlan), "day 1 is planned with no lock held")
    Do ..MarkCallLog()
    Set tSC = ..PlanUnderLock(1, .tUnder)
    Do $$$AssertStatusNotOK(tSC, "planning under the lock is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "plans before the world lock is taken", "the refusal says why: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(tUnder, "", "no plan comes back")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "nothing was sent")
    Set tSC = ##class(OcuRush.Engine.World).Apply(tPlan)
    Do $$$AssertStatusNotOK(tSC, "applying with no lock is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "applies its plan only under the world lock", "the refusal says why: " _ $System.Status.GetOneStatusText(tSC))
    Set tSC = ..ApplyUnderLock("")
    Do $$$AssertStatusNotOK(tSC, "under the lock, a plan that is not an object is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "applies a plan that Plan made", "the refusal says why: " _ $System.Status.GetOneStatusText(tSC))
    Set tRows = ..Stock()
    Do $$$AssertEquals(tRows.%Size() _ "|" _ ..Sum(tRows, "quantity"), "120|" _ tStart, "nothing was written")
    Do ..MarkCallLog()
    For tDay = 0, 4, "01" {
        Set tSC = $ClassMethod(..#STEP, "Plan", tDay, .tOut)
        Do $$$AssertStatusNotOK(tSC, "day " _ tDay _ " is refused")
        Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ ("The day " _ tDay _ " "), "the refusal names the day: " _ $System.Status.GetOneStatusText(tSC))
    }
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "nothing was sent for a day outside the season")
}

/// The last kit lot the plan takes from holds another quantity when the plan is applied, so the step fails after its earlier
/// quantity writes went through, with an error that names the lot, the planned and the found quantity; no lot the plan inserted
/// is left, the other lots are as before (the earlier writes are undone) and the transaction level is unchanged.
Method TestALotChangedSincePlanningFailsTheStep()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertStatusOK($ClassMethod(..#STEP, "Plan", 1, .tPlan), "day 1 is planned")
    Set tTake = "", tCount = 0, tAt = 0
    Set tIter = tPlan.packing.%GetIterator()
    While tIter.%GetNext(, .tPack) {
        Set tTakes = tPack.takes.%GetIterator()
        While tTakes.%GetNext(, .tOne) {
            Set tCount = tCount + 1
            If $Extract(tOne.uid, 1, 4) '= "OCR-" Set tTake = tOne, tAt = tCount
        }
    }
    Do $$$AssertTrue($IsObject(tTake) && (tAt > 1), "the plan writes " _ (tAt - 1) _ " lot quantities before the last kit lot it takes from")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).PatchRecord(..#LOTAPI, tTake.uid, {"quantity": (tTake.before + 1)}, {"run": (tRun)}), "the lot is changed after planning")
    Set tBefore = ..Stock()
    Set tLevel = $TLevel
    Set tSC = ..ApplyUnderLock(tPlan)
    Do $$$AssertStatusNotOK(tSC, "the step fails")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ tTake.uid) && (tText [ ("holds " _ (tTake.before + 1))) && (tText [ ("the " _ tTake.before _ " the plan")), "the error names the lot, the found and the planned quantity: " _ tText)
    Do $$$AssertEquals($TLevel, tLevel, "the transaction level is unchanged")
    Set tRows = ..Stock()
    Do $$$AssertEquals(..WithPrefix(tRows, "OCR-").%Size(), 0, "no lot of the plan was left")
    Do $$$AssertEquals(tRows.%ToJSON(), tBefore.%ToJSON(), "the lots are as before")
}

/// A plan made in one game and applied after a new game is refused with an error that names both runs, and writes nothing; the engine log
/// holds one refusal row, <b>stale-run</b>, from <b>Apply</b>, with the same words.
Method TestAPlanOfAnotherRunIsRefused()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertStatusOK($ClassMethod(..#STEP, "Plan", 1, .tPlan), "day 1 is planned")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).NewGame(.tNew), "a new game starts")
    Set tSC = ..ApplyUnderLock(tPlan)
    Do $$$AssertStatusNotOK(tSC, "the plan of the old run is refused")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ ("run " _ tRun)) && (tText [ ("current run is " _ tNew)), "the error names both runs: " _ tText)
    Set tRows = ..Stock()
    Do $$$AssertEquals(tRows.%Size() _ "|" _ ..WithPrefix(tRows, "OCR-").%Size(), "120|0", "nothing was written")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Flush(), "the log's held entries are flushed")
    Set tLog = ..LogRows("OcuRush.Engine.World:Apply")
    Do $$$AssertEquals(tLog.%Size(), 1, "the engine log holds one row from the refusal: " _ ..RowCodes(tLog))
    Set tRow = tLog.%Get(0)
    Do $$$AssertEquals(tRow.kind _ "|" _ tRow.code _ "|" _ tRow.run _ "|" _ tRow.day, "refusal|stale-run|" _ tRun _ "|1", "it is a refusal stale-run of the plan's run and day")
    Do $$$AssertTrue((tRow.text [ ("run " _ tRun)) && (tRow.text [ ("current run is " _ tNew)), "its words name both runs")
    Do ..AssertLogHoldsNoPassword()
}

/// A write that fails after the lots were inserted (the gateway double fails the first lot quantity) returns the error and leaves the lots as before,
/// with the transaction level unchanged.
Method TestAFailedWriteLeavesNothing()
{
    Do $$$AssertStatusOK($ClassMethod(..#STEP, "Plan", 1, .tPlan), "day 1 is planned")
    Set tLevel = $TLevel
    Set tSC = ..ApplyUnderLock(tPlan, "OcuRush.Test.WorldStepDouble")
    Do $$$AssertStatusNotOK(tSC, "the step fails")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ ##class(OcuRush.Test.WorldGatewayDouble).#FAILURE, "the error is the double's: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals($TLevel, tLevel, "the transaction level is unchanged")
    Set tRows = ..Stock()
    Do $$$AssertEquals(tRows.%Size() _ "|" _ ..Sum(tRows, "quantity"), "120|122783", "the lots are as before")
    Do $$$AssertEquals(..InTransit().%Size(), 110, "every truck is still in transit")
}

/// Applying the plan of day 1 a second time fails on the lots it already inserted (the uid index) and leaves the lots as the first
/// apply left them; the two lot writes refuse a uid the game does not own, a quantity below 1 or not whole, a date that is not an
/// ISO date and a lot that does not exist, and the event write refuses a uid the game does not own, no kind, a day below 1, a date that
/// is not an ISO date or does not exist and a payload of more than 32,000 characters; and the ledger write refuses a uid the game does not own,
/// a missing scene, option, verb or account, a run that is not whole, a day below 1, a date that is not an ISO date or does not exist, an amount that is not a number
/// or has more than two decimals, units that are not whole and a payload of more than 32,000 characters; none of them writes anything, and the
/// line that each of the ledger refusals varies is accepted and writes one row.
Method TestTheWorldWritesRefuseWhatTheyShouldNot()
{
    Do $$$AssertStatusOK($ClassMethod(..#STEP, "Plan", 1, .tPlan), "day 1 is planned")
    Do $$$AssertStatusOK(..ApplyUnderLock(tPlan), "day 1 is applied")
    Set tAfter = ..Stock().%ToJSON()
    Set tSC = ..ApplyUnderLock(tPlan)
    Do $$$AssertStatusNotOK(tSC, "applying the same plan twice fails")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "-119", "the duplicate uid is the reason: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(..Stock().%ToJSON(), tAfter, "the lots are as the first apply left them")
    Set tGateway = "OcuRush.Product.World"
    Set ..StrayUid = "KIT-1"
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, "InsertLot", "KIT-1", "PART001", "LOC-WARE-001", 5, "2027-01-01", "2026-12-14"), "a uid the game does not own is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, "InsertLot", "OCR-9-D9-lot-1", "PART001", "LOC-WARE-001", 0, "2027-01-01", "2026-12-14"), "a quantity of 0 is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, "InsertLot", "OCR-9-D9-lot-1", "PART001", "LOC-WARE-001", 1.5, "2027-01-01", "2026-12-14"), "a quantity that is not whole is refused")
    Set tSC = $ClassMethod(tGateway, "SetLotQuantity", "OCR-9-D9-lot-2", 5, 0.5)
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "whole number", "a quantity that is not whole is refused before the lot is read: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, "InsertLot", "OCR-9-D9-lot-1", "PART001", "LOC-WARE-001", 5, "01/01/2027", "2026-12-14"), "a date that is not an ISO date is refused")
    Set tSC = $ClassMethod(tGateway, "SetLotQuantity", "OCR-9-D9-lot-2", 5, 4)
    Do $$$AssertStatusNotOK(tSC, "a lot that does not exist is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "OCR-9-D9-lot-2", "the error names the lot: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, "InsertEvent", "KIT-1", 1, 1, "2026-12-14", "expiry", "{}"), "an event uid the game does not own is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, "InsertEvent", "OCR-9-D1-expiry-1", 9, 1, "2026-12-14", "", "{}"), "an event with no kind is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, "InsertEvent", "OCR-9-D1-expiry-1", 9, 0, "2026-12-14", "expiry", "{}"), "an event of day 0 is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, "InsertEvent", "OCR-9-D1-expiry-1", 9, 1, "12/14/2026", "expiry", "{}"), "an event date that is not an ISO date is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, "InsertEvent", "OCR-9-D1-expiry-1", 9, 1, "2026-13-45", "expiry", "{}"), "an event date of ISO shape that does not exist is refused with a status")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, "InsertEvent", "OCR-9-D1-expiry-1", 9, 1, "2026-12-14", "expiry", $Justify("", 32001)), "a payload of more than 32,000 characters is refused")
    Do $$$AssertEquals(..Stock().%ToJSON(), tAfter, "the refused writes changed no lot")
    Set tTransit = ..TransitText()
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, "RestoreShipment", "", "Shipped"), "a restore with no uid is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, "RestoreShipment", "OCR-9-D1-ship-1", "Shipped"), "a restore of a game row's uid is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, "RestoreShipment", "NOT-A-SHIPMENT", "Shipped"), "a restore of a uid the product does not hold is refused")
    Do $$$AssertEquals(..TransitText(), tTransit, "the refused restores changed no truck")
    Set tLedger = "InsertLedger"
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tLedger, "KIT-1-L1", 9, 1, "2026-12-14", "OCR-9-D1-expiry-1", "o", "sell-lot", "stock", -1, -1, "{}"), "a ledger uid the game does not own is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tLedger, "OCR-9-D1-expiry-1-L1", 9, 1, "2026-12-14", "", "o", "sell-lot", "stock", -1, -1, "{}"), "a ledger line with no scene is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tLedger, "OCR-9-D1-expiry-1-L1", 9, 1, "2026-12-14", "OCR-9-D1-expiry-1", "", "sell-lot", "stock", -1, -1, "{}"), "a ledger line with no option is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tLedger, "OCR-9-D1-expiry-1-L1", 9, 1, "2026-12-14", "OCR-9-D1-expiry-1", "o", "", "stock", -1, -1, "{}"), "a ledger line with no verb is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tLedger, "OCR-9-D1-expiry-1-L1", 9, 1, "2026-12-14", "OCR-9-D1-expiry-1", "o", "sell-lot", "", -1, -1, "{}"), "a ledger line with no account is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tLedger, "OCR-9-D1-expiry-1-L1", 9, 0, "2026-12-14", "OCR-9-D1-expiry-1", "o", "sell-lot", "stock", -1, -1, "{}"), "a ledger line of day 0 is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tLedger, "OCR-9-D1-expiry-1-L1", 9, 1, "12/14/2026", "OCR-9-D1-expiry-1", "o", "sell-lot", "stock", -1, -1, "{}"), "a ledger date that is not an ISO date is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tLedger, "OCR-9-D1-expiry-1-L1", 9, 1, "2026-13-45", "OCR-9-D1-expiry-1", "o", "sell-lot", "stock", -1, -1, "{}"), "a ledger date of ISO shape that does not exist is refused with a status")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tLedger, "OCR-9-D1-expiry-1-L1", 9, 1, "2026-12-14", "OCR-9-D1-expiry-1", "o", "sell-lot", "stock", 1.005, -1, "{}"), "an amount of three decimals is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tLedger, "OCR-9-D1-expiry-1-L1", 9, 1, "2026-12-14", "OCR-9-D1-expiry-1", "o", "sell-lot", "stock", "many", -1, "{}"), "an amount that is not a number is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tLedger, "OCR-9-D1-expiry-1-L1", 9, 1, "2026-12-14", "OCR-9-D1-expiry-1", "o", "sell-lot", "stock", -1, 1.5, "{}"), "units that are not whole are refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tLedger, "OCR-9-D1-expiry-1-L1", 9.5, 1, "2026-12-14", "OCR-9-D1-expiry-1", "o", "sell-lot", "stock", -1, -1, "{}"), "a run that is not whole is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tLedger, "OCR-9-D1-expiry-1-L1", 9, 1, "2026-12-14", "OCR-9-D1-expiry-1", "o", "sell-lot", "stock", -1, -1, $Justify("", 32001)), "a ledger payload of more than 32,000 characters is refused")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("rushledgers", .tLedgerRows), "the ledger rows are read")
    Do $$$AssertEquals(tLedgerRows.%Size(), 0, "the refused ledger writes wrote no row")
    Do $$$AssertStatusOK($ClassMethod(tGateway, tLedger, "OCR-9-D1-expiry-1-L1", 9, 1, "2026-12-14", "OCR-9-D1-expiry-1", "o", "sell-lot", "stock", -1, -1, "{}"), "the line that every refusal above varies is accepted")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("rushledgers", .tLedgerOne), "the ledger rows are read again")
    Do $$$AssertEquals(tLedgerOne.%Size(), 1, "and it wrote one row")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("rushevents", .tEvents), "the event rows are read")
    Do $$$AssertEquals(tEvents.%Size(), 0, "the refused event writes inserted no row")
    Set tReading = "InsertReading", tUid = "OCR-9-D1-humidity-1", tTime = "2026-12-07T05:00:00Z"
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tReading, "KIT-1", 9, 1, "2026-12-14", 93, tTime, tTime, "recorded", "s", "{}"), "a reading uid the game does not own is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tReading, tUid, 9, 0, "2026-12-14", 93, tTime, tTime, "recorded", "s", "{}"), "a reading of day 0 is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tReading, tUid, 9, 1, "12/14/2026", 93, tTime, tTime, "recorded", "s", "{}"), "a reading date that is not an ISO date is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tReading, tUid, 9, 1, "2026-13-45", 93, tTime, tTime, "recorded", "s", "{}"), "a reading date of ISO shape that does not exist is refused with a status")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tReading, tUid, 9, 1, "2026-12-14", 101, tTime, tTime, "recorded", "s", "{}"), "a peak of 101 is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tReading, tUid, 9, 1, "2026-12-14", 9.5, tTime, tTime, "recorded", "s", "{}"), "a peak that is not whole is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tReading, tUid, 9, 1, "2026-12-14", 93, "2026-12-07T05:00:00", tTime, "recorded", "s", "{}"), "a peak time with no Z is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tReading, tUid, 9, 1, "2026-12-14", 93, tTime, "yesterday", "recorded", "s", "{}"), "a fetch time that is not a time is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tReading, tUid, 9, 1, "2026-12-14", 93, tTime, tTime, "forecast", "s", "{}"), "a mode that is neither live nor recorded is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tReading, tUid, 9, 1, "2026-12-14", 93, tTime, tTime, "recorded", "", "{}"), "a reading with no source is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tReading, tUid, 9, 1, "2026-12-14", 93, tTime, tTime, "recorded", $Justify("", 129), "{}"), "a source of more than 128 characters is refused")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tReading, tUid, 9, 1, "2026-12-14", 93, tTime, tTime, "recorded", "s", $Justify("", 32001)), "a reading payload of more than 32,000 characters is refused")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("humidityreadings", .tNoReading), "the reading rows are read")
    Do $$$AssertEquals(tNoReading.%Size(), 0, "the refused reading writes wrote no row")
    Do $$$AssertStatusOK($ClassMethod(tGateway, tReading, tUid, 9, 1, "2026-12-14", 93, tTime, tTime, "recorded", "s", "{}"), "the reading that every refusal above varies is accepted")
    Do $$$AssertStatusNotOK($ClassMethod(tGateway, tReading, tUid, 9, 1, "2026-12-14", 93, tTime, tTime, "recorded", "s", "{}"), "a second reading under the same uid is refused")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("humidityreadings", .tOneReading), "the reading rows are read again")
    Do $$$AssertEquals(tOneReading.%Size(), 1, "and it wrote one row")
}

/// Inside the caller's transaction, a plan that fails part-way returns its error and leaves the caller's transaction level where
/// it was, and its own writes are already undone before the caller rolls back; a plan that is applied is undone by the caller's
/// rollback.
Method TestApplyNestedInTheCallersTransactionLeavesTheCallersLevel()
{
    Set tBefore = ..Stock().%ToJSON()
    Do $$$AssertStatusOK($ClassMethod(..#STEP, "Plan", 1, .tPlan), "day 1 is planned")
    Set tLevel = $TLevel
    TStart
    Try {
        Set tFailed = ..ApplyUnderLock(tPlan, "OcuRush.Test.WorldStepDouble")
        Set tInside = $TLevel
        Set tMidway = ..Stock().%ToJSON()
        Set tCaught = ""
    } Catch ex {
        Set tCaught = ex.DisplayString()
    }
    While $TLevel > tLevel {
        TRollback 1
    }
    Do $$$AssertEquals(tCaught, "", "the failing apply raised no error")
    Do $$$AssertStatusNotOK($Get(tFailed, $$$OK), "the step fails inside the caller's transaction")
    Do $$$AssertEquals($Get(tInside), tLevel + 1, "the caller's transaction level is as it was")
    Do $$$AssertEquals($Get(tMidway), tBefore, "before the caller rolls back, the failed apply has undone its own writes")
    Do $$$AssertEquals(..Stock().%ToJSON(), tBefore, "after the caller's rollback the lots are as before")
    TStart
    Try {
        Set tApplied = ..ApplyUnderLock(tPlan)
        Set tInside = $TLevel
        Set tCaught = ""
    } Catch ex {
        Set tCaught = ex.DisplayString()
    }
    While $TLevel > tLevel {
        TRollback 1
    }
    Do $$$AssertEquals(tCaught, "", "the apply raised no error")
    Do $$$AssertStatusOK($Get(tApplied, $$$OK), "the step is applied inside the caller's transaction")
    Do $$$AssertEquals($Get(tInside), tLevel + 1, "a successful apply leaves the caller's transaction level as it was")
    Do $$$AssertEquals(..Stock().%ToJSON(), tBefore, "the caller's rollback undoes an applied plan")
}

/// The data API lists the 110 shipments in transit in one page, all <b>Shipped</b>, with their 184 lines; a filter value that is a
/// date-time, a key that is not letters and digits or is a paging argument, and a filter that is not an object are refused, and nothing is sent.
Method TestTheShipmentsInTransitAreReadInOnePage()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("supplyshipments", .tRows, 1000, , {"status": "Shipped"}), "the shipments in transit are read in one page")
    Set tLines = 0
    Set tOther = 0
    Set tIter = tRows.%GetIterator()
    While tIter.%GetNext(, .tShipment) {
        If tShipment.status '= "Shipped" Set tOther = tOther + 1
        Set tLines = tLines + tShipment.lineItems.%Size()
    }
    Do $$$AssertEquals(tRows.%Size() _ "|" _ tOther _ "|" _ tLines, "110|0|184", "110 shipments, all Shipped, with 184 lines")
    Do ..MarkCallLog()
    For tFilter = {"status": "2026-12-14T09:00:00Z"}, {"status": "a b"}, {"sta-tus": "Shipped"}, {"": "Shipped"}, {"status": {"a": 1}}, {"status": 1.5}, {"pageSize": 5}, {"pageIndex": 1} {
        Set tSC = ##class(OcuRush.Product.Dataset).ListRecords("supplyshipments", .tNone, 1000, , tFilter)
        Do $$$AssertStatusNotOK(tSC, "the filter " _ tFilter.%ToJSON() _ " is refused")
        Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "Nothing was sent", "the refusal says nothing was sent")
    }
    Set tSC = ##class(OcuRush.Product.Dataset).ListRecords("supplyshipments", .tNone, 1000, , "status=Shipped")
    Do $$$AssertStatusNotOK(tSC, "a filter that is not an object is refused")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "nothing was sent for any refused filter")
}

/// From the class dictionary: the gateway's world class has exactly the nine world writes and the one check they share, each write naming the exception letter (e) with its
/// declaration and holding no REST call; the code of <b>Apply</b> and of the methods of its class that it calls names no product class, no REST
/// call, no data API read, no lock command and no cube; and <b>Plan</b> never reaches the gateway's writes.
Method TestNoProductReadRunsUnderTheLock()
{
    Set tClass = "OcuRush.Product.World"
    Do $$$AssertEquals(##class(OcuRush.Test.ProductMemberMap).OwnNames(tClass, "M"), "CancelShipment,CheckRow,InsertEvent,InsertLedger,InsertLot,InsertReading,LandShipment,RestoreShipment,SetLotQuantity,SlipShipment", "the world class has exactly the nine world writes and the check they share")
    Set tDeclared = $ListBuild("CancelShipment", "Writes SC_Data.SupplyShipment: status", "InsertEvent", "Inserts SC_Data.RushEvent", "InsertLedger", "Inserts SC_Data.RushLedger", "InsertLot", "Inserts SC_Data.ProductInventory", "InsertReading", "Inserts SC_Data.HumidityReading", "LandShipment", "Writes SC_Data.SupplyShipment: status, actualTimeOfArrival", "RestoreShipment", "Writes SC_Data.SupplyShipment: status, actualTimeOfArrival, updatedEta", "SetLotQuantity", "Writes SC_Data.ProductInventory: quantity", "SlipShipment", "Writes SC_Data.SupplyShipment: updatedEta")
    Set tCode = ##class(OcuRush.Test.Clock).Code(tClass)
    For i = 1:2:$ListLength(tDeclared) - 1 {
        Set tName = $List(tDeclared, i)
        Set tText = ##class(OcuRush.Test.Boundary).Text(##class(%Dictionary.MethodDefinition).%OpenId(tClass _ "||" _ tName).Description)
        Do $$$AssertEquals(##class(OcuRush.Test.Boundary).Letters(tText), "e", tName _ " names the exception letter (e) and no other")
        Do $$$AssertTrue(tText [ $List(tDeclared, i + 1), tName _ " declares '" _ $List(tDeclared, i + 1) _ "'")
        Set tIter = tCode.%GetIterator()
        While tIter.%GetNext(, .tMember) {
            If tMember.name = tName Do $$$AssertTrue(tMember.code '[ "Rest(", tName _ " makes no REST call")
        }
    }
    Kill tByName
    Set tMembers = ##class(OcuRush.Test.Clock).Code("OcuRush.Engine.World")
    Set tIter = tMembers.%GetIterator()
    While tIter.%GetNext(, .tMember) {
        Set tByName(tMember.name) = tMember.code
    }
    Set tApply = ##class(OcuRush.Test.Reset).WithCallees(tByName("Apply"), .tByName)
    Do $$$AssertTrue(tApply [ "InsertLot", "the scan read Apply's code")
    Set tLock = "(?i)\bl(?:ock)?(?::\S+)?\s+[-+^(@]"
    For tBanned = "OcuRush.Product", "Rest(", "ListRecords", "Cubes" {
        Do $$$AssertTrue(tApply '[ tBanned, "Apply and its callees do not hold '" _ tBanned _ "'")
    }
    Do $$$AssertTrue('##class(%Regex.Matcher).%New(tLock, tApply).Locate(), "Apply and its callees take no lock")
    Set tPlan = ##class(OcuRush.Test.Reset).WithCallees(tByName("Plan"), .tByName)
    Do $$$AssertTrue(tPlan [ "ListRecords", "the scan read Plan's code")
    Do $$$AssertTrue(tPlan '[ "..#GATEWAY", "Plan and its callees never reach the gateway's writes")
    Do $$$AssertTrue('##class(%Regex.Matcher).%New(tLock, tPlan).Locate(), "Plan and its callees take no lock")
}

}
