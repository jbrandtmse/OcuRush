/// Pins the supplier on-time KPI of task 1 (Story 3.1, AD-14) on an installed instance whose active season is <b>fixture-3day</b>: the
/// product holds the KPI <b>OcuRushSupplierOnTime</b> as <class>OcuRush.Install.KpiDefinitions</class> lists it and a second
/// <method>OcuRush.Install.Installer.EnsureKpis</method> changes nothing; the KPI answers every supplier with a non-zero denominator at
/// day 0; as the fixture's days advance in-process each supplier's counts equal day 0 plus the trucks it landed, a truck counted on time
/// when it arrived no more than 8 hours after the time requested; and an advance by the player over real HTTP lands the trucks through
/// the engine role's grants and leaves the request's roles as they were. Each test starts from a reset game and leaves one, with the KPI's
/// stored definition as the list gives it.
Class OcuRush.Test.SupplierOnTime Extends OcuRush.Test.ApiCase
{

/// The seconds a truck may arrive after the time requested and still count as on time.
Parameter ONTIMESECONDS = 28800;

/// The number of trucks in transit after each of the fixture's days.
Parameter INTRANSIT = "21,14,8";

/// The seconds from 1840-12-31 of the ISO 8601 UTC time <var>iso</var> (<b>YYYY-MM-DDTHH:MM:SSZ</b>).
ClassMethod Seconds(iso As %String) As %Integer
{
    Return ($ZDateH($Extract(iso, 1, 10), 3) * 86400) + $ZTimeH($Extract(iso, 12, 19), 1)
}

/// The name of each supplier, by its uid, as a dynamic object.
ClassMethod SupplierNames() As %DynamicObject
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("suppliers", .tRows))
    Set tNames = {}
    Set tIter = tRows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Do tNames.%Set(tRow.uid, tRow.name)
    }
    Return tNames
}

/// The trucks in transit as the data API lists them (the <b>Shipped</b> filter), a dynamic array (<method>OcuRush.Test.World.InTransit</method>).
ClassMethod InTransit() As %DynamicArray
{
    Return ##class(OcuRush.Test.World).InTransit()
}

/// Puts the definition the product stores for the KPI back as <class>OcuRush.Install.KpiDefinitions</class> lists it.
ClassMethod PutTheKpiBack() As %Status
{
    Return ##class(OcuRush.Product.Issues).EnsureKpiDefinition(##class(OcuRush.Install.KpiDefinitions).ForTask(##class(OcuRush.Engine.Suppliers).#TASK), .tChange)
}

/// Puts the stored KPI definition back (<method>PutTheKpiBack</method>), also after a failed test, then the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    Return $$$ADDSC(..PutTheKpiBack(), ##super(testname))
}

/// The sum of the delivered counts of <var>shares</var> (<method>OcuRush.Engine.Suppliers.OnTime</method>'s answer).
ClassMethod Delivered(shares As %DynamicObject) As %Integer
{
    Set tTotal = 0
    Set tIter = shares.%GetIterator()
    While tIter.%GetNext(, .tShare) {
        Set tTotal = tTotal + tShare.delivered
    }
    Return tTotal
}

/// The definition the product holds is the one <class>OcuRush.Install.KpiDefinitions</class> lists for the task, a drifted stored
/// definition is put back by <method>OcuRush.Install.Installer.EnsureKpis</method>, and a second run writes nothing to the definitions; the KPI read by supplier answers OK with the
/// six suppliers of the kit, each with a non-zero delivered count, and the read with no dimension answers the one entry labeled <b>kpi</b>.
Method TestTheKpiIsDefinedAndAnswersEverySupplier()
{
    Do ..MarkCallLog()
    Set tWant = ##class(OcuRush.Install.KpiDefinitions).ForTask("supplier-on-time")
    Do $$$AssertTrue($IsObject(tWant), "the list holds the task's KPI")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).EnsureKpiDefinition(tWant, .tChange), "the definition is made sure")
    Do $$$AssertEquals(tChange, "unchanged", "the product holds the definition as the list gives it")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the accepted copy is read")
    Set tDrifted = {}.%FromJSON(tWant.%ToJSON())
    Set tDrifted.description = "drifted"
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).EnsureKpiDefinition(tDrifted, .tChange), "the stored definition is drifted")
    Do $$$AssertEquals(tChange, "updated", "the drift is stored")
    Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).EnsureKpis(tSeason), "the KPIs are made sure by the installer step")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).EnsureKpiDefinition(tWant, .tChange), "the definition is read again")
    Do $$$AssertEquals(tChange, "unchanged", "the installer step put the KPI back as the list gives it")
    Set tEarlier = ..CallLogRowsSince().%Size()
    Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).EnsureKpis(tSeason), "the KPIs are made sure a second time")
    Set tWrites = 0
    Set tIter = ..CallLogRowsSince().%GetIterator()
    While tIter.%GetNext(.tIndex, .tId) {
        If tIndex < tEarlier Continue
        Set tCall = ##class(OcuRush.Store.CallLog).%OpenId(tId)
        If ((tCall.Method = "POST") || (tCall.Method = "PUT")) && (tCall.Path [ "kpi/definitions") Set tWrites = tWrites + 1
    }
    Do $$$AssertEquals(tWrites, 0, "the second run sent nothing to the definitions")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).KpiValues(tWant.name, "supplier", .tExpanded), "the expanded read answers")
    Do $$$AssertEquals($Select($IsObject($Get(tExpanded)): tExpanded.%Size(), 1: -1), 6, "with the six suppliers")
    Set tEmpty = 0
    If $IsObject($Get(tExpanded)) {
        Set tIter = tExpanded.%GetIterator()
        While tIter.%GetNext(, .tEntry) {
            If +tEntry.details.baseValue < 1 Set tEmpty = tEmpty + 1
        }
    }
    Do $$$AssertEquals(tEmpty, 0, "each with a delivered count above 0")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).KpiValues(tWant.name, "", .tPlain), "the unexpanded read answers")
    Do $$$AssertEquals($Select($IsObject($Get(tPlain)): tPlain.%Size() _ "|" _ tPlain.%Get(0).label, 1: ""), "1|kpi", "with the one entry labeled kpi")
}

/// The shares by supplier uid are the shares by name: six entries keyed <b>SUP-0001</b> to <b>SUP-0006</b> in that order, each with the name the product's supplier
/// record gives its uid and the value, on-time count and delivered count of <method>OcuRush.Engine.Suppliers.OnTime</method> for that name. A label of
/// no supplier, or of two, is refused (<method>OcuRush.Engine.Suppliers.KeyByUid</method>).
Method TestTheSharesByIdNameEverySupplier()
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tByName), "the shares by name are read")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTimeById(.tById), "the shares by uid are read")
    If '$IsObject($Get(tById)) || '$IsObject($Get(tByName)) Return
    Set tNames = ..SupplierNames()
    Set tKeys = "", tWrong = 0
    Set tIter = tById.%GetIterator()
    While tIter.%GetNext(.tUid, .tShare) {
        Set tKeys = tKeys _ $Select(tKeys = "": "", 1: ",") _ tUid
        If tShare.name '= tNames.%Get(tUid) Set tWrong = tWrong + 1 Continue
        Set tSame = tByName.%Get(tShare.name)
        If '$IsObject(tSame) || (tSame.value '= tShare.value) || (tSame.onTime '= tShare.onTime) || (tSame.delivered '= tShare.delivered) Set tWrong = tWrong + 1
    }
    Do $$$AssertEquals(tKeys, "SUP-0001,SUP-0002,SUP-0003,SUP-0004,SUP-0005,SUP-0006", "the six suppliers are keyed by uid, in order")
    Do $$$AssertEquals(tWrong, 0, "each entry has its supplier's name and the counts of the share by name")
    Do $$$AssertEquals(tById.%Size(), tByName.%Size(), "no supplier is left out")
    Set tShare = {"value": 80, "onTime": 4, "delivered": 5}
    Set tSuppliers = [{"uid": "S-1", "name": "Alpha"}, {"uid": "S-2", "name": "Beta"}]
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).KeyByUid({"Beta": (tShare)}, tSuppliers, .tKeyed), "a label that names one supplier is keyed")
    Do $$$AssertEquals($IsObject(tKeyed) && (tKeyed.%Size() = 1) && $IsObject(tKeyed.%Get("S-2")) && (tKeyed.%Get("S-2").name = "Beta"), 1, "by that supplier's uid, and no other supplier has a key")
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Suppliers).KeyByUid({"Gamma": (tShare)}, tSuppliers, .tNone), "a label that names no supplier is refused")
    Do $$$AssertEquals(tNone, "", "with no shares")
    Set tTwice = [{"uid": "S-1", "name": "Alpha"}, {"uid": "S-3", "name": "Alpha"}]
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Suppliers).KeyByUid({"Alpha": (tShare)}, tTwice, .tAmbiguous), "a label that names two suppliers is refused")
    Do $$$AssertEquals(tAmbiguous, "", "with no shares")
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Suppliers).KeyByUid({"Alpha": (tShare)}, [], .tNoRecords), "an empty list of supplier records is refused, so a supplier read that came back empty cannot pass as no share")
    Do $$$AssertEquals(tNoRecords, "", "with no shares")
}

/// As the fixture's days 1 to 3 advance in-process (the double settles each day's scene at once), 89, 7 and 6 trucks land, 21, 14 and 8
/// stay in transit (the season's slip rule holds two named trucks back: <class>OcuRush.Test.Slip</class>), and each supplier's on-time and delivered counts equal day 0 plus the trucks it landed so far, a truck on time
/// when its arrival is at most 8 hours after the time requested. Each day changes the counts of at least one supplier, and day 1
/// changes at least one share.
Method TestTheSharesMoveAsTrucksLandOverTheFixture()
{
    Set tNames = ..SupplierNames()
    Kill tRequested
    Set tIter = ..InTransit().%GetIterator()
    While tIter.%GetNext(, .tTruck) {
        Set tRequested(tTruck.uid) = ..Seconds(tTruck.requestedTimeOfArrival)
    }
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tDayZero), "day 0 is read")
    Set tIter = tDayZero.%GetIterator()
    While tIter.%GetNext(.tName, .tShare) {
        Set tOn(tName) = tShare.onTime, tDelivered(tName) = tShare.delivered
    }
    Set tPrevious = tDayZero.%ToJSON()
    Set tLanded = $ListBuild(89, 7, 6), tLeft = $ListFromString(..#INTRANSIT)
    Set tShareMoved = 0
    For tDay = 1:1:3 {
        Do $$$AssertStatusOK(##class(OcuRush.Test.AdvanceDouble).Advance(.tSummary), "day " _ tDay _ " advances")
        If '$IsObject($Get(tSummary)) Return
        Do $$$AssertEquals(tSummary.refusal, "", "day " _ tDay _ " is not refused")
        If '$$$AssertTrue($IsObject(tSummary.world), "day " _ tDay _ " answers its world") Return
        Set tArrivals = tSummary.world.arrivals
        Do $$$AssertEquals(tArrivals.%Size(), $List(tLanded, tDay), "day " _ tDay _ " lands " _ $List(tLanded, tDay) _ " trucks")
        Set tIter = tArrivals.%GetIterator()
        While tIter.%GetNext(, .tArrival) {
            Set tName = tNames.%Get(tArrival.supplierId)
            Set tDelivered(tName) = tDelivered(tName) + 1
            If ..Seconds(tArrival.arrivedAt) <= (tRequested(tArrival.uid) + ..#ONTIMESECONDS) Set tOn(tName) = tOn(tName) + 1
        }
        Do $$$AssertEquals(..InTransit().%Size(), $List(tLeft, tDay), "after day " _ tDay _ " " _ $List(tLeft, tDay) _ " trucks are in transit")
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tNow), "day " _ tDay _ " is read")
        If '$IsObject($Get(tNow)) Return
        Set tWrong = 0
        Set tIter = tNow.%GetIterator()
        While tIter.%GetNext(.tName, .tShare) {
            If (tShare.onTime '= tOn(tName)) || (tShare.delivered '= tDelivered(tName)) Set tWrong = tWrong + 1
        }
        Do $$$AssertEquals(tWrong, 0, "after day " _ tDay _ " every supplier's counts are day 0 plus its landed trucks")
        Do $$$AssertEquals(tNow.%Size(), tDayZero.%Size(), "every supplier is still answered")
        Do $$$AssertTrue(..CountsOf(tNow) '= ..CountsOf(tDayZero), "the counts moved since day 0")
        Do $$$AssertTrue(tNow.%ToJSON() '= tPrevious, "day " _ tDay _ " changed the counts of at least one supplier")
        If tDay = 1 Set tShareMoved = (..ValuesOf(tNow) '= ..ValuesOf(tDayZero))
        Set tPrevious = tNow.%ToJSON()
    }
    Do $$$AssertTrue(tShareMoved, "day 1 moved at least one share")
}

/// The counts of <var>shares</var> as text, one <b>onTime/delivered</b> pair per supplier.
ClassMethod CountsOf(shares As %DynamicObject) As %String
{
    Set tText = "", tIter = shares.%GetIterator()
    While tIter.%GetNext(.tName, .tShare) {
        Set tText = tText _ tName _ " " _ tShare.onTime _ "/" _ tShare.delivered _ ";"
    }
    Return tText
}

/// The values of <var>shares</var> as text, one per supplier.
ClassMethod ValuesOf(shares As %DynamicObject) As %String
{
    Set tText = "", tIter = shares.%GetIterator()
    While tIter.%GetNext(.tName, .tShare) {
        Set tText = tText _ tName _ " " _ tShare.value _ ";"
    }
    Return tText
}

/// A player's <b>POST /day/advance</b> over real HTTP, as the unprivileged web user, answers 200 and lands the 89 trucks of day 1 (the
/// total delivered count of the suppliers goes from 1,667 to 1,756). After a reset, an advance by a request under an application set up like
/// <b>/ocurush/api</b> lands them again, and that request's roles after the call are the roles before it.
Method TestAnAdvanceByThePlayerLandsTheTrucks()
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tBefore), "day 0 is read")
    Do $$$AssertEquals(..Delivered(tBefore), 1667, "the suppliers have 1,667 delivered trucks at day 0")
    Do $$$AssertEquals(..AdvanceDay(.tAdvance), 200, "the player's advance is answered 200")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tAfter), "day 1 is read")
    Do $$$AssertEquals(..Delivered(tAfter), 1756, "the suppliers have 1,756 delivered trucks after day 1")
    Do $$$AssertEquals(..InTransit().%Size(), 21, "21 trucks are still in transit")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the game is reset")
    Do $$$AssertEquals(..InTransit().%Size(), 110, "every truck is in transit again")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged), "the probe application is made like /ocurush/api")
    Set tStatus = ..Request("GET", ..#PROBEAPP _ "/engine/advance", .tAnswer, , , 60)
    Do $$$AssertEquals(tStatus, 200, "the probe is answered 200")
    Do $$$AssertTrue($IsObject(tAnswer) && tAnswer.ok && (tAnswer.refusal = ""), "the day was advanced under the request")
    If '$IsObject(tAnswer) Return
    Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "its roles after the call are the roles before")
    Do $$$AssertEquals(tAnswer.canWriteAfter, 0, "it cannot write the product's database after the call")
    Do $$$AssertEquals(..InTransit().%Size(), 21, "the trucks landed through the engine role")
}

}
