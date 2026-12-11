/// Pins Rush Week (Story 6.1, AD-4) on an installed instance whose active season is <b>fixture-3day</b>: the class makes <b>rush-week</b> active
/// (<method>OcuRush.Install.Installer.ActivateSeason</method> in replace mode, timed) and puts the fixture back after its last test, whatever the tests found. The season's
/// designed rows are loaded under <b>RW-</b> in the counts the design gives; every day-0 figure equals the kit's except the three the design lists; and a game played in this
/// process (the day step of <class>OcuRush.Test.AdvanceDouble</class>) bites: two to four trucks slip on every day, lots cross the expiry line on at least three days and each crossing part
/// keeps a good lot, no day raises a late truck, an expiring lot and damp air together, a damp sample reads at or above the threshold on at least one day, and over the week two parts fall
/// short of their need. The designed lots do not lengthen the shelf life of their parts. The production's scene and choice items have a job for each choice of the five days. It resets and plays a game, so it runs only on a throwaway stack, and alone (it changes the active season).
Class OcuRush.Test.RushWeek Extends OcuRush.Test.GameCase
{

/// The id of the season the tests play.
Parameter ACTIVE = "rush-week";

/// The class whose <b>Now</b> is the elapsed-time counter, read by name (AD-19: a call timing).
Parameter COUNTER = "OcuRush.Engine.Advance";

/// The most seconds the activation may take (AD-17).
Parameter ACTIVATIONSECONDS = 30;

/// The seconds <method>OnBeforeAllTests</method> took to activate the season.
Property Seconds As %Numeric;

/// The text the activation printed.
Property Printed As %String(MAXLEN = 100000);

/// Needs the fixture, intact; makes Rush Week active in replace mode (timed) and starts a new game on it. When that fails, the fixture is put back before the error is returned,
/// because the manager does not run <method>OnAfterAllTests</method> after a start that failed.
Method OnBeforeAllTests() As %Status
{
    Set tSC = ##super()
    If $$$ISERR(tSC) Return tSC
    Set tStart = $ClassMethod(..#COUNTER, "Now")
    Set tSC = ..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#ACTIVE, "", 1)
    Set ..Seconds = +$FNumber($ClassMethod(..#COUNTER, "Now") - tStart, "", 1), ..Printed = tText
    If $$$ISOK(tSC) Set tSC = ..CallText("OcuRush.Install.Installer", "StepNewGame", .tGame, "", "")
    If $$$ISERR(tSC) {
        Do ..RestoreFixture()
        Return tSC
    }
    Return $$$OK
}

/// Puts the fixture back (<method>OcuRush.Test.GameCase.RestoreFixture</method>: the installed content loaded again, the fixture checked) and returns its status, then the base class's.
Method OnAfterAllTests() As %Status
{
    Set tSC = ..RestoreFixture()
    Return $$$ADDSC(tSC, ##super())
}

/// The generated rows of each table as <b>table=n;</b> in table order, from <var>counts</var> (subscripted by table name).
ClassMethod Text(ByRef counts) As %String
{
    Set tText = "", tTable = ""
    For {
        Set tTable = $Order(counts(tTable), 1, tCount)
        Quit:tTable=""
        If tCount > 0 Set tText = tText _ tTable _ "=" _ tCount _ ";"
    }
    Return tText
}

/// The uids of the rows of <var>table</var> that start <b>RW-</b>, joined with commas, in uid order.
ClassMethod Uids(table As %String) As %String
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).KitTableUids(table, "RW-", .tUids))
    Set tText = "", tIter = tUids.%GetIterator()
    While tIter.%GetNext(, .tUid) {
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tUid
    }
    Return tText
}

/// The activation took at most 30 seconds and printed a <b>Season:</b> line for the 20 generated rows; the record names <b>rush-week</b> with the prefix <b>RW</b> and the source of the
/// content it was loaded from; the season's rows are in the six tables in the counts the design gives, each uid starts <b>RW-</b> and has the layout of its row, and the kit's rows still
/// equal the manifest's; the designed truck is a shipment in transit of its supplier to the warehouse, due on its day.
Method TestRushWeekActivatesItsGeneratedRows()
{
    Do $$$AssertTrue(..Seconds <= ..#ACTIVATIONSECONDS, "the activation took at most " _ ..#ACTIVATIONSECONDS _ " seconds: " _ ..Seconds)
    Do $$$AssertTrue(..Printed [ "Season: rush-week active; loaded 20 generated rows (", "the Season: line says 20 rows were loaded")
    Do $$$AssertEquals(##class(OcuRush.Season.Active).Id() _ "|" _ ##class(OcuRush.Season.Active).Prefix(), "rush-week|RW", "the record names the season and its prefix")
    Do $$$AssertEquals($ListLength(##class(OcuRush.Season.Active).Source()), 2, "the record holds the source of the content: the folder's hash and the inputs'")
    Kill tGenerated
    Do ##class(OcuRush.Season.Active).Generated(.tGenerated)
    Set tWant = "SC_Data.DemandPlan=2;SC_Data.ProductInventory=2;SC_Data.PurchaseOrder=4;SC_Data.PurchaseOrderLine=4;SC_Data.SupplyShipment=4;SC_Data.SupplyShipmentLine=4;"
    Do $$$AssertEquals(..Text(.tGenerated), tWant, "the record holds the generated counts")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).KitTableCounts(##class(OcuRush.Install.Kit).Tables(), .tHeld, "", "RW-"), "the season's rows are counted")
    Do $$$AssertEquals(..Text(.tHeld), tWant, "the kit tables hold exactly those rows under RW-")
    Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).CheckSeasonCounts("RW", .tGenerated), "the counts check passes")
    Do $$$AssertStatusOK(##class(OcuRush.Install.Kit).CheckCounts(), "the kit rows equal the manifest's counts")
    Do $$$AssertEquals(..Uids("SC_Data.DemandPlan"), "RW-DP-001,RW-DP-002", "the two firm orders")
    Do $$$AssertEquals(..Uids("SC_Data.ProductInventory"), "RW-LOT-001,RW-LOT-002", "the two lots")
    Do $$$AssertEquals(..Uids("SC_Data.PurchaseOrder"), "RW-PO-001,RW-PO-002,RW-PO-003,RW-PO-004", "the four orders")
    Do $$$AssertEquals(..Uids("SC_Data.PurchaseOrderLine"), "RW-PO-001-10,RW-PO-002-10,RW-PO-003-10,RW-PO-004-10", "the four order lines")
    Do $$$AssertEquals(..Uids("SC_Data.SupplyShipment"), "RW-SS-001,RW-SS-002,RW-SS-003,RW-SS-004", "the four trucks")
    Do $$$AssertEquals(..Uids("SC_Data.SupplyShipmentLine"), "RW-SS-001-10,RW-SS-002-10,RW-SS-003-10,RW-SS-004-10", "the four truck lines")
    Set tSC = ##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", "RW-SS-001", .tTruck)
    Do $$$AssertStatusOK(tSC, "the first designed truck is read")
    If $$$ISERR(tSC) Return
    Do $$$AssertEquals(tTruck.supplierId _ "|" _ tTruck.destinationLocationId _ "|" _ $ZConvert(tTruck.status, "L"), "SUP-0002|LOC-WARE-001|shipped", "it is a shipment of its supplier to the warehouse, in transit")
    Do $$$AssertEquals($Extract(tTruck.estimatedTimeOfArrival, 1, 10), "2026-12-15", "it is due on Tuesday")
    Do $$$AssertEquals(tTruck.lineItems.%Size() _ "|" _ tTruck.lineItems.%Get(0).productId _ "|" _ tTruck.lineItems.%Get(0).quantityShipped, "1|PART008|300", "it carries 300 units of PART008 on one line")
}

/// Every day-0 figure of the vocabulary equals the kit's except the three the design lists, which move as the design says: the stock is 123333 units in 122 lots, because the two designed
/// lots stand in stock, and the share of units that expire within 21 days is 52.4 percent, where the kit's is 52.6; the expired figures, the next lots and the suppliers' counts are the
/// kit's.
Method TestDayZeroEqualsTheKitButTheListedExceptions()
{
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the accepted copy is read")
    Set tReference = ##class(OcuRush.Test.SeasonActivation).ReferenceFigures(tSeason.dayZero)
    Set tFigures = ##class(OcuRush.Test.SeasonActivation).DayZeroFigures()
    Set tListed = ##class(OcuRush.Test.SeasonActivation).Listed(tSeason)
    Do $$$AssertEquals(tListed.%ToJSON(), "[""units"",""lots"",""expiringShare""]", "the design lists the three figures")
    Do $$$AssertEquals(##class(OcuRush.Test.SeasonActivation).Unlisted(tReference, tFigures, tListed), "", "no other figure moved, and each listed one did")
    Do $$$AssertEquals(tFigures.units _ "|" _ tFigures.lots _ "|" _ tFigures.expiringShare, "123333|122|52.4", "the stock with the two lots is 123333 units in 122 lots, and 52.4 percent expire within 21 days")
    Do $$$AssertEquals(tReference.units _ "|" _ tReference.lots _ "|" _ tReference.expiringShare, "122783|120|52.6", "the kit's own are 122783, 120 and 52.6")
    Do $$$AssertEquals(tFigures.expiringLots _ "|" _ tFigures.expiringUnits _ "|" _ tFigures.expiredLots _ "|" _ tFigures.expiredUnits, "54|64569|8|5091", "the lots that expire within 21 days and those expired are the kit's")
    Do $$$AssertEquals(tFigures.items, 16, "the items are the kit's 16")
}

/// The two designed lots do not lengthen the shelf life of their parts: <method>OcuRush.Engine.World.ShelfLife</method> over the stock as it stands (the kit's lots and the season's) gives the same
/// object as over the kit's lots alone, because no designed lot expires after the kit's latest lot of its part.
Method TestTheDesignedLotsDoNotLengthenTheShelfLife()
{
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the accepted copy is read")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tStock, 1000), "the stock is read")
    If '$IsObject($Get(tStock)) Return
    Set tKit = [], tDesigned = 0, tIter = tStock.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        If $Extract(tLot.uid, 1, 3) = (tSeason.design.idPrefix _ "-") {
            Set tDesigned = tDesigned + 1
            Continue
        }
        Do tKit.%Push(tLot)
    }
    Do $$$AssertEquals(tDesigned, 2, "the stock holds the season's two lots")
    Set tAll = ##class(OcuRush.Engine.World).ShelfLife(tStock, tSeason.dayZero)
    Set tKitOnly = ##class(OcuRush.Engine.World).ShelfLife(tKit, tSeason.dayZero)
    Do $$$AssertEquals(tAll.%ToJSON(), tKitOnly.%ToJSON(), "the shelf life of every part is the kit's")
}

/// One game, played in this process, bites over its five days: on every day two to four trucks slip, and each slipped truck's supplier is under the threshold of 89; no day raises a late
/// truck, an expiring lot and damp air together; lots cross the expiry line on at least three days, and each crossing part has a good lot on the day, read as the play-through reads it; the
/// damp sample reads at or above the threshold of 88 on at least one day; and over the week at least two parts fall short of their need.
Method TestTheWeekBites()
{
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the accepted copy is read")
    Set tMin = tSeason.design.slipsPerDayMin, tMax = tSeason.design.slipsPerDayMax
    Do $$$AssertEquals(tMin _ " to " _ tMax, "2 to 4", "the design asks for two to four slips a day")
    Kill tShort
    Set tCrossingDays = 0, tDampDays = 0
    For tDay = 1:1:tSeason.days.Count() {
        Set tLabel = "day " _ tDay _ ": "
        Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceDouble).Advance(.tSummary), tLabel _ "the day advances")
        If '$IsObject($Get(tSummary)) || '$IsObject(tSummary.world) {
            Do $$$AssertTrue(0, tLabel _ "the advance gave a summary with a world")
            Return
        }
        Set tWorld = tSummary.world
        Do $$$AssertTrue((tWorld.slips.%Size() >= tMin) && (tWorld.slips.%Size() <= tMax), tLabel _ "two to four trucks slip: " _ tWorld.slips.%Size())
        Set tUnder = 0, tIter = tWorld.slips.%GetIterator()
        While tIter.%GetNext(, .tSlip) {
            If tSlip.value >= tSeason.rules.slip.threshold Set tUnder = tUnder + 1
        }
        Do $$$AssertEquals(tUnder, 0, tLabel _ "each slipped truck's supplier is under the threshold")
        Set tIter = tWorld.packing.%GetIterator()
        While tIter.%GetNext(, .tPack) {
            If tPack.shortfall > 0 Set tShort(tPack.productId) = ""
        }
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tStock, 1000, {"run": (tWorld.run)}))
        Set tCrossing = 0, tDamp = 0, tIter = tSummary.events.%GetIterator()
        Kill tKinds
        While tIter.%GetNext(, .tEvent) {
            Set tKinds(tEvent.kind) = ""
            If tEvent.kind = "humidity" Set tDamp = tDamp + (tEvent.facts.peak >= tEvent.facts.threshold)
            If tEvent.kind '= "expiry" Continue
            Set tLots = tEvent.facts.lots.%GetIterator()
            While tLots.%GetNext(, .tLot) {
                Set tCrossing = tCrossing + 1
                Do $$$AssertTrue($IsObject(##class(OcuRush.Engine.Lots).Next(tStock, tLot.item, tWorld.date)), tLabel _ "the crossing part " _ tLot.item _ " has a good lot")
            }
        }
        Do $$$AssertNotTrue($Data(tKinds("supplier")) && $Data(tKinds("expiry")) && $Data(tKinds("humidity")), tLabel _ "the day does not raise a late truck, an expiring lot and damp air together")
        Set tCrossingDays = tCrossingDays + (tCrossing > 0), tDampDays = tDampDays + (tDamp > 0)
    }
    Do $$$AssertTrue(tCrossingDays >= 3, "lots cross the expiry line on at least three days: " _ tCrossingDays)
    Do $$$AssertTrue(tDampDays >= 1, "the damp sample peaks at or above the threshold on at least one day: " _ tDampDays)
    Set tParts = 0, tPart = ""
    For {
        Set tPart = $Order(tShort(tPart))
        Quit:tPart=""
        Set tParts = tParts + 1
    }
    Do $$$AssertTrue(tParts >= 2, "over the week at least two parts fall short of their need: " _ tParts)
}

/// The scene item and <b>OcuRush Choice</b> of the saved production have a job for each choice of the week at machine pace, two scenes a day for each of the season's days. A choice holds
/// its job 5 s, and about 1 time in 16 for 10 s, and a machine plays the week in about 10 s, so the choices of up to five days are in flight together; with fewer jobs the click
/// that finds none waits for one, and clickToApplied passes its 1 s limit. The pool follows the season's <b>rules.maxScenesPerDay</b> (AD-15), so the season's cap
/// is what this pins.
Method TestTheProductionHasAJobForEveryChoiceOfTheWeek()
{
    $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
    Set tChoices = 2 * tSeason.days.Count()
    Set tItems = ##class(OcuRush.Product.Production).ProductionItems()
    For tName = "OcuRush Scene", "OcuRush Choice" {
        Set tPool = "", tIter = tItems.%GetIterator()
        While tIter.%GetNext(, .tEntry) {
            If tEntry.name = tName Set tPool = tEntry.poolSize
        }
        Do $$$AssertTrue((tPool '= "") && (tPool >= tChoices), tName _ " has a job for each of the " _ tChoices _ " choices of the week: " _ tPool)
    }
}

}
