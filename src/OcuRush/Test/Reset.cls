/// Pins reset and new game (AD-5) on an installed instance whose active season is <b>fixture-3day</b> and whose
/// starting snapshot matches it: a new game starts at day 0 and one run higher; a reset after a game writes
/// returns the starting fingerprint within a second; a reset that cannot restore a row stays <b>resetting</b>;
/// a reset stops on a row it does not know; a missing, stale or foreign-dataset snapshot is refused before anything
/// changes; an activation keeps the snapshot it finds, and retakes it only after a reset when the registry changed; a
/// take refuses a game row; a record call refuses a uid or API name that is not a plain record path. Each test makes
/// and removes its own game rows and lots, restores the snapshot it found, and leaves the game reset to day 0. It
/// resets and starts games, so it runs only on a throwaway stack.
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

/// The JSON text of the kit lots the running test deleted, as a dynamic array; posted back after the test.
Property DeletedLots As %String(MAXLEN = "");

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

/// Marks the call log and keeps the starting snapshot as it is.
Method OnBeforeOneTest(testname As %String) As %Status
{
    Do ..MarkCallLog()
    Kill i%Snap
    Merge i%Snap = ^OcuRush.Snapshot
    Set ..DeletedLots = ""
    Return $$$OK
}

/// Best effort, also after a failed test: puts back the snapshot, posts back the lots the test deleted and resets the
/// game; then the base class removes the call log rows made after the mark.
Method OnAfterOneTest(testname As %String) As %Status
{
    Try {
        Kill ^OcuRush.Snapshot
        Merge ^OcuRush.Snapshot = i%Snap
        Kill i%Snap
        If ..DeletedLots '= "" {
            Set tIter = {}.%FromJSON("{""lots"":" _ ..DeletedLots _ "}").lots.%GetIterator()
            While tIter.%GetNext(, .tLot) {
                Do ..PostBack(tLot)
            }
        }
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
    Do $$$AssertStatusOK(..PostBack(tLot), "the lot is posted back")
    Set ..DeletedLots = ""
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

/// A take refuses while a registry table holds a game row: it names the table and the uid and changes nothing; with
/// the row deleted, the same take succeeds and gives the same snapshot.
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
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("POST", ..#DATAPATH _ ..#LOTAPI, tBody), "the stray row is written")
    Set tSC = ##class(OcuRush.Engine.Reset).Reset()
    Do $$$AssertStatusNotOK(tSC, "the reset stops on the stray row")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ ..#LOTTABLE) && (tText [ tUid), "the error names the table and the uid: " _ tText)
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 1, "the game stays resetting")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("DELETE", ..#DATAPATH _ ..#LOTAPI _ "/" _ tUid), "the stray row is deleted")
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

/// A record call refuses an API name that is not lowercase letters and a uid that is not a plain record uid, sends
/// nothing (no call log row) and returns an error; a plain uid is sent.
Method TestARecordCallRefusesABadUidOrApiName()
{
    For tUid = "a/b", "x?y", "..", ".", "a..b", "", "a b" {
        Do $$$AssertStatusNotOK(##class(OcuRush.Product.Dataset).DeleteRecord(..#LOTAPI, tUid), "DELETE refuses the uid '" _ tUid _ "'")
        Do $$$AssertStatusNotOK(##class(OcuRush.Product.Dataset).PatchRecord(..#LOTAPI, tUid, {"quantity": 1}), "PATCH refuses the uid '" _ tUid _ "'")
    }
    For tApi = "Product", "a1", "", "a/b" {
        Do $$$AssertStatusNotOK(##class(OcuRush.Product.Dataset).DeleteRecord(tApi, "OCR-1"), "DELETE refuses the API name '" _ tApi _ "'")
    }
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "nothing was sent")
    Do $$$AssertStatusNotOK(##class(OcuRush.Product.Dataset).PatchRecord(..#LOTAPI, "OCR-1", "not an object"), "PATCH refuses a body that is not an object")
    Do $$$AssertEquals(..CallLogRowsSince().%Size(), 0, "nothing was sent for the bad body")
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
