/// The shared parts of the test classes that play the fixture's three days over real HTTP and read the suppliers' on-time figures
/// (<class>OcuRush.Test.SupplierOnTimeGame</class>, <class>OcuRush.Test.SupplierOnTimeGames</class> and <class>OcuRush.Test.SupplierOnTimeSlips</class>): the
/// fixture's days and landed trucks, the wait for the product's confirmations, the play of one day and of a whole game, the scenes and figures read from the
/// state, and the table of the fixture's slips. Each test class starts every test from a reset game and, whatever happened, waits for the product's
/// confirmations and puts the KPI definition back before the clean-up resets the game. Abstract, with no test of its own.
Class OcuRush.Test.SupplierOnTimeGameCase Extends OcuRush.Test.ApiCase [ Abstract ]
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

}
