/// The shared parts of the test classes that play the fixture's days over real HTTP as the unprivileged web user (<class>OcuRush.Test.SupplierScene</class>,
/// <class>OcuRush.Test.SupplierSceneGames</class>, <class>OcuRush.Test.NextLot</class> and <class>OcuRush.Test.ExpiryScene</class>): the two trucks that slip on days 2 and 3,
/// the steps of a day (advance, then choose an option in each supplier and expiry scene), and the reads of the product the tests assert against. Each test class resets
/// before each test and waits for the product's confirmations before the clean-up resets the game. Abstract, with no test of its own.
Class OcuRush.Test.SupplierSceneCase Extends OcuRush.Test.ApiCase [ Abstract ]
{

/// The truck of Cocoa Ridge that slips on day 2.
Parameter TRUCKTWO = "822ba292-11dc-4e01-a12c-ea9845c23082";

/// The truck of Prairie Crunch that slips on day 3.
Parameter TRUCKTHREE = "deb80f67-33ec-4ed7-ad3d-f3abb1e9ebde";

/// The supplier of the truck of day 2, Cocoa Ridge.
Parameter SUPPLIERTWO = "SUP-0003";

/// Waits for the product's confirmations before the base class's clean-up resets the game.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Test.SupplierOnTimeGame).Settle()
    Return ##super(testname)
}

/// Advances the game one day through <b>POST /day/advance</b> and reads the state until its scenes are ready; <var>state</var> returns the state.
/// Returns 1 when the day reached its scenes, every one of them ready.
Method Advance(Output state) As %Boolean
{
    Do $$$AssertEquals(..AdvanceDay(.tAdvance), 200, "the day is advanced")
    Do ..ReadUntilScenes(.state)
    If '$IsObject($Get(state)) || '$IsObject(state.%Get("game")) || '$IsObject(state.%Get("scenes")) Return 0
    If '$$$AssertEquals(state.game.phase, "scenes", "the day reaches its scenes") Return 0
    Set tNotReady = 0, tIter = state.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        If tScene.status '= "ready" Set tNotReady = tNotReady + 1
    }
    Return $$$AssertEquals(tNotReady, 0, "every scene of the day is ready")
}

/// Advances the game one day over HTTP, checks the answer's keys, and reads the state until its scenes are ready; <var>state</var> returns the state and
/// <var>reply</var> the answer. Returns 1 when the day reached its scenes.
Method Play(Output state, Output reply) As %Boolean
{
    Do $$$AssertEquals(..AdvanceDay(.reply), 200, "the day is advanced")
    Do $$$AssertEquals(..Keys(reply), "run,game,events", "the advance's answer keeps its keys")
    Do ..ReadUntilScenes(.state)
    Return $IsObject($Get(state)) && $IsObject(state.%Get("game")) && (state.game.phase = "scenes")
}

/// The keys of <var>object</var>, comma separated, in the order it holds them.
ClassMethod Keys(object As %DynamicObject) As %String
{
    Set tKeys = "", tIter = object.%GetIterator()
    While tIter.%GetNext(.tKey) {
        Set tKeys = tKeys _ $Select(tKeys = "": "", 1: ",") _ tKey
    }
    Return tKeys
}

/// The scene of the kind <var>kind</var> in <var>state</var>, "" when it has none.
ClassMethod SceneOf(state As %DynamicObject, kind As %String) As %DynamicObject
{
    Set tIter = state.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        If tScene.kind = kind Return tScene
    }
    Return ""
}

/// Chooses an option in each scene of <var>state</var> through <b>POST /scenes/&lt;id&gt;/choice</b>, the option at index <var>supplierOption</var> (0 to 2) in
/// a <b>supplier</b> scene, the option at index <var>expiryOption</var> in an <b>expiry</b> scene (0 to 2 in <b>expiry-whole-lot</b>, 0 or 1 in
/// <b>expiry-short-dated</b>), the option at index <var>humidityOption</var> (0 to 2) in a <b>humidity</b> scene and the first in any other, except in the scene
/// <var>skip</var> ("" for none), and reads the state until every choice reads applied. Returns 1 when all were chosen and applied.
Method ChooseDay(state As %DynamicObject, supplierOption As %Integer, skip As %String = "", expiryOption As %Integer = 0, humidityOption As %Integer = 0) As %Boolean
{
    Set tChosen = 0, tIter = state.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        If tScene.id = skip Continue
        Set tIndex = $Case(tScene.kind, "supplier": supplierOption, "expiry": expiryOption, "humidity": humidityOption, : 0)
        Do $$$AssertEquals(..Choose(tScene.id, tScene.options.%Get(tIndex).id), 202, "the scene " _ tScene.id _ " is chosen")
        Set tChosen = tChosen + 1
    }
    Return ..WaitApplied(tChosen + $Select(skip = "": 0, 1: 1))
}

/// Reads the state until <var>count</var> scenes hold an applied decision (at most 20 seconds). Returns 1 when they do.
Method WaitApplied(count As %Integer) As %Boolean
{
    For i = 1:1:400 {
        Set tStatus = ..Get("/state", .tState)
        Set tApplied = 0
        If (tStatus = 200) && $IsObject(tState.%Get("scenes")) {
            Set tScenes = tState.scenes.%GetIterator()
            While tScenes.%GetNext(, .tScene) {
                If $IsObject(tScene.%Get("decision")) && (tScene.decision.%Get("status") = "applied") Set tApplied = tApplied + 1
            }
        }
        If tApplied >= count Quit
        Hang 0.05
    }
    Return $$$AssertEquals(tApplied, count, "every choice of the day is applied")
}

/// The figure of the slot <var>slot</var> of <var>scene</var> (a scene of the state), "" when it has none.
ClassMethod Figure(scene As %DynamicObject, slot As %String) As %DynamicObject
{
    Set tIter = scene.real.figures.%GetIterator()
    While tIter.%GetNext(, .tFigure) {
        If tFigure.slot = slot Return tFigure
    }
    Return ""
}

/// The source of a figure (<var>source</var>, as the state gives it) as one text: <b>GET &lt;path&gt; &lt;field&gt;</b> for a value read from a record, and
/// <b>rule &lt;from&gt;,&lt;from&gt;</b> for a value a game rule makes, with the paths the rule reads in order.
ClassMethod SourceText(source As %DynamicObject) As %String
{
    If '$IsObject(source) Return ""
    If 'source.%IsDefined("rule") Return source.method _ " " _ source.path _ " " _ source.field
    Set tFrom = "", tIter = source.from.%GetIterator()
    While tIter.%GetNext(, .tPath) {
        Set tFrom = tFrom _ $Select(tFrom = "": "", 1: ",") _ tPath
    }
    Return "rule " _ tFrom
}

/// The lead truck of the late-truck event row <var>event</var> (a <b>rushevents</b> record) as <b>truck|units|trucks</b>: its uid and units from the payload's top level, and the
/// number of trucks the payload lists.
ClassMethod Lead(event As %DynamicObject) As %String
{
    Set tPayload = {}.%FromJSON(event.payload)
    Return tPayload.truck _ "|" _ tPayload.units _ "|" _ tPayload.trucks.%Size()
}

/// The product's record of the truck <var>uid</var>, "" when it cannot be read.
ClassMethod Truck(uid As %String) As %DynamicObject
{
    Return ##class(OcuRush.Test.Slip).Truck(uid)
}

/// The share of Cocoa Ridge as <method>OcuRush.Engine.Suppliers.OnTimeById</method> reads it now, "" when it cannot be read.
ClassMethod Share() As %DynamicObject
{
    Set tSC = ##class(OcuRush.Engine.Suppliers).OnTimeById(.tShares)
    Return $Select($$$ISOK(tSC) && $IsObject($Get(tShares)): tShares.%Get(..#SUPPLIERTWO), 1: "")
}

/// The expiration date a lot of <var>part</var> that is stored on <var>gameDate</var> (ISO) must carry: the game date plus the part's shelf life, which is
/// the whole days from the season's day zero to the latest expiration date among the part's kit lots (the lots whose uid does not start <b>OCR-</b>). "" when it cannot be read.
ClassMethod ExpectedExpiry(part As %String, gameDate As %String) As %String
{
    If $$$ISERR(##class(OcuRush.Product.Dataset).ListRecords("productinventories", .tLots, 1000, , {"productId": (part)})) Return ""
    If $$$ISERR(##class(OcuRush.Season.Active).Copy(.tSeason)) Return ""
    Set tLatest = "", tIter = tLots.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        If $Extract(tLot.uid, 1, 4) = "OCR-" Continue
        Set tDate = $Extract(tLot.expirationDate, 1, 10)
        If (tDate '= "") && (tDate ] tLatest) Set tLatest = tDate
    }
    If tLatest = "" Return ""
    Return $ZDate($ZDateH(gameDate, 3) + ($ZDateH(tLatest, 3) - $ZDateH(tSeason.dayZero, 3)), 3)
}

/// Asserts the dates of the lot <var>lotUid</var> that the scene <var>sceneId</var> stocked: it was stored on the game date of the scene's event row (<var>gameDate</var>
/// when given, to pin that date) and it expires on that date plus the shelf life of <var>part</var>.
Method AssertLotDates(sceneId As %String, lotUid As %String, part As %String, gameDate As %String = "")
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("rushevents", sceneId, .tEvent), "the event row of the scene is read")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("productinventories", lotUid, .tLot), "the lot is read")
    If '$IsObject($Get(tEvent)) || '$IsObject($Get(tLot)) Return
    Set tDate = $Extract(tEvent.gameDate, 1, 10)
    If gameDate '= "" Do $$$AssertEquals(tDate, gameDate, "the event row holds the game date given")
    Set tExpected = ..ExpectedExpiry(part, tDate)
    Do $$$AssertTrue(tExpected '= "", "the shelf life of the part is read from its kit lots")
    Do $$$AssertEquals($Extract(tLot.storageDate, 1, 10), tDate, "the lot is stored on the game date")
    Do $$$AssertEquals($Extract(tLot.expirationDate, 1, 10), tExpected, "the lot expires on the game date plus the part's shelf life")
}

/// The ledger rows of the scene <var>sceneId</var> as one text, <b>line;line</b>, each line <b>uid|account|units|amount</b> with the scene id taken out of the uid.
ClassMethod Ledger(sceneId As %String) As %String
{
    Set tText = "", tIter = ##class(OcuRush.Test.ChoiceApplied).LedgerRows(sceneId).%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tText = tText _ $Select(tText = "": "", 1: ";") _ $Piece(##class(OcuRush.Test.ChoiceApplied).Line(tRow), sceneId _ "-", 2, *)
    }
    Return tText
}

/// The scenes of <var>state</var> as one text, <b>id|kind|status|options</b> for each, the run taken out of the id, and for a supplier scene each figure as <b>slot=text</b> and
/// the situation and stakes texts; so that two games' states compare without their run ids.
ClassMethod Signature(state As %DynamicObject, run As %Integer) As %String
{
    Set tText = "", tIter = state.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        Set tText = tText _ $Piece(tScene.id, "OCR-" _ run _ "-", 2) _ "|" _ tScene.kind _ "|" _ tScene.status _ "|" _ tScene.options.%Size()
        If tScene.kind = "supplier" {
            Set tFigures = tScene.real.figures.%GetIterator()
            While tFigures.%GetNext(, .tFigure) {
                Set tText = tText _ "|" _ tFigure.slot _ "=" _ tFigure.text
            }
            Set tText = tText _ "|" _ tScene.text.situation _ "|" _ tScene.text.stakes
        }
        Set tText = tText _ ";"
    }
    Return tText
}

/// Asserts that the truck <var>uid</var> is as the starting snapshot holds it, its day-0 value: the snapshot's status (<b>Shipped</b>), and neither an updated nor an actual arrival time
/// (the snapshot holds those two as null), with the estimate <var>eta</var> the truck had before the game changed it. <var>label</var> starts each message.
Method AssertDayZero(uid As %String, eta As %String, label As %String)
{
    Set tSnap = ##class(OcuRush.Engine.Snapshot).Row("SC_Data.SupplyShipment", uid)
    Set tTruck = ..Truck(uid)
    If '$$$AssertTrue($IsObject(tSnap) && $IsObject(tTruck), label _ "the truck and its snapshot row are read") Return
    Do $$$AssertEquals(tSnap.status _ "|" _ tSnap.%GetTypeOf("updatedEta") _ "|" _ tSnap.%GetTypeOf("actualTimeOfArrival"), "Shipped|null|null", label _ "the snapshot holds the truck in transit with no updated and no actual arrival time")
    Do $$$AssertEquals(tTruck.status _ "|" _ tTruck.estimatedTimeOfArrival _ "|" _ tTruck.%Get("updatedEta") _ "|" _ tTruck.%Get("actualTimeOfArrival"), tSnap.status _ "|" _ eta _ "||", label _ "the truck is as the snapshot holds it, with its estimate")
}

}
