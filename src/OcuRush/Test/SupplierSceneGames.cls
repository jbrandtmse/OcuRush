/// Pins what each option of the late-truck scene does in a game of its own (Story 3.1c, AD-5, AD-13, AD-19) over real HTTP as the unprivileged web user, on an installed instance whose
/// active season is <b>fixture-3day</b>: waiting, rushing and canceling with a reorder each write their ledger lines and product rows, a new game after each gives the starting fingerprint
/// and the truck's day-0 value back, the roles of the request are the same after a choice as before, and two games that make the same choices give the same scenes, figures and ledger lines.
/// Each test starts from a reset game and waits for the product's confirmations before the clean-up resets it. The helpers are in <class>OcuRush.Test.SupplierSceneCase</class>.
Class OcuRush.Test.SupplierSceneGames Extends OcuRush.Test.SupplierSceneCase
{

/// Each of the late-truck scene's three options, chosen in a game of its own on day 2 (the choice made under a request set up like <b>/ocurush/api</b>, whose roles are the same
/// after it as before), writes its own ledger lines and product rows: waiting writes no line and no lot and leaves the truck in transit with its updated arrival time; rushing
/// writes the fee and lands the truck with its lot; canceling and buying elsewhere writes the four lines, cancels the truck and stocks the lot. A new game after each puts the fingerprint
/// back to the starting one and the truck to its day-0 value (<b>Shipped</b>, with no updated and no actual arrival time, as the snapshot holds it, a canceled truck included), with no lot and no ledger line of the scene. The scene
/// on day 2 quotes the KPI's entry for the truck's supplier in every game. A fourth game makes the same choice as the third (cancel and reorder), and its day-2 and day-3
/// scenes, with their figure texts, and its ledger lines equal the third game's.
Method TestEachOptionInItsOwnGameAndANewGameBringsDayZeroBack()
{
    Set tAccess = ##class(OcuRush.Product.Security).EngineAccessState().%ToJSON()
    Set tLedgers = $ListBuild("", "L1|fees||-62.5", "L1|fees||-31.25;L2|stock|250|625;L3|purchases||-625;L4|fees||-125")
    Set tTrucks = $ListBuild("Shipped|", "Delivered|2026-12-15T09:00:00Z", "Canceled|")
    Set tSequence = $ListBuild(0, 1, 2, 2), tDayTwo = "", tDayThree = ""
    Set tStarting = ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON()
    For tGame = 1:1:$ListLength(tSequence) {
        Kill tLot, tGone
        Set tOption = $List(tSequence, tGame), tLabel = "game " _ tGame _ " (option " _ tOption _ "): "
        Set tRun = ##class(OcuRush.Engine.Reset).Run()
        If '..Advance(.tOne) Return
        If '..ChooseDay(tOne, 0) Return
        If '..Advance(.tTwo) Return
        Set tId = "OCR-" _ tRun _ "-D2-supplier-1"
        Set tScene = ..SceneOf(tTwo, "supplier")
        If '$$$AssertTrue($IsObject(tScene), tLabel _ "day 2 has a supplier scene") Return
        Set tShare = ..Share()
        If '$$$AssertTrue($IsObject(tShare), tLabel _ "the share of Cocoa Ridge is read") Return
        Do $$$AssertEquals(..Figure(tScene, "share").value _ "|" _ ..Figure(tScene, "onTime").value _ "|" _ ..Figure(tScene, "delivered").value, tShare.value _ "|" _ tShare.onTime _ "|" _ tShare.delivered, tLabel _ "the scene quotes the KPI's entry for the truck's supplier")
        Set tEta = ..Truck(..#TRUCKTWO).estimatedTimeOfArrival
        Set tSignature = ..Signature(tTwo, tRun)
        If tDayTwo = "" Set tDayTwo = tSignature
        Do $$$AssertEquals(tSignature, tDayTwo, tLabel _ "day 2's scenes and figures are those of the first game")
        Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged), tLabel _ "the probe application is made like /ocurush/api")
        Set tStatus = ..Request("POST", ..#PROBEAPP _ "/engine/choice/" _ tId _ "/" _ tScene.options.%Get(tOption).id, .tAnswer, , , 60)
        Do $$$AssertEquals(tStatus, 200, tLabel _ "the probe's choice is answered 200")
        If '$IsObject($Get(tAnswer)) Return
        Do $$$AssertTrue(tAnswer.ok && (tAnswer.refusal = ""), tLabel _ "the option was chosen under the request")
        Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, tLabel _ "the request's roles after the choice are the roles before")
        If '..ChooseDay(tTwo, 0, tId) Return
        Do $$$AssertEquals(..Ledger(tId), $List(tLedgers, tOption + 1), tLabel _ "the ledger lines of the option")
        Set tTruck = ..Truck(..#TRUCKTWO)
        Do $$$AssertEquals(tTruck.status _ "|" _ tTruck.%Get("actualTimeOfArrival"), $List(tTrucks, tOption + 1), tLabel _ "the truck's status and arrival time")
        If tOption = 0 Do $$$AssertEquals(tTruck.%Get("updatedEta"), "2026-12-16T09:00:00Z", tLabel _ "waiting leaves the truck's updated arrival time")
        Do $$$AssertEquals($$$ISOK(##class(OcuRush.Product.Dataset).GetRecord("productinventories", tId _ "-lot-1", .tLot)), +(tOption > 0), tLabel _ "the lot of the truck's part is in stock only when the option stocks it")
        If $IsObject($Get(tLot)) Do $$$AssertEquals(+tLot.quantity, 250, tLabel _ "it holds 250 units")
        If tOption = 2 {
            If '..Advance(.tThree) Return
            If '..ChooseDay(tThree, 0) Return
            Set tSignature = ..Signature(tThree, tRun) _ ..Ledger("OCR-" _ tRun _ "-D3-supplier-1") _ "#" _ ..Ledger(tId)
            If tDayThree = "" {
                Set tDayThree = tSignature
                Do $$$AssertTrue(tSignature [ "worth=$2,915.00", tLabel _ "day 3's scene quotes the Prairie Crunch truck")
            } Else {
                Do $$$AssertEquals(tSignature, tDayThree, tLabel _ "the same choices give the same day-3 scenes, figures and ledger lines")
            }
        }
        Do ##class(OcuRush.Test.SupplierOnTimeGame).Settle()
        Do $$$AssertEquals(..Post("/game", .tNew), 200, tLabel _ "a new game is answered 200")
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tFingerprint), tLabel _ "the fingerprint is read")
        Do $$$AssertTrue($IsObject($Get(tFingerprint)) && (tFingerprint.%ToJSON() = tStarting), tLabel _ "the fingerprint is the starting one")
        Do ..AssertDayZero(..#TRUCKTWO, tEta, tLabel)
        Do $$$AssertEquals($$$ISOK(##class(OcuRush.Product.Dataset).GetRecord("productinventories", tId _ "-lot-1", .tGone)) _ "|" _ ..Ledger(tId), "0|", tLabel _ "the lot and the ledger lines of the scene are gone")
        Do $$$AssertEquals(##class(OcuRush.Product.Security).EngineAccessState().%ToJSON(), tAccess, tLabel _ "the engine role's access is the same as before")
    }
}

}
