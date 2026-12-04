/// Pins reset and new game (AD-5) on an installed instance whose active season is <b>fixture-3day</b> and whose
/// starting snapshot matches it: a new game starts at day 0 and one run higher; a reset after a game writes
/// returns the starting fingerprint within a second; a reset that cannot restore a row stays <b>resetting</b>;
/// a reset stops on a row it does not know; a missing, stale or foreign-dataset snapshot is refused before anything
/// changes; an activation keeps the snapshot it finds, and retakes it only after a reset when the registry changed; a
/// take refuses a game row; a record call refuses a uid or API name that is not a plain record path; the fingerprint
/// sums the columns the registry names; with no game row the clock reads nothing and a reset makes the row; with no
/// active season a reset is refused; no product call runs under the world lock. Each test starts from a reset whose
/// fingerprint is the starting one, makes and removes its own game rows and lots, restores the snapshot and the season
/// record it found, and leaves the game reset to day 0. It resets and starts games, so it runs only on a throwaway
/// stack.
Class OcuRush.Test.Reset Extends OcuRush.Test.ScratchCase
{

/// The id of the season every test expects to be active.
Parameter SEASON = "fixture-3day";

/// The product table of the kit lots and of the game's lot, and its data API name.
Parameter LOTTABLE = "SC_Data.ProductInventory";

Parameter LOTAPI = "productinventories";

/// The path the tests write their own call log rows with.
Parameter MARKERPATH = "/api/SC/test/reset-marker";

/// The starting snapshot as the running test found it; put back after the test.
Property Snap As %String [ MultiDimensional ];

/// The active season's record (<b>^OcuRush.Season</b>) as the running test found it; put back after the test.
Property Season As %String [ MultiDimensional ];

/// The JSON text of the kit lots the running test deleted, as a dynamic array; posted back after the test.
Property DeletedLots As %String(MAXLEN = "");

/// The uid of a lot the running test wrote that is neither a game row nor in the snapshot; deleted after the test.
Property StrayUid As %String;

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The tests reset the game to the starting snapshot; an instance without the fixture or a matching snapshot stops
/// here with a message that says what is missing.
Method OnBeforeAllTests() As %Status
{
    If ##class(OcuRush.Season.Active).Id() '= ..#SEASON {
        Return $$$ERROR($$$GeneralError, "OcuRush.Test.Reset needs an installed instance whose active season is " _ ..#SEASON _ "; the active season is '" _ ##class(OcuRush.Season.Active).Id() _ "'.")
    }
    If '##class(OcuRush.Engine.Snapshot).Matches(##class(OcuRush.Season.Active).Dataset()) {
        Return $$$ERROR($$$GeneralError, "OcuRush.Test.Reset needs the starting snapshot of the active season; run the installer again.")
    }
    Return $$$OK
}

/// Starts the test from the starting snapshot whatever ran before it: resets the game and checks that the fingerprint is
/// the starting one, and stops the test with the reason otherwise. Then marks the call log and keeps the starting
/// snapshot and the season record as they are.
Method OnBeforeOneTest(testname As %String) As %Status
{
    Set tSC = ##class(OcuRush.Engine.Reset).Reset()
    If $$$ISOK(tSC) Set tSC = ##class(OcuRush.Engine.Snapshot).Fingerprint(.tFingerprint)
    If $$$ISERR(tSC) {
        Return $$$ERROR($$$GeneralError, "OcuRush.Test.Reset starts " _ testname _ " from the starting snapshot, and the reset before it failed: " _ $System.Status.GetOneStatusText(tSC))
    }
    If tFingerprint.%ToJSON() '= ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON() {
        Return $$$ERROR($$$GeneralError, "OcuRush.Test.Reset starts " _ testname _ " from the starting snapshot, and after a reset the fingerprint is " _ tFingerprint.%ToJSON() _ ", not the starting " _ ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON())
    }
    Do ..MarkCallLog()
    Kill i%Snap
    Merge i%Snap = ^OcuRush.Snapshot
    Kill i%Season
    Merge i%Season = ^OcuRush.Season
    Set ..DeletedLots = "", ..StrayUid = ""
    Return $$$OK
}

/// Best effort, also after a failed test: puts back the snapshot, posts back the lots the test deleted, deletes the stray
/// lot it wrote and resets the game; then the base class removes the call log rows made after the mark.
Method OnAfterOneTest(testname As %String) As %Status
{
    Try {
        Kill ^OcuRush.Snapshot
        Merge ^OcuRush.Snapshot = i%Snap
        Kill i%Snap
        Kill ^OcuRush.Season
        Merge ^OcuRush.Season = i%Season
        Kill i%Season
        If ..DeletedLots '= "" {
            Set tIter = {}.%FromJSON("{""lots"":" _ ..DeletedLots _ "}").lots.%GetIterator()
            While tIter.%GetNext(, .tLot) {
                Do ..PostBack(tLot)
            }
        }
        If ..StrayUid '= "" Do ##class(OcuRush.Product.Gateway).Rest("DELETE", ..#DATAPATH _ ..#LOTAPI _ "/" _ ..StrayUid)
        Do ##class(OcuRush.Engine.Reset).Reset()
    } Catch ex {
    }
    Return ##super(testname)
}

/// The product's row <var>lot</var> (a GET record) written again: the same record without the two times the product
/// sets itself.
Method PostBack(lot As %DynamicObject) As %Status
{
    Set tBody = {}.%FromJSON(lot.%ToJSON())
    Do tBody.%Remove("recordCreatedTime")
    Do tBody.%Remove("lastUpdatedTime")
    Return ##class(OcuRush.Product.Gateway).Rest("POST", ..#DATAPATH _ ..#LOTAPI, tBody)
}

/// The seconds <method>OcuRush.Engine.Reset.Reset</method> takes; <var>status</var> returns its status.
Method Timed(Output status As %Status) As %Numeric
{
    Set tStart = $ZHorolog
    Set status = ##class(OcuRush.Engine.Reset).Reset()
    Return $ZHorolog - tStart
}

/// The rows a game of run <var>run</var> writes into the four registry tables, as a dynamic array of objects with the
/// data API name <b>api</b> and the <b>body</b> to post.
ClassMethod GameRows(run As %Integer) As %DynamicArray
{
    Set tDate = "2026-12-14"
    Return [
        {"api": "rushevents", "body": {"uid": ("OCR-" _ run _ "-D1-expiry-1"), "run": (run), "day": 1, "gameDate": (tDate), "kind": "expiry", "payload": "{}"}},
        {"api": "rushledgers", "body": {"uid": ("OCR-" _ run _ "-D1-ledger-1"), "run": (run), "day": 1, "gameDate": (tDate), "sceneId": ("OCR-" _ run _ "-D1-expiry-1"), "verb": "sellLot", "account": "revenue", "amount": 12.5, "units": 7, "payload": "{}"}},
        {"api": "humidityreadings", "body": {"uid": ("OCR-" _ run _ "-D1-humidity-1"), "run": (run), "day": 1, "gameDate": (tDate), "peakHumidity": 91, "mode": "recorded", "payload": "{}"}},
        {"api": (..#LOTAPI), "body": {"uid": ("OCR-" _ run _ "-D1-lot-1"), "siteLocationId": "LOC-WARE-001", "productId": "PART001", "quantity": 5, "quantityUom": "Each", "expirationDate": "2028-01-14T14:42:00Z"}}
    ]
}

/// Posts every row of <var>rows</var> (<method>GameRows</method>), with the run in the call context, and asserts that
/// the product took it.
Method PostGameRows(rows As %DynamicArray, run As %Integer)
{
    Set tIter = rows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("POST", ..#DATAPATH _ tRow.api, tRow.body, , {"run": (run)}), "the game row " _ tRow.body.uid _ " is written")
    }
}

/// The first <var>count</var> kit lots (records of the data API) as a dynamic array.
ClassMethod Lots(count As %Integer) As %DynamicArray
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords(..#LOTAPI, .tRows))
    Set tLots = []
    For i = 0:1:count - 1 {
        Do tLots.%Push(tRows.%Get(i))
    }
    Return tLots
}

/// The record of the lot <var>uid</var> as the data API holds it now, or "".
ClassMethod Lot(uid As %String) As %DynamicObject
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords(..#LOTAPI, .tRows))
    Set tIter = tRows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        If tRow.uid = uid Return tRow
    }
    Return ""
}

/// The game's state as one string: the run, the game row and the number of call log rows.
ClassMethod State() As %String
{
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.CallLog")
    Do tRS.%Next()
    Return ##class(OcuRush.Engine.Reset).Run() _ "|" _ $Select($IsObject(tGame): tGame.Season _ "|" _ tGame.Day _ "|" _ tGame.Date _ "|" _ tGame.Status, 1: "none") _ "|" _ tRS.%GetData(1)
}

/// The starting snapshot as one string: its dataset, fingerprint and signature, and each row with its table and uid.
ClassMethod SnapshotText() As %String
{
    Set tText = ""
    For tKey = "dataset", "fingerprint", "signature" {
        Set tText = tText _ tKey _ "=" _ $Get(^OcuRush.Snapshot(tKey)) _ $Char(10)
    }
    Set tTable = ""
    For {
        Set tTable = $Order(^OcuRush.Snapshot("rows", tTable))
        Quit:tTable=""
        Set tUid = ""
        For {
            Set tUid = $Order(^OcuRush.Snapshot("rows", tTable, tUid))
            Quit:tUid=""
            Set tText = tText _ tTable _ "/" _ tUid _ "=" _ ^OcuRush.Snapshot("rows", tTable, tUid) _ $Char(10)
        }
    }
    Return tText
}

/// The number of call log rows whose path is <parameter>MARKERPATH</parameter>, with a run (<var>withRun</var> 1) or
/// without one (0).
ClassMethod MarkerRows(withRun As %Boolean) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Path = ? AND Run IS " _ $Select(withRun: "NOT ", 1: "") _ "NULL", ..#MARKERPATH)
    Do tRS.%Next()
    Return +tRS.%GetData(1)
}

/// The number of call log rows that carry no run.
ClassMethod RunlessRows() As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Run IS NULL")
    Do tRS.%Next()
    Return +tRS.%GetData(1)
}

/// A new game starts the run one higher, at day 0 of the season, on its day-zero date, ready.
Method TestNewGameStartsAtDayZero()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).NewGame(.tNew), "the new game starts")
    Do $$$AssertEquals(tNew, tRun + 1, "the new game returns the run, one higher")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "the run is one higher")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertTrue($IsObject(tGame), "the game row exists")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the accepted copy is read")
    Do $$$AssertEquals(tGame.Season, ..#SEASON, "the game is of the active season")
    Do $$$AssertEquals(tGame.Day, 0, "the game is at day 0")
    Do $$$AssertEquals(tGame.Date, tSeason.dayZero, "the game's date is the season's day zero")
    Do $$$AssertEquals(tGame.Date, "2026-12-11", "the day zero of the fixture is 2026-12-11")
    Do $$$AssertEquals(tGame.Status, "ready", "the game is ready")
    Do $$$AssertEquals(##class(OcuRush.Engine.Clock).Today(), "2026-12-11", "the game clock reads the game's date")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 0, "no reset is in progress")
}

/// After a game's writes (a row in each registry table, two kit lots changed, the ledger cube built with its fact),
/// a reset returns the starting fingerprint within a second, restores the lots, syncs the product cubes, clears the
/// run's call log rows and keeps the others and the run.
Method TestResetReturnsTheStartingFingerprint()
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).NewGame(), "a warm-up game starts")
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tStarting = ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON()
    Do ..PostGameRows(..GameRows(tRun), tRun)
    Set tLots = ..Lots(2)
    Set tIter = tLots.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).PatchRecord(..#LOTAPI, tLot.uid, {"quantity": (tLot.quantity + 1000)}, {"run": (tRun)}), "the lot " _ tLot.uid _ " is changed")
    }
    Do $$$AssertStatusOK(##class(OcuRush.Product.Cubes).BuildOwnCubes(##class(OcuRush.Install.CustomObjects).List().cubes, 5, 2, , .tFacts), "the cubes are built with the game's rows")
    Do $$$AssertEquals(tFacts("OcuRushLedgerCube"), 1, "the ledger cube holds the game's fact")
    Do $$$AssertStatusOK(##class(OcuRush.Store.CallLog).Record("GET", ..#MARKERPATH, 200, 1, tRun), "a call log row with the run is written")
    Do $$$AssertStatusOK(##class(OcuRush.Store.CallLog).Record("GET", ..#MARKERPATH, 200, 1), "a call log row without a run is written")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tBefore), "the fingerprint is read before the reset")
    Do $$$AssertNotEquals(tBefore.%ToJSON(), tStarting, "the game's writes change the fingerprint")
    Set tSynch = ##class(OcuRush.Product.Cubes).LatestCubeBuild("ProductInventoryCube", "synch").%Get("id", 0)
    Set tRunless = ..RunlessRows()
    Set tSeconds = ..Timed(.tSC)
    Set tRunlessAfter = ..RunlessRows()
    Do $$$AssertStatusOK(tSC, "the reset succeeds")
    Do $$$AssertEquals(tRunlessAfter, tRunless, "the reset's own calls carry the run, so it leaves no call log row without one")
    Do $$$AssertTrue(tSeconds <= 1, "the reset takes at most 1 s: " _ tSeconds)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tAfter), "the fingerprint is read after the reset")
    Do $$$AssertEquals(tAfter.%ToJSON(), tStarting, "the fingerprint is the starting fingerprint")
    Set tIter = tLots.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        Do $$$AssertEquals(..Lot(tLot.uid).quantity, tLot.quantity, "the lot " _ tLot.uid _ " is back")
    }
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "the reset leaves the run as it is")
    Set tLatest = ##class(OcuRush.Product.Cubes).LatestCubeBuild("ProductInventoryCube", "synch")
    Do $$$AssertTrue(tLatest.id > tSynch, "the product cubes were synchronized: a new synch row")
    Do $$$AssertTrue(+tLatest.facts >= 1, "the synch updated the restored lots' facts: " _ tLatest.facts)
    Do $$$AssertEquals(..MarkerRows(1), 0, "the run's call log row is gone")
    Do $$$AssertEquals(..MarkerRows(0), 1, "the call log row without a run is kept")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Status, "0|ready", "the game is at day 0 and ready")
}

/// A reset that finds a kit lot gone stops with an error that names the table and the uid, and the game stays
/// <b>resetting</b>; once the lot is posted back, the next reset succeeds.
Method TestAResetThatCannotRestoreARowStaysResetting()
{
    Set tLot = ..Lots(1).%Get(0)
    Set ..DeletedLots = "[" _ tLot.%ToJSON() _ "]"
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("DELETE", ..#DATAPATH _ ..#LOTAPI _ "/" _ tLot.uid), "the lot is deleted")
    Set tSC = ##class(OcuRush.Engine.Reset).Reset()
    Do $$$AssertStatusNotOK(tSC, "the reset cannot restore the lot")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ ..#LOTTABLE) && (tText [ tLot.uid), "the error names the table and the uid: " _ tText)
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 1, "the game stays resetting")
    Set tSC = ..PostBack(tLot)
    Do $$$AssertStatusOK(tSC, "the lot is posted back")
    If $$$ISOK(tSC) Set ..DeletedLots = ""
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the next reset succeeds")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 0, "the game is ready again")
}

/// A new game and a reset are refused, with the cause and the words "run the installer again", when there is no
/// starting snapshot and when its signature is not the registry's; the run, the game row and the call log are as they
/// were. Activating the season then takes the snapshot again.
Method TestNoSnapshotOrAStaleOneIsRefused()
{
    Set tState = ..State(), tStarting = ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON()
    Kill ^OcuRush.Snapshot
    Do ..AssertRefused("no snapshot", "no starting snapshot", tState)
    Merge ^OcuRush.Snapshot = i%Snap
    Set ^OcuRush.Snapshot("signature") = "[]"
    Do ..AssertRefused("a stale snapshot", "another reset registry", tState)
    Kill ^OcuRush.Snapshot
    Set tSC = ..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON)
    Do $$$AssertStatusOK(tSC, "the season is activated: " _ tText)
    Do $$$AssertTrue(tText [ "Snapshot: taken for dataset ", "the activation takes the snapshot: " _ tText)
    Do $$$AssertTrue(##class(OcuRush.Engine.Snapshot).Matches(##class(OcuRush.Season.Active).Dataset()), "the snapshot matches again")
    Do $$$AssertEquals(##class(OcuRush.Engine.Snapshot).Starting().%ToJSON(), tStarting, "the new snapshot has the starting fingerprint")
}

/// Asserts that a new game and a reset are refused with <var>cause</var> and "run the installer again" in the message
/// and that <method>State</method> is still <var>state</var>.
Method AssertRefused(label As %String, cause As %String, state As %String)
{
    Set tSC = ##class(OcuRush.Engine.Reset).NewGame(.tRun)
    Do $$$AssertStatusNotOK(tSC, label _ ": a new game is refused")
    Do $$$AssertTrue(($System.Status.GetOneStatusText(tSC) [ "run the installer again") && ($ZConvert($System.Status.GetOneStatusText(tSC), "L") [ cause), label _ ": the message says why: " _ $System.Status.GetOneStatusText(tSC))
    Set tSC = ##class(OcuRush.Engine.Reset).Reset()
    Do $$$AssertStatusNotOK(tSC, label _ ": a reset is refused")
    Do $$$AssertTrue(($System.Status.GetOneStatusText(tSC) [ "run the installer again") && ($ZConvert($System.Status.GetOneStatusText(tSC), "L") [ cause), label _ ": the message says why: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(..State(), state, label _ ": the run, the game and the call log are unchanged")
}

/// Activating the season again in the middle of a game keeps the snapshot: it says so, the snapshot still holds the
/// original value of a lot that was changed, and a reset restores it.
Method TestARepeatActivationKeepsTheSnapshot()
{
    Set tLot = ..Lots(1).%Get(0)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).PatchRecord(..#LOTAPI, tLot.uid, {"quantity": (tLot.quantity + 1000)}), "the lot is changed")
    Set tSC = ..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON)
    Do $$$AssertStatusOK(tSC, "the season is activated: " _ tText)
    Do $$$AssertTrue(tText [ ("Snapshot: dataset " _ $Extract(##class(OcuRush.Season.Active).Dataset(), 1, 12) _ " already taken"), "the activation takes nothing: " _ tText)
    Do $$$AssertEquals(##class(OcuRush.Engine.Snapshot).Row(..#LOTTABLE, tLot.uid).quantity, tLot.quantity, "the snapshot keeps the original quantity")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the reset succeeds")
    Do $$$AssertEquals(..Lot(tLot.uid).quantity, tLot.quantity, "the reset restores the original quantity")
}

/// A snapshot taken for another registry is replaced by an activation, but only after a reset to the old snapshot:
/// the lot that was changed is restored first, so the new snapshot holds the original value.
Method TestAChangedRegistryRetakesAfterAReset()
{
    Set tLot = ..Lots(1).%Get(0)
    Set tStarting = ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON()
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).PatchRecord(..#LOTAPI, tLot.uid, {"quantity": (tLot.quantity + 1000)}), "the lot is changed")
    Set ^OcuRush.Snapshot("signature") = "[]"
    Do $$$AssertNotTrue(##class(OcuRush.Engine.Snapshot).Matches(##class(OcuRush.Season.Active).Dataset()), "the snapshot is stale")
    Set tSC = ..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON)
    Do $$$AssertStatusOK(tSC, "the season is activated: " _ tText)
    Do $$$AssertTrue(tText [ "Snapshot: taken for dataset ", "the activation takes the snapshot again: " _ tText)
    Do $$$AssertTrue(##class(OcuRush.Engine.Snapshot).Matches(##class(OcuRush.Season.Active).Dataset()), "the snapshot matches again")
    Do $$$AssertEquals(##class(OcuRush.Engine.Snapshot).Row(..#LOTTABLE, tLot.uid).quantity, tLot.quantity, "the new snapshot holds the original quantity")
    Do $$$AssertEquals(..Lot(tLot.uid).quantity, tLot.quantity, "the lot was restored before the snapshot was taken")
    Do $$$AssertEquals(##class(OcuRush.Engine.Snapshot).Starting().%ToJSON(), tStarting, "the starting fingerprint is the same")
}

/// A take refuses while a registry table holds a game row, in a table whose columns it keeps and in one whose columns
/// it does not: it names the table and the uid and changes nothing; with the rows deleted, the same take succeeds and
/// gives the same snapshot.
Method TestTakeRefusesAGameRow()
{
    Set tUid = "OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-D1-lot-1"
    Set tRow = ..GameRows(##class(OcuRush.Engine.Reset).Run()).%Get(3)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("POST", ..#DATAPATH _ tRow.api, tRow.body), "the game row is written")
    Set tBefore = ..SnapshotText()
    Set tSC = ##class(OcuRush.Engine.Snapshot).Take(##class(OcuRush.Season.Active).Dataset())
    Do $$$AssertStatusNotOK(tSC, "the take is refused")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ ..#LOTTABLE) && (tText [ tUid), "the error names the table and the uid: " _ tText)
    Do $$$AssertEquals(..SnapshotText(), tBefore, "the snapshot is unchanged")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("DELETE", ..#DATAPATH _ tRow.api _ "/" _ tUid), "the game row is deleted")
    Set tEvent = ..GameRows(##class(OcuRush.Engine.Reset).Run()).%Get(0)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("POST", ..#DATAPATH _ tEvent.api, tEvent.body), "a game event is written")
    Set tSC = ##class(OcuRush.Engine.Snapshot).Take(##class(OcuRush.Season.Active).Dataset())
    Do $$$AssertStatusNotOK(tSC, "the take is refused for a game row in a table with no kept columns")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ "SC_Data.RushEvent") && (tText [ tEvent.body.uid), "the error names the event table and the uid: " _ tText)
    Do $$$AssertEquals(..SnapshotText(), tBefore, "the snapshot is still unchanged")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("DELETE", ..#DATAPATH _ tEvent.api _ "/" _ tEvent.body.uid), "the game event is deleted")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Take(##class(OcuRush.Season.Active).Dataset()), "the take succeeds without it")
    Do $$$AssertEquals(..SnapshotText(), tBefore, "the snapshot is the same")
}

/// A reset stops, naming the table and the uid, on a row that is neither a game row nor in the snapshot, and the game
/// stays <b>resetting</b>; once the row is deleted, the next reset succeeds.
Method TestAResetStopsOnARowItDoesNotKnow()
{
    Set tUid = "STRAY-" _ ##class(OcuRush.Engine.Reset).Run()
    Set tBody = ..GameRows(1).%Get(3).body
    Set tBody.uid = tUid
    Set ..StrayUid = tUid
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("POST", ..#DATAPATH _ ..#LOTAPI, tBody), "the stray row is written")
    Set tSC = ##class(OcuRush.Engine.Reset).Reset()
    Do $$$AssertStatusNotOK(tSC, "the reset stops on the stray row")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ ..#LOTTABLE) && (tText [ tUid), "the error names the table and the uid: " _ tText)
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 1, "the game stays resetting")
    Set tSC = ##class(OcuRush.Product.Gateway).Rest("DELETE", ..#DATAPATH _ ..#LOTAPI _ "/" _ tUid)
    Do $$$AssertStatusOK(tSC, "the stray row is deleted")
    If $$$ISOK(tSC) Set ..StrayUid = ""
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the next reset succeeds")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 0, "the game is ready again")
}

/// A snapshot taken for another dataset is refused by a new game and a reset, and by an old-registry reset too, with
/// the cause and "run the installer again"; the run, the game row and the call log are as they were.
Method TestASnapshotOfAnotherDatasetIsRefused()
{
    Set tState = ..State()
    Set ^OcuRush.Snapshot("dataset") = "0123456789abcdef"
    Do $$$AssertNotTrue(##class(OcuRush.Engine.Snapshot).Matches(##class(OcuRush.Season.Active).Dataset()), "the snapshot is not the active dataset's")
    Do ..AssertRefused("another dataset", "not the active season", tState)
    Set tSC = ##class(OcuRush.Engine.Reset).Reset(1)
    Do $$$AssertStatusNotOK(tSC, "an old-registry reset is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "run the installer again", "the message says what to do: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(..State(), tState, "the run, the game and the call log are unchanged")
}

/// A record call refuses an API name that is not lowercase letters and a uid that is not a plain record uid with its
/// own message, before the gateway sees it, sends nothing (no call log row) and returns an error; a plain uid with a
/// dash, an underscore and a dot is sent.
Method TestARecordCallRefusesABadUidOrApiName()
{
    Set tOwn = "A data API record needs"
    For tUid = "a/b", "x?y", "..", ".", "a..b", "", "a b" {
        Set tSC = ##class(OcuRush.Product.Dataset).DeleteRecord(..#LOTAPI, tUid)
        Do $$$AssertTrue($$$ISERR(tSC) && ($System.Status.GetOneStatusText(tSC) [ tOwn), "DELETE refuses the uid '" _ tUid _ "' itself: " _ $System.Status.GetOneStatusText(tSC))
        Set tSC = ##class(OcuRush.Product.Dataset).PatchRecord(..#LOTAPI, tUid, {"quantity": 1})
        Do $$$AssertTrue($$$ISERR(tSC) && ($System.Status.GetOneStatusText(tSC) [ tOwn), "PATCH refuses the uid '" _ tUid _ "' itself: " _ $System.Status.GetOneStatusText(tSC))
    }
    For tApi = "Product", "a1", "", "a/b" {
        Set tSC = ##class(OcuRush.Product.Dataset).DeleteRecord(tApi, "OCR-1")
        Do $$$AssertTrue($$$ISERR(tSC) && ($System.Status.GetOneStatusText(tSC) [ tOwn), "DELETE refuses the API name '" _ tApi _ "' itself: " _ $System.Status.GetOneStatusText(tSC))
    }
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "nothing was sent")
    Set tSC = ##class(OcuRush.Product.Dataset).PatchRecord(..#LOTAPI, "OCR-1", "not an object")
    Do $$$AssertTrue($$$ISERR(tSC) && ($System.Status.GetOneStatusText(tSC) [ "PatchRecord needs the columns"), "PATCH refuses a body that is not an object itself: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "nothing was sent for the bad body")
    Do ##class(OcuRush.Product.Dataset).DeleteRecord(..#LOTAPI, "OCR-0-a_b.c")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 1, "a uid of letters, digits, a dash, an underscore and a dot is sent")
}

/// The fingerprint reads what it sums and counts: a changed column alone moves <b>units</b> of the lots and nothing
/// else, a game's rows move each table's <b>rows</b> and the ledger's <b>units</b> and <b>dollars</b>, and building the
/// ledger cube moves <b>ledgerCubeFacts</b>. A fingerprint that did not read them could not tell a game from the kit.
Method TestTheFingerprintSumsTheColumnsAndCountsTheCube()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tStarting = ##class(OcuRush.Engine.Snapshot).Starting().tables
    Set tLot = ..Lots(1).%Get(0)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).PatchRecord(..#LOTAPI, tLot.uid, {"quantity": (tLot.quantity + 1000)}, {"run": (tRun)}), "the lot is changed")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tFp), "the fingerprint is read after a column change")
    Set tLots = tFp.tables.%Get(..#LOTTABLE)
    Do $$$AssertEquals(tLots.rows, 120, "a column change adds no row")
    Do $$$AssertEquals(tLots.units, tStarting.%Get(..#LOTTABLE).units + 1000, "the lots' units moved by the change")
    Do $$$AssertEquals(tFp.tables.%Get("SC_Data.RushLedger").rows, 0, "the ledger is still empty")
    Set tExpected = ##class(OcuRush.Engine.Snapshot).Starting()
    Do tExpected.tables.%Get(..#LOTTABLE).%Set("units", tStarting.%Get(..#LOTTABLE).units + 1000)
    Do $$$AssertEquals(tFp.%ToJSON(), tExpected.%ToJSON(), "a column change moves the lots' units and nothing else")
    Do ..PostGameRows(..GameRows(tRun), tRun)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tFp), "the fingerprint is read after the game's rows")
    Set tLots = tFp.tables.%Get(..#LOTTABLE)
    Do $$$AssertEquals(tLots.rows _ "|" _ tLots.units, "121|" _ (tStarting.%Get(..#LOTTABLE).units + 1005), "the game's lot is counted and summed")
    Do $$$AssertEquals(tFp.tables.%Get("SC_Data.RushEvent").rows, 1, "the game's event is counted")
    Do $$$AssertEquals(tFp.tables.%Get("SC_Data.HumidityReading").rows, 1, "the game's humidity reading is counted")
    Set tLedger = tFp.tables.%Get("SC_Data.RushLedger")
    Do $$$AssertEquals(tLedger.rows _ "|" _ tLedger.units _ "|" _ tLedger.dollars, "1|7|12.5", "the ledger row is counted and its units and dollars summed")
    Do $$$AssertEquals(tFp.ledgerCubeFacts, 0, "the ledger cube is not built yet")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Cubes).BuildOwnCubes(##class(OcuRush.Install.CustomObjects).List().cubes, 5, 2), "the cubes are built with the game's rows")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tFp), "the fingerprint is read after the build")
    Do $$$AssertEquals(tFp.ledgerCubeFacts, 1, "the ledger cube's fact is counted")
}

/// With no game row, the game clock reads "" and no reset is in progress; a reset makes the row again, at day 0 on the
/// season's day zero and ready, and leaves the run as it is.
Method TestWithNoGameRowTheClockIsEmptyAndAResetMakesTheRow()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ##class(OcuRush.Store.Game).%KillExtent()
    Do $$$AssertEquals($IsObject(##class(OcuRush.Store.Game).Current()), 0, "there is no game row")
    Do $$$AssertEquals(##class(OcuRush.Engine.Clock).Today(), "", "with no game row the game clock reads nothing")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 0, "with no game row no reset is in progress")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "a reset succeeds")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertTrue($IsObject(tGame), "the reset made the game row")
    Do $$$AssertEquals(tGame.Season _ "|" _ tGame.Day _ "|" _ tGame.Date _ "|" _ tGame.Status, ..#SEASON _ "|0|2026-12-11|ready", "the game is at day 0 of the season, ready")
    Do $$$AssertEquals(##class(OcuRush.Engine.Clock).Today(), "2026-12-11", "the game clock reads the day zero date")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "the reset leaves the run as it is")
}

/// With no active season, a new game and a reset are refused with the cause and "run the installer again"; the run, the
/// game row and the call log are as they were.
Method TestWithNoActiveSeasonAResetIsRefused()
{
    Set tState = ..State()
    Kill ^OcuRush.Season
    Do ..AssertRefused("no season", "no season is active", tState)
}

/// No product call, cube build or reset step runs between taking the world lock and releasing it (Conventions,
/// Concurrency): in every class of the engine and the product, the code between a lock on the world (<b>Lock</b> or
/// <b>L</b>, in any case) and its release, together with the code of the methods of the same class that it calls
/// (<method>WithCallees</method>), names no <b>OcuRush.Product</b> class, no <class>OcuRush.Engine.Snapshot</class> call
/// (its take and fingerprint read through the data API) and none of the REST and cube steps of
/// <class>OcuRush.Engine.Reset</class>.
Method TestNoCallToTheProductRunsUnderTheWorldLock()
{
    Set tOpen = "(?i)\bl(?:ock)?\s+\+\s*\(?\s*\^OcuRush\.Lock\(""world""\)"
    Set tClose = "(?i)\bl(?:ock)?\s+-\s*\(?\s*\^OcuRush\.Lock\(""world""\)"
    Set tRegions = 0
    Set tNames = ##class(OcuRush.Test.Boundary).ClassNames().%GetIterator()
    While tNames.%GetNext(, .tClass) {
        If $Extract(tClass, 1, 13) = "OcuRush.Test." Continue
        Set tMembers = ##class(OcuRush.Test.Clock).Code(tClass)
        Kill tByName
        Set tIter = tMembers.%GetIterator()
        While tIter.%GetNext(, .tMember) {
            Set tByName(tMember.name) = tMember.code
        }
        Set tIter = tMembers.%GetIterator()
        While tIter.%GetNext(, .tMember) {
            Set tCode = tMember.code, tFrom = 1
            Set tOpener = ##class(%Regex.Matcher).%New(tOpen, tCode), tCloser = ##class(%Regex.Matcher).%New(tClose, tCode)
            While tOpener.Locate(tFrom) {
                Set tFound = tCloser.Locate(tOpener.End)
                Do $$$AssertTrue(tFound, tMember.member _ " releases the world lock it takes")
                If 'tFound Quit
                Set tRegions = tRegions + 1
                Set tHeld = ..WithCallees($Extract(tCode, tOpener.End, tCloser.Start - 1), .tByName)
                Set tBad = $Select(tHeld [ "OcuRush.Product": "a product class", tHeld [ "OcuRush.Engine.Snapshot": "a snapshot call", tHeld [ "RestoreTable": "the REST step", tHeld [ "SyncCubes": "the cube step", 1: "")
                Do $$$AssertEquals(tBad, "", tMember.member _ " holds the world lock with no product call, REST or cube step")
                Set tFrom = tCloser.End
            }
        }
    }
    Do $$$AssertTrue(tRegions >= 2, "the scan found the two locked steps of the reset: " _ tRegions)
}

/// <var>code</var> followed by the code of each method of the same class that it calls as <b>..Name(</b>, and of the
/// methods those call, to any depth, each once; <var>byName</var> holds the class's members' code by member name.
ClassMethod WithCallees(code As %String, ByRef byName) As %String
{
    Set tText = code, tFrom = 1
    Kill tSeen
    For {
        Set tCall = ##class(%Regex.Matcher).%New("\.\.(%?[A-Za-z][A-Za-z0-9]*)\(", tText)
        Quit:'tCall.Locate(tFrom)
        Set tName = tCall.Group(1), tFrom = tCall.End
        If $Data(byName(tName)) && '$Data(tSeen(tName)) {
            Set tSeen(tName) = ""
            Set tText = tText _ $Char(10) _ byName(tName)
        }
    }
    Return tText
}

/// The starting fingerprint is the kit: 120 lots with 122783 units, no game row anywhere, an empty ledger cube and no
/// issue.
Method TestTheStartingFingerprintIsTheKit()
{
    Set tFingerprint = ##class(OcuRush.Engine.Snapshot).Starting()
    Do $$$AssertTrue($IsObject(tFingerprint), "the snapshot holds a starting fingerprint")
    Set tTables = tFingerprint.tables
    Do $$$AssertEquals(tTables.%Get("SC_Data.ProductInventory").rows, 120, "120 lots")
    Do $$$AssertEquals(tTables.%Get("SC_Data.ProductInventory").units, 122783, "122783 units")
    Do $$$AssertEquals(tTables.%Get("SC_Data.RushEvent").rows, 0, "no event")
    Do $$$AssertEquals(tTables.%Get("SC_Data.HumidityReading").rows, 0, "no humidity reading")
    Do $$$AssertEquals(tTables.%Get("SC_Data.RushLedger").rows _ "|" _ tTables.%Get("SC_Data.RushLedger").units _ "|" _ tTables.%Get("SC_Data.RushLedger").dollars, "0|0|0", "an empty ledger")
    Do $$$AssertEquals(tFingerprint.ledgerCubeFacts, 0, "no ledger cube fact")
    Do $$$AssertEquals(tFingerprint.issues, 0, "no issue")
}

}
