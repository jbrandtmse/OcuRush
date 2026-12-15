/// Pins Gingerbread Week (Story 11.1c, AD-4) on an installed instance whose active season is <b>fixture-3day</b>: the class makes <b>gingerbread-week</b> active
/// (<method>OcuRush.Install.Installer.ActivateSeason</method> in replace mode, timed) and puts the fixture back after its last test, whatever the tests found. The season's
/// designed rows are loaded under <b>GW-</b> in the counts the design gives; every day-0 figure equals the kit's, because the design adds no lot and lists no exception; and a game played in this
/// process (the day step of <class>OcuRush.Test.AdvanceDouble</class>) bites: the named trucks of Cocoa Ridge slip on their days, each under the threshold, lots cross the expiry line on three days and each
/// crossing part keeps a good lot, damp air comes on the first day and the last and not between, each day raises two of the three kinds of scene, and over the four days two parts fall short of their need, one of them
/// <b>PART001</b> or <b>PART005</b>. The production's scene and choice items have a job for each choice of the four days. It resets and plays a game, so it runs only on a throwaway stack, and alone (it changes the active season).
Class OcuRush.Test.GingerbreadWeek Extends OcuRush.Test.GameCase
{

/// The id of the season the tests play.
Parameter ACTIVE = "gingerbread-week";

/// The class whose <b>Now</b> is the elapsed-time counter, read by name (AD-19: a call timing).
Parameter COUNTER = "OcuRush.Engine.Advance";

/// The most seconds the activation may take (AD-17).
Parameter ACTIVATIONSECONDS = 30;

/// The seconds <method>OnBeforeAllTests</method> took to activate the season.
Property Seconds As %Numeric;

/// The text the activation printed.
Property Printed As %String(MAXLEN = 100000);

/// Needs the fixture, intact; makes Gingerbread Week active in replace mode (timed) and starts a new game on it. When that fails, the fixture is put back before the error is returned,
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

/// The highest humidity, in percent, that the sample <var>sample</var> of <var>season</var> (the accepted copy, whose <b>sampleObjects</b> the loader filled) gives at any hour.
ClassMethod Peak(season As OcuRush.Content.Season, sample As %String) As %Integer
{
    Set tPeriods = season.sampleObjects.GetAt(sample).properties.periods, tPeak = 0
    For i = 1:1:tPeriods.Count() {
        If tPeriods.GetAt(i).relativeHumidity.value > tPeak Set tPeak = tPeriods.GetAt(i).relativeHumidity.value
    }
    Return tPeak
}

/// The activation took at most 30 seconds and printed a <b>Season:</b> line for the 6 generated rows; the record names <b>gingerbread-week</b> with the prefix <b>GW</b> and the source of the
/// content it was loaded from; the season's rows are in five tables in the counts the design gives, each uid starts <b>GW-</b> and has the layout of its row, and the kit's rows still
/// equal the manifest's; the designed truck is a shipment in transit of Cocoa Ridge to the warehouse, due on Thursday.
Method TestGingerbreadWeekActivatesItsGeneratedRows()
{
    Do $$$AssertTrue(..Seconds <= ..#ACTIVATIONSECONDS, "the activation took at most " _ ..#ACTIVATIONSECONDS _ " seconds: " _ ..Seconds)
    Do $$$AssertTrue(..Printed [ "Season: gingerbread-week active; loaded 6 generated rows (", "the Season: line says 6 rows were loaded")
    Do $$$AssertEquals(##class(OcuRush.Season.Active).Id() _ "|" _ ##class(OcuRush.Season.Active).Prefix(), "gingerbread-week|GW", "the record names the season and its prefix")
    Do $$$AssertEquals($ListLength(##class(OcuRush.Season.Active).Source()), 2, "the record holds the source of the content: the folder's hash and the inputs'")
    Kill tGenerated
    Do ##class(OcuRush.Season.Active).Generated(.tGenerated)
    Set tWant = "SC_Data.DemandPlan=2;SC_Data.PurchaseOrder=1;SC_Data.PurchaseOrderLine=1;SC_Data.SupplyShipment=1;SC_Data.SupplyShipmentLine=1;"
    Do $$$AssertEquals(##class(OcuRush.Test.RushWeek).Text(.tGenerated), tWant, "the record holds the generated counts")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).KitTableCounts(##class(OcuRush.Install.Kit).Tables(), .tHeld, "", "GW-"), "the season's rows are counted")
    Do $$$AssertEquals(##class(OcuRush.Test.RushWeek).Text(.tHeld), tWant, "the kit tables hold exactly those rows under GW-")
    Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).CheckSeasonCounts("GW", .tGenerated), "the counts check passes")
    Do $$$AssertStatusOK(##class(OcuRush.Install.Kit).CheckCounts(), "the kit rows equal the manifest's counts")
    Do $$$AssertEquals(##class(OcuRush.Test.RushWeek).Uids("SC_Data.DemandPlan", "GW-"), "GW-DP-001,GW-DP-002", "the two firm orders")
    Do $$$AssertEquals(##class(OcuRush.Test.RushWeek).Uids("SC_Data.PurchaseOrder", "GW-"), "GW-PO-001", "the order of the truck")
    Do $$$AssertEquals(##class(OcuRush.Test.RushWeek).Uids("SC_Data.PurchaseOrderLine", "GW-"), "GW-PO-001-10", "the order line of the truck")
    Do $$$AssertEquals(##class(OcuRush.Test.RushWeek).Uids("SC_Data.SupplyShipment", "GW-"), "GW-SS-001", "the truck")
    Do $$$AssertEquals(##class(OcuRush.Test.RushWeek).Uids("SC_Data.SupplyShipmentLine", "GW-"), "GW-SS-001-10", "the truck line")
    Do $$$AssertEquals(##class(OcuRush.Test.RushWeek).Uids("SC_Data.ProductInventory", "GW-"), "", "the season adds no lot")
    Set tSC = ##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", "GW-SS-001", .tTruck)
    Do $$$AssertStatusOK(tSC, "the designed truck is read")
    If $$$ISERR(tSC) Return
    Do $$$AssertEquals(tTruck.supplierId _ "|" _ tTruck.destinationLocationId _ "|" _ $ZConvert(tTruck.status, "L"), "SUP-0003|LOC-WARE-001|shipped", "it is a shipment of its supplier to the warehouse, in transit")
    Do $$$AssertEquals($Extract(tTruck.estimatedTimeOfArrival, 1, 10), "2026-12-17", "it is due on Thursday")
    Do $$$AssertEquals(tTruck.lineItems.%Size() _ "|" _ tTruck.lineItems.%Get(0).productId _ "|" _ tTruck.lineItems.%Get(0).quantityShipped, "1|PART005|400", "it carries 400 units of PART005 on one line")
}

/// Every day-0 figure of the vocabulary equals the kit's, with no exception listed: the stock is 122783 units in 120 lots, 52.6 percent of the units expire within 21 days, and the expired figures, the next lots and the
/// suppliers' counts are the kit's.
Method TestDayZeroEqualsTheKit()
{
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the accepted copy is read")
    Set tReference = ##class(OcuRush.Test.SeasonActivation).ReferenceFigures(tSeason.dayZero)
    Set tFigures = ##class(OcuRush.Test.SeasonActivation).DayZeroFigures()
    Set tListed = ##class(OcuRush.Test.SeasonActivation).Listed(tSeason)
    Do $$$AssertEquals(tListed.%ToJSON(), "[]", "the design lists no figure")
    Do $$$AssertEquals(##class(OcuRush.Test.SeasonActivation).Unlisted(tReference, tFigures, tListed), "", "no figure moved")
    Do $$$AssertEquals(tFigures.units _ "|" _ tFigures.lots _ "|" _ tFigures.expiringShare, "122783|120|52.6", "the stock is the kit's 122783 units in 120 lots, and 52.6 percent expire within 21 days")
    Do $$$AssertEquals(tFigures.expiringLots _ "|" _ tFigures.expiringUnits _ "|" _ tFigures.expiredLots _ "|" _ tFigures.expiredUnits, "54|64569|8|5091", "the lots that expire within 21 days and those expired are the kit's")
    Do $$$AssertEquals(tFigures.items, 16, "the items are the kit's 16")
}

/// One game, played in this process, bites over its four days (the two firm orders of 1200 units each are what runs the parts short): the trucks that slip, by uid, are none on day 1, the two named trucks due on day 2 on day 2, the one due on day 3 on day 3 and the designed truck on day 4,
/// each slipped truck's supplier is under the threshold of 89; each day raises the kinds the design plans (day 1 expiry and damp air, days 2 and 3 a late truck and expiry, day 4 a late truck and damp air), so no day
/// raises all three; the recorded sample of a damp day peaks at or above the humidity line and that of a dry day under it; each part of an expiry scene has a good lot on the day, read as the play-through reads it;
/// and over the four days at least two parts fall short of their need, one of them PART001 or PART005.
Method TestTheWeekBites()
{
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the accepted copy is read")
    Set tLine = tSeason.rules.humidity.threshold
    Set tWantSlips(1) = "", tWantSlips(2) = "822ba292-11dc-4e01-a12c-ea9845c23082,99571a54-2447-4517-bc51-04cd31d803c3", tWantSlips(3) = "134ab82d-db77-45ec-9a0f-82aed5a5c664", tWantSlips(4) = "GW-SS-001"
    Set tWantKinds(1) = "expiry,humidity", tWantKinds(2) = "expiry,supplier", tWantKinds(3) = "expiry,supplier", tWantKinds(4) = "humidity,supplier"
    Set tWantDamp(1) = 1, tWantDamp(2) = 0, tWantDamp(3) = 0, tWantDamp(4) = 1
    Do $$$AssertEquals(tSeason.days.Count(), 4, "the season has four days")
    Do $$$AssertEquals(tSeason.design.forecasts.GetAt(1).quantity _ "|" _ tSeason.design.forecasts.GetAt(2).quantity _ "|" _ tSeason.design.trucks.GetAt(1).quantity, "1200|1200|400", "the two firm orders are 1200 units each and the designed truck carries 400")
    Kill tShort
    For tDay = 1:1:tSeason.days.Count() {
        Set tLabel = "day " _ tDay _ ": "
        Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceDouble).Advance(.tSummary), tLabel _ "the day advances")
        If '$IsObject($Get(tSummary)) || '$IsObject(tSummary.world) {
            Do $$$AssertTrue(0, tLabel _ "the advance gave a summary with a world")
            Return
        }
        Set tWorld = tSummary.world
        Set tUids = "", tNotUnder = 0, tIter = tWorld.slips.%GetIterator()
        While tIter.%GetNext(, .tSlip) {
            Set tUids = tUids _ $Select(tUids = "": "", 1: ",") _ tSlip.uid
            If tSlip.value >= tSeason.rules.slip.threshold Set tNotUnder = tNotUnder + 1
        }
        Do $$$AssertEquals(tUids, tWantSlips(tDay), tLabel _ "the trucks that slip")
        Do $$$AssertEquals(tNotUnder, 0, tLabel _ "no slipped truck's supplier is at or above the threshold")
        Set tIter = tWorld.packing.%GetIterator()
        While tIter.%GetNext(, .tPack) {
            If tPack.shortfall > 0 Set tShort(tPack.productId) = ""
        }
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tStock, 1000, {"run": (tWorld.run)}))
        Kill tKinds
        Set tDamp = 0, tIter = tSummary.events.%GetIterator()
        While tIter.%GetNext(, .tEvent) {
            Set tKinds(tEvent.kind) = ""
            If tEvent.kind = "humidity" Set tDamp = tDamp + (tEvent.facts.peak >= tEvent.facts.threshold)
            If tEvent.kind '= "expiry" Continue
            Set tLots = tEvent.facts.lots.%GetIterator()
            While tLots.%GetNext(, .tLot) {
                Do $$$AssertTrue($IsObject(##class(OcuRush.Engine.Lots).Next(tStock, tLot.item, tWorld.date)), tLabel _ "the crossing part " _ tLot.item _ " has a good lot")
            }
        }
        Set tRaised = "", tKind = ""
        For {
            Set tKind = $Order(tKinds(tKind))
            Quit:tKind=""
            Set tRaised = tRaised _ $Select(tRaised = "": "", 1: ",") _ tKind
        }
        Do $$$AssertEquals(tRaised, tWantKinds(tDay), tLabel _ "the day raises its planned kinds")
        Do $$$AssertEquals(tDamp > 0, tWantDamp(tDay), tLabel _ "damp air comes on this day or does not")
        Set tPeak = ..Peak(tSeason, tSeason.design.weather.GetAt(tDay).sample)
        Do $$$AssertEquals(tPeak >= tLine, tWantDamp(tDay), tLabel _ "the recorded sample peaks at " _ tPeak _ ", at or above the line of " _ tLine _ " on a damp day and under it on a dry one")
    }
    Set tParts = 0, tPart = ""
    For {
        Set tPart = $Order(tShort(tPart))
        Quit:tPart=""
        Set tParts = tParts + 1
    }
    Do $$$AssertTrue(tParts >= 2, "over the four days at least two parts fall short of their need: " _ tParts)
    Do $$$AssertTrue($Data(tShort("PART001")) || $Data(tShort("PART005")), "one of them is PART001 or PART005")
}

/// The scene item and <b>OcuRush Choice</b> of the saved production have a job for each choice of the season at machine pace, two scenes a day for each of the season's days. The pool follows the season's
/// <b>rules.maxScenesPerDay</b> (AD-15), so the season's cap is what this pins. Each pool is read with <method>OcuRush.Test.SeasonReload.PoolOf</method>.
Method TestTheProductionHasAJobForEveryChoiceOfTheWeek()
{
    $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
    Set tChoices = 2 * tSeason.days.Count()
    For tName = "OcuRush Scene", "OcuRush Choice" {
        Set tPool = ##class(OcuRush.Test.SeasonReload).PoolOf(tName)
        Do $$$AssertTrue((tPool '= "") && (tPool >= tChoices), tName _ " has a job for each of the " _ tChoices _ " choices of the season: " _ tPool)
    }
}

}
