/// Pins reset and new game (AD-5) on an installed instance whose active season is <b>fixture-3day</b> and whose
/// starting snapshot matches it: a new game starts at day 0 and one run higher; a reset after a game writes
/// returns the starting fingerprint within a second; a reset that cannot restore a row stays <b>resetting</b>;
/// a reset stops on a row it does not know; a reset whose issue clearing fails stays <b>resetting</b>; a missing, stale or foreign-dataset snapshot is refused before anything
/// changes; an activation keeps the snapshot it finds, and retakes it only after a reset when the registry changed; a
/// take refuses a game row; a record call refuses a uid or API name that is not a plain record path; the fingerprint
/// sums the columns the registry names and holds each supplier's on-time share, and a reset after the days' trucks landed puts them back in transit by SQL with no data API patch and deletes the game rows through the data API, restores the cubes' figures, skips the shipments of a snapshot that holds none, and stays <b>resetting</b> when it cannot patch a landed truck back; with no game row the clock reads nothing and a reset makes the row; with no
/// active season a reset is refused; no product call runs under the world lock and only the engine's turn takes the turn lock; a
/// start that is not clean is named in one sentence; the run number goes back only to an earlier run and never during a reset. Each test starts from a reset whose
/// fingerprint is the starting one, makes and removes its own game rows and lots, restores the snapshot and the season
/// record it found, and leaves the game reset to day 0. It resets and starts games, so it runs only on a throwaway
/// stack.
Class OcuRush.Test.Reset Extends OcuRush.Test.GameCase
{

/// The product table of the kit lots and of the game's lot.
Parameter LOTTABLE = "SC_Data.ProductInventory";

/// The path the tests write their own call log rows with.
Parameter MARKERPATH = "/api/SC/test/reset-marker";

/// Stops the holder job of <class>OcuRush.Test.WorldLock</class> that a test may have started, then the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Return ##super(testname)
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
        Do $$$AssertStatusOK(##class(OcuRush.Test.GatewayOpenDouble).Rest("POST", ..#DATAPATH _ tRow.api, tRow.body, , {"run": (run)}), "the game row " _ tRow.body.uid _ " is written")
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
/// original value of a lot that was changed, and a reset restores it. The activation also warms the choice path once.
Method TestARepeatActivationKeepsTheSnapshot()
{
    Set tLot = ..Lots(1).%Get(0)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).PatchRecord(..#LOTAPI, tLot.uid, {"quantity": (tLot.quantity + 1000)}), "the lot is changed")
    Set tWarmed = +$Get(^||OcuRush.Warmed)
    Set tSC = ..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON)
    Do $$$AssertStatusOK(tSC, "the season is activated: " _ tText)
    Do $$$AssertEquals(+$Get(^||OcuRush.Warmed), tWarmed + 1, "the activation warms the choice path once")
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
    Do $$$AssertStatusOK(##class(OcuRush.Test.GatewayOpenDouble).Rest("POST", ..#DATAPATH _ tRow.api, tRow.body), "the game row is written")
    Set tBefore = ..SnapshotText()
    Set tSC = ##class(OcuRush.Engine.Snapshot).Take(##class(OcuRush.Season.Active).Dataset())
    Do $$$AssertStatusNotOK(tSC, "the take is refused")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ ..#LOTTABLE) && (tText [ tUid), "the error names the table and the uid: " _ tText)
    Do $$$AssertEquals(..SnapshotText(), tBefore, "the snapshot is unchanged")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("DELETE", ..#DATAPATH _ tRow.api _ "/" _ tUid), "the game row is deleted")
    Set tEvent = ..GameRows(##class(OcuRush.Engine.Reset).Run()).%Get(0)
    Do $$$AssertStatusOK(##class(OcuRush.Test.GatewayOpenDouble).Rest("POST", ..#DATAPATH _ tEvent.api, tEvent.body), "a game event is written")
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
    Do $$$AssertStatusOK(##class(OcuRush.Test.GatewayOpenDouble).Rest("POST", ..#DATAPATH _ ..#LOTAPI, tBody), "the stray row is written")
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

/// A reset whose step that deletes the game's issues and analyses fails (the step is
/// <class>OcuRush.Test.ResetDouble</class>'s) stops there with that error, and the game stays <b>resetting</b> and is not
/// finished; once the real step runs again, the next reset succeeds.
Method TestAResetThatCannotClearTheIssuesStaysResetting()
{
    Do ##class(OcuRush.Test.ResetDouble).Clear()
    Set tSC = ##class(OcuRush.Test.ResetDouble).Reset()
    Do $$$AssertStatusNotOK(tSC, "the reset cannot clear the issues")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ ##class(OcuRush.Test.ResetDouble).#FAILURE, "the error is the step's own: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(##class(OcuRush.Test.ResetDouble).Ran(), 1, "the failing step was reached once")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 1, "the game stays resetting")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the next reset, with the real step, succeeds")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 0, "the game is ready again")
    Do ##class(OcuRush.Test.ResetDouble).Clear()
}

/// A product that holds more than 1000 issues is listed in pages (<method>OcuRush.Product.Dataset.ListAllRecords</method>): with 2003 issues over three pages, the last 3 of them
/// the game's, the reset's step deletes exactly those 3, which lie on the third page, after reading pages 0, 1 and 2; and with a list that still has a full page after 50 pages the step fails and names the
/// page limit. The product is a script (<class>OcuRush.Test.DatasetPageDouble</class>): nothing is sent.
Method TestEveryGameIssueOnALaterPageIsDeleted()
{
    Set tDouble = "OcuRush.Test.DatasetPageDouble"
    Do $ClassMethod(tDouble, "Script", $ListBuild(1000, 1000, 3))
    Do $ClassMethod(tDouble, "GameFrom", 2001)
    Do $$$AssertStatusOK(##class(OcuRush.Test.ResetPagedDouble).DeleteGameIssues(), "the step succeeds")
    Do $$$AssertEquals($ClassMethod(tDouble, "Calls"), 6, "three pages were read and three issues deleted")
    For tPage = 0:1:2 {
        Do $$$AssertEquals($ClassMethod(tDouble, "Path", tPage + 1), "GET /api/SC/scdata/v1/issues?pageSize=1000&pageIndex=" _ tPage, "request " _ (tPage + 1) _ " is page " _ tPage)
    }
    For tNumber = 1:1:3 {
        Do $$$AssertEquals($ClassMethod(tDouble, "Path", tNumber + 3), "DELETE /api/SC/scdata/v1/issues/" _ (2000 + tNumber), "the game issue " _ (2000 + tNumber) _ " of the third page is deleted")
    }
    Do $ClassMethod(tDouble, "Script", "", "", 1)
    Do $ClassMethod(tDouble, "GameFrom", 2001)
    Set tSC = ##class(OcuRush.Test.ResetPagedDouble).DeleteGameIssues()
    Do $$$AssertStatusNotOK(tSC, "a list that never ends fails the step")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "after 50 pages", "and the error names the page limit: " _ $System.Status.GetOneStatusText(tSC))
    Do $ClassMethod(tDouble, "Clear")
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
/// Concurrency): the lock is taken and released only through <class>OcuRush.Engine.WorldLock</class>, so no class but that one
/// names the lock itself, and in every class of the engine and the product, the code between <b>Take</b> and <b>Release</b> of the
/// accessor, together with the code of the methods of the same class that it calls (<method>WithCallees</method>), names no
/// <b>OcuRush.Product</b> class, no <class>OcuRush.Engine.Snapshot</class> call (its take and fingerprint read through the data
/// API), neither <class>OcuRush.Engine.Turn</class> nor <class>OcuRush.Engine.TurnLock</class>, and none of the REST and cube steps of
/// <class>OcuRush.Engine.Reset</class>.
/// The turn lock is taken by <class>OcuRush.Engine.Turn</class> only, in three places (its <b>Serve</b>, its <b>HandOver</b> and its <b>Hold</b>, which the installer's reload
/// and reset use), and no other non-test class calls its <b>Take</b>.
Method TestNoCallToTheProductRunsUnderTheWorldLock()
{
    Set tRawLock = "\^OcuRush\.Lock\("
    Set tOpen = "(?i)##class\(\s*OcuRush\.Engine\.WorldLock\s*\)\.Take\("
    Set tClose = "(?i)##class\(\s*OcuRush\.Engine\.WorldLock\s*\)\.Release\("
    Set tTurnTake = "(?i)##class\(\s*OcuRush\.Engine\.TurnLock\s*\)\.Take\("
    Set tRegions = 0, tTurnTakers = 0
    Set tNames = ##class(OcuRush.Test.Boundary).ClassNames().%GetIterator()
    While tNames.%GetNext(, .tClass) {
        If $Extract(tClass, 1, 13) = "OcuRush.Test." Continue
        If (tClass = "OcuRush.Engine.WorldLock") || (tClass = "OcuRush.Engine.TurnLock") Continue
        Set tMembers = ##class(OcuRush.Test.Clock).Code(tClass)
        Kill tByName
        Set tIter = tMembers.%GetIterator()
        While tIter.%GetNext(, .tMember) {
            Set tByName(tMember.name) = tMember.code
        }
        Set tIter = tMembers.%GetIterator()
        While tIter.%GetNext(, .tMember) {
            Set tCode = tMember.code, tFrom = 1
            Set tTakes = ##class(%Regex.Matcher).%New(tTurnTake, tCode).Locate()
            If tClass = "OcuRush.Engine.Turn" {
                Set tTurnTakers = tTurnTakers + tTakes
            } Else {
                Do $$$AssertNotTrue(tTakes, tMember.member _ " does not take the turn: only OcuRush.Engine.Turn does")
            }
            Do $$$AssertNotTrue(##class(%Regex.Matcher).%New(tRawLock, tCode).Locate(), tMember.member _ " names the world lock only through OcuRush.Engine.WorldLock")
            Set tOpener = ##class(%Regex.Matcher).%New(tOpen, tCode), tCloser = ##class(%Regex.Matcher).%New(tClose, tCode)
            While tOpener.Locate(tFrom) {
                Set tFound = tCloser.Locate(tOpener.End)
                Do $$$AssertTrue(tFound, tMember.member _ " releases the world lock it takes")
                If 'tFound Quit
                Set tRegions = tRegions + 1
                Set tHeld = ..WithCallees($Extract(tCode, tOpener.End, tCloser.Start - 1), .tByName)
                Set tBad = $Select(tHeld [ "OcuRush.Product": "a product class", tHeld [ "OcuRush.Engine.Snapshot": "a snapshot call", tHeld [ "RestoreTable": "the REST step", tHeld [ "SyncCubes": "the cube step", tHeld [ "OcuRush.Engine.Turn": "the turn", 1: "")
                Do $$$AssertEquals(tBad, "", tMember.member _ " holds the world lock with no product call, REST or cube step")
                Set tFrom = tCloser.End
            }
        }
    }
    Do $$$AssertTrue(tRegions >= 5, "the scan found the locked steps of the reset (Mark, Finish) and of the advance (Commit, MarkOpen, MarkScene): " _ tRegions)
    Do $$$AssertEquals(tTurnTakers, 3, "the scan found the three places that take the turn, Serve, HandOver and Hold of OcuRush.Engine.Turn")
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

/// A start that is not clean is named in one sentence that holds every fault (<method>OcuRush.Test.GameCase.Unclean</method>): a
/// turn lock owned by another process with its job number, a game row at another day and status, a scene row, and a fingerprint that
/// differs in the event table and the issue count with the product's issue (its uid, trigger object, impacted object and status).
/// The clean start gives "", and so does the start after the faults are removed. <method>OcuRush.Test.GameCase.OnBeforeOneTest</method>
/// rolls back an open transaction and gives back this process's locks, names a turn held by another process, and names the owner of a
/// world lock held by another process, which makes its reset fail.
Method TestAnUncleanStartIsNamed()
{
    Do $$$AssertEquals(..Unclean(), "", "a start after a reset is clean")
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tEvent = ..GameRows(tRun).%Get(0)
    Do $$$AssertStatusOK(##class(OcuRush.Test.GatewayOpenDouble).Rest("POST", ..#DATAPATH _ tEvent.api, tEvent.body, , {"run": (tRun)}), "an event row is written")
    Set tIssue = $System.Util.CreateGUID()
    Set tBody = {"uid": (tIssue), "triggerType": "KPI", "triggerObjectId": "OcuRushOther", "impactedObjectType": "RushEvent", "impactedObjectId": (tEvent.body.uid), "status": "open", "severity": 2}
    Do $$$AssertStatusOK(##class(OcuRush.Test.GatewayOpenDouble).Rest("POST", ..#DATAPATH _ "issues", tBody, , {"run": (tRun)}), "an issue for the event is written")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Set tGame.Day = 2, tGame.Status = "open"
    Do $$$AssertStatusOK(tGame.%Save(), "the game row is moved to day 2, open")
    Set tScene = ##class(OcuRush.Store.Scene).%New()
    Set tScene.SceneId = tEvent.body.uid, tScene.Run = tRun, tScene.Day = 1, tScene.Status = "raising"
    Do $$$AssertStatusOK(tScene.%Save(), "a scene row is written")
    Do $$$AssertStatusOK(##class(OcuRush.Test.WorldLock).StartHolder("OcuRush.Engine.TurnLock"), "another process holds the turn")
    Set tOwner = $Get(^$LOCK("^OcuRush.Lock(""turn"")", "OWNER"))
    Set tText = ..Unclean()
    Do $$$AssertTrue((tOwner '= "") && (tOwner '= $Job), "the turn's owner is another job: " _ tOwner)
    Do $$$AssertTrue(tText [ ("the engine turn ^OcuRush.Lock(""turn"") is held by job " _ tOwner), "the turn lock is named with its owner: " _ tText)
    Do $$$AssertTrue(tText '[ "world lock", "the world lock is not named: " _ tText)
    Do $$$AssertTrue((tText [ "the game row is wrong") && (tText [ "day 2 (not 0)") && (tText [ "status open (not ready)"), "the game row's day and status are named: " _ tText)
    Do $$$AssertTrue(tText [ "the store holds 1 scene row(s)", "the scene row is named: " _ tText)
    Do $$$AssertTrue((tText [ "SC_Data.RushEvent") && (tText [ "issues 1 (not 0)"), "the event table and the issue count are named: " _ tText)
    Do $$$AssertTrue(tText [ (tIssue _ " (OcuRushOther, " _ tEvent.body.uid _ ", open)"), "the issue is named with its trigger object, impacted object and status: " _ tText)
    Do $$$AssertTrue(($Extract(tText, $Length(tText)) = ".") && ($Find($Extract(tText, 1, *-1), ". ") = 0), "the text is one sentence: " _ tText)
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the reset runs")
    Do $$$AssertEquals(..Unclean(), "", "after the reset and the lock's release the start is clean again")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.WorldLock).Take(), "this process takes the world lock")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.TurnLock).Take(), "and the turn")
    TStart
    Set tStart = ..OnBeforeOneTest("TestProbe")
    Do $$$AssertStatusNotOK(tStart, "a start with a transaction open fails the test")
    Do $$$AssertEquals($TLevel, 0, "after rolling the transaction back")
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held() _ ##class(OcuRush.Engine.TurnLock).Held(), "00", "and with both locks given back")
    Do $$$AssertStatusOK(##class(OcuRush.Test.WorldLock).StartHolder("OcuRush.Engine.TurnLock"), "another process holds the turn again")
    If $Get(^OcuRush.Test.WorldLock) '= "held" Return
    Set tOwner = $Get(^$LOCK("^OcuRush.Lock(""turn"")", "OWNER"))
    Set tStart = ..OnBeforeOneTest("TestProbe")
    Do $$$AssertStatusNotOK(tStart, "a start that a reset cannot clean fails the test")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tStart) [ ("is held by job " _ tOwner), "with the sentence that names the owner: " _ $System.Status.GetOneStatusText(tStart))
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Do $$$AssertStatusOK(##class(OcuRush.Test.WorldLock).StartHolder("OcuRush.Engine.WorldLock"), "another process holds the world lock")
    If $Get(^OcuRush.Test.WorldLock) '= "held" Return
    Set tOwner = $Get(^$LOCK("^OcuRush.Lock(""world"")", "OWNER"))
    Set tStart = ..OnBeforeOneTest("TestProbe")
    Set tText = $System.Status.GetOneStatusText(tStart)
    Do $$$AssertStatusNotOK(tStart, "a start whose reset cannot take the world lock fails the test")
    Do $$$AssertTrue((tText [ "the reset before it failed") && (tText [ ("the world lock ^OcuRush.Lock(""world"") is held by job " _ tOwner)), "with the reset's failure and the sentence that names the world lock's owner: " _ tText)
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
}

/// The fingerprint holds the on-time counts of each supplier as the KPI answers them, and the trucks in transit, the 110 of the
/// kit, as its shipment rows.
Method TestTheFingerprintHoldsTheOnTimeOfEachSupplier()
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tShares), "the shares are read")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tFingerprint), "the fingerprint is read")
    Do $$$AssertEquals(tFingerprint.supplierOnTime.%ToJSON(), tShares.%ToJSON(), "the fingerprint holds the shares")
    Do $$$AssertEquals(tFingerprint.supplierOnTime.%Size(), 6, "one entry per supplier")
    Do $$$AssertEquals(tFingerprint.tables."SC_Data.SupplyShipment".rows, 110, "the shipment rows are the trucks in transit")
    Do $$$AssertEquals(##class(OcuRush.Engine.Snapshot).Starting().supplierOnTime.%ToJSON(), tShares.%ToJSON(), "the starting fingerprint holds them too")
}

/// After the world step of days 1 to 3 landed 102 trucks and the cubes were synchronized, the fingerprint differs from the starting one in
/// the shipments and in the suppliers' shares, and a reset puts every truck back in transit within the timing gate's limit (the reset target times the limit factor, 2 s: twice
/// AD-17's 1 s target, which the play-through report records), and the fingerprint, the KPI included, back to the start.
Method TestAResetPutsTheLandedTrucksBack()
{
    Set tStarting = ##class(OcuRush.Engine.Snapshot).Starting()
    Set tLanded = 0
    For tDay = 1:1:3 {
        Do $$$AssertStatusOK(##class(OcuRush.Test.World).Step(tDay, .tPlan), "day " _ tDay _ " is planned and applied")
        If $IsObject($Get(tPlan)) Set tLanded = tLanded + tPlan.arrivals.%Size()
    }
    Do $$$AssertEquals(tLanded, 102, "the three days landed 102 trucks")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes(), "the cubes are synchronized")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tNow), "the fingerprint is read")
    Set tDiff = ##class(OcuRush.Engine.Snapshot).Differences(tNow, tStarting)
    Do $$$AssertTrue(tDiff [ "SC_Data.SupplyShipment", "the shipments differ")
    Do $$$AssertTrue(tDiff [ "supplierOnTime", "the shares differ")
    Set tSeconds = ..Timed(.tSC)
    Do $$$AssertStatusOK(tSC, "the reset succeeds")
    Set tLimit = ##class(OcuRush.Engine.PlayThrough).#RESETTARGET * ##class(OcuRush.Engine.PlayThrough).#LIMITFACTOR
    Do $$$AssertTrue(tSeconds <= tLimit, "the reset after the landed trucks takes at most " _ tLimit _ " s, the timing gate's limit: " _ tSeconds)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("supplyshipments", .tShipped, 1000, , {"status": "Shipped"}), "the trucks in transit are read")
    Do $$$AssertEquals(tShipped.%Size(), 110, "every truck is in transit again")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tAfter), "the fingerprint is read after the reset")
    Do $$$AssertEquals(tAfter.%ToJSON(), tStarting.%ToJSON(), "the fingerprint is the starting one")
}

/// A reset synchronizes the product's issue cube after it deletes the game's issues (AD-5 step 4, DW-107; <method>OcuRush.Product.Cubes.SynchIssueCube</method>): after day 1 was advanced, the reset
/// leaves a <b>synch</b> row of the issue cube (<b>ISSUECUBE</b>) newer than the latest one before it, whose status is OK, and the starting fingerprint, and answers within the timing gate's limit (the reset target times the limit factor, 2 s) once the product holds none of the day's analyses queued or running in its engine (the test waits for that, at most 10 s, before the reset: a reset that the product still holds an analysis for waits up to <parameter>OcuRush.Engine.Reset.ANALYSISWAIT</parameter> seconds, DW-169).
Method TestAResetSyncsTheIssueCube()
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Advance(.tSummary), "day 1 is advanced")
    If '$$$AssertTrue(..AnalysesStarted(), "within 10 s the product holds none of the day's analyses queued or running") Return
    Set tBefore = ##class(OcuRush.Product.Cubes).LatestCubeBuild("ISSUECUBE", "synch")
    Set tBeforeId = $Select(tBefore.found: tBefore.id, 1: 0)
    Set tSeconds = ..Timed(.tSC)
    Do $$$AssertStatusOK(tSC, "the reset succeeds")
    Set tAfter = ##class(OcuRush.Product.Cubes).LatestCubeBuild("ISSUECUBE", "synch")
    Do $$$AssertTrue(tAfter.found, "the issue cube has a synch row after the reset")
    Do $$$AssertTrue(tAfter.found && (tAfter.id > tBeforeId), "it is newer than the one before the reset: " _ tBeforeId _ " then " _ tAfter.id)
    Do $$$AssertTrue(tAfter.found && tAfter.ok, "its status is OK")
    Set tLimit = ##class(OcuRush.Engine.PlayThrough).#RESETTARGET * ##class(OcuRush.Engine.PlayThrough).#LIMITFACTOR
    Do $$$AssertTrue(tSeconds <= tLimit, "the reset takes at most " _ tLimit _ " s, the timing gate's limit: " _ tSeconds)
    Do $$$AssertEquals(##class(OcuRush.Test.Issues).Fingerprint().%ToJSON(), ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON(), "the fingerprint is the starting one")
}

/// A reset puts the trucks and the kit lots back by SQL and sends the data API only its deletes (AD-5 step 3). At day 0 a reset sends no <b>PATCH</b> and no
/// <b>DELETE</b>. After day 1 (89 trucks landed, kit lots lowered by packing (<method>LoweredLots</method>), the day's lots inserted) it sends no <b>PATCH</b> for a truck or a lot and exactly one
/// <b>DELETE</b> for each <b>OCR-</b> row the registry's tables held (<method>GameRowCount</method>),
/// and once it has finished 110 trucks are <b>Shipped</b> and the fingerprint is the starting one. Each of those resets runs through <class>OcuRush.Test.ResetDouble</class>,
/// which stops it after the tables are restored, so the call log rows of its calls are still there to count; the next reset finishes it. After all three days (the cubes
/// synchronized after each), game rows in every registry table and the cubes synchronized, each part of the figures the cubes give (<method>CubeFigures</method>: each
/// supplier's on-time share, the next lot of each part, the humidity KPI, the expiry KPI and the size of each of OcuRush's cubes) differs from the start's, and after a reset
/// every part is the start's again (direct SQL writes can leave a cube stale until it is synchronized).
Method TestAResetRestoresTheTrucksAndLotsWithoutAPatch()
{
    Set tTrucks = ..#DATAPATH _ "supplyshipments/", tLots = ..#DATAPATH _ ..#LOTAPI _ "/"
    Set tPatch = "SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE ID > ? AND Method = 'PATCH' AND Path %STARTSWITH ?"
    Set tDelete = "SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE ID > ? AND Method = 'DELETE' AND Path %STARTSWITH ?"
    Set tStarting = ##class(OcuRush.Engine.Snapshot).Starting()
    Set tStartFigures = ..CubeFigures()
    Set tMark = ..Count("SELECT MAX(ID) FROM OcuRush_Store.CallLog")
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.ResetDouble).Reset(), "the double's reset stops after the tables are restored")
    Do $$$AssertEquals(..Count(tPatch, tMark, tTrucks) _ "|" _ ..Count(tPatch, tMark, tLots) _ "|" _ ..Count(tDelete, tMark, ..#DATAPATH), "0|0|0", "a reset at day 0 sends no PATCH for a truck or a lot and no DELETE")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the reset finishes")
    Do $$$AssertStatusOK(##class(OcuRush.Test.World).Step(1, .tPlan), "day 1 is planned and applied")
    Do $$$AssertEquals($Select($IsObject($Get(tPlan)): tPlan.arrivals.%Size(), 1: -1), 89, "day 1 landed 89 trucks")
    Set tLowered = ..LoweredLots()
    Do $$$AssertTrue(tLowered > 0, "day 1 lowered kit lots, so the reset has lots to put back: " _ tLowered)
    Set tHeld = ..GameRowCount()
    Do $$$AssertTrue(tHeld > 0, "the registry's tables hold game rows after day 1: " _ tHeld)
    Set tMark = ..Count("SELECT MAX(ID) FROM OcuRush_Store.CallLog")
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.ResetDouble).Reset(), "the double's reset stops after the tables are restored")
    Do $$$AssertEquals(..Count(tPatch, tMark, tTrucks) _ "|" _ ..Count(tPatch, tMark, tLots), "0|0", "the reset sent no PATCH for a truck or a lot")
    Do $$$AssertEquals(..Count(tDelete, tMark, ..#DATAPATH), tHeld, "the reset sent one DELETE for each game row")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("supplyshipments", .tShipped, 1000, , {"status": "Shipped"}), "the trucks in transit are read")
    Do $$$AssertEquals(tShipped.%Size(), 110, "every truck is in transit again")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the reset finishes")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tAfter), "the fingerprint is read after the reset")
    Do $$$AssertEquals(tAfter.%ToJSON(), tStarting.%ToJSON(), "the fingerprint is the starting one")
    Do ##class(OcuRush.Test.ResetDouble).Clear()
    For tDay = 1:1:3 {
        Do $$$AssertStatusOK(##class(OcuRush.Test.World).Step(tDay, .tDayPlan), "day " _ tDay _ " is planned and applied")
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes(), "the cubes are synchronized after day " _ tDay)
    }
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ..PostGameRows(..GameRows(tRun + 50), tRun + 50)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).SyncCubes(), "the cubes are synchronized")
    Set tStart = {}.%FromJSON(tStartFigures), tPlayed = {}.%FromJSON(..CubeFigures())
    For tPart = "onTime", "next", "kpis.OcuRushHumidity", "kpis.OcuRushExpiry", "cubes" {
        Do $$$AssertNotEquals(..FigurePart(tPlayed, tPart), ..FigurePart(tStart, tPart), "the cubes' figure " _ tPart _ " differs from the start's after three days and game rows in every table")
    }
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the reset after three days finishes")
    Set tBack = {}.%FromJSON(..CubeFigures())
    For tPart = "onTime", "next", "kpis.OcuRushHumidity", "kpis.OcuRushExpiry", "cubes" {
        Do $$$AssertEquals(..FigurePart(tBack, tPart), ..FigurePart(tStart, tPart), "the cubes' figure " _ tPart _ " is the start's after the reset")
    }
    Do $$$AssertEquals(tBack.%ToJSON(), tStartFigures, "the cubes' figures are the start's after the reset")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tEnd), "the fingerprint is read after the second reset")
    Do $$$AssertEquals(tEnd.%ToJSON(), tStarting.%ToJSON(), "the fingerprint is the starting one again")
}

/// The number of rows whose uid starts <b>OCR-</b> in the registry's tables, as a reset lists them (a table with a scope lists only the rows in it), read through the data API.
ClassMethod GameRowCount() As %Integer
{
    Set tCount = 0, tIter = ##class(OcuRush.Engine.ResetRegistry).Tables().%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords(tEntry.api, .tRows, 1000, , tEntry.%Get("scope")))
        Set tRowIter = tRows.%GetIterator()
        While tRowIter.%GetNext(, .tRow) {
            If $Extract(tRow.uid, 1, 4) = "OCR-" Set tCount = tCount + 1
        }
    }
    Return tCount
}

/// The number of kit lots (not game rows) whose quantity, as the data API lists it, differs from the starting snapshot's.
ClassMethod LoweredLots() As %Integer
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords(..#LOTAPI, .tStock, 1000))
    Set tCount = 0, tIter = tStock.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        If $Extract(tLot.uid, 1, 4) = "OCR-" Continue
        Set tSnap = ##class(OcuRush.Engine.Snapshot).Row(..#LOTTABLE, tLot.uid)
        If $IsObject(tSnap) && (tSnap.quantity '= tLot.quantity) Set tCount = tCount + 1
    }
    Return tCount
}

/// The part <var>part</var> of the figures <var>figures</var> (<method>CubeFigures</method> as a dynamic object), named by its keys joined with dots, as JSON
/// text for an object and as the value otherwise; "" when the figures have no such part.
ClassMethod FigurePart(figures As %DynamicObject, part As %String) As %String
{
    Set tValue = figures
    For i = 1:1:$Length(part, ".") {
        Set tValue = $Select($IsObject(tValue): tValue.%Get($Piece(part, ".", i)), 1: "")
    }
    Return $Select($IsObject(tValue): tValue.%ToJSON(), 1: tValue)
}

/// The figures the product's cubes give, as one JSON text: each supplier's on-time share and counts, the lot of each part the next-lot route would serve on the
/// season's day-zero date, the values of the humidity and the expiry KPIs, and the fact count of the latest build of each of OcuRush's cubes.
ClassMethod CubeFigures() As %String
{
    $$$ThrowOnError(##class(OcuRush.Engine.Suppliers).OnTime(.tShares))
    $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords(..#LOTAPI, .tStock))
    Set tNext = {}, tIter = tStock.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        Set tItems(tLot.productId) = ""
    }
    Set tItem = ""
    For {
        Set tItem = $Order(tItems(tItem))
        Quit:tItem=""
        Set tLot = ##class(OcuRush.Engine.Lots).Next(tStock, tItem, tSeason.dayZero)
        Do tNext.%Set(tItem, $Select($IsObject(tLot): tLot.uid _ "/" _ tLot.quantity, 1: ""))
    }
    Set tKpis = {}
    For tName = "OcuRushHumidity", "OcuRushExpiry" {
        $$$ThrowOnError(##class(OcuRush.Product.Issues).KpiValue(tName, .tValue))
        Do tKpis.%Set(tName, tValue)
    }
    Set tCubes = {}, tIter = ##class(OcuRush.Install.CustomObjects).List().cubes.%GetIterator()
    While tIter.%GetNext(, .tCube) {
        Do tCubes.%Set(tCube, ##class(OcuRush.Product.Cubes).LatestCubeBuild(tCube).size)
    }
    Return {"onTime": (tShares), "next": (tNext), "kpis": (tKpis), "cubes": (tCubes)}.%ToJSON()
}

/// A snapshot that holds no rows for the shipments table (one taken for an older registry) does not stop a reset: the table's rows
/// that are not game rows are skipped. The 110 trucks in transit are still in transit after the reset.
Method TestAnOlderSnapshotWithoutTheShipmentRowsIsSkipped()
{
    Set tTable = "SC_Data.SupplyShipment"
    Kill tSaved
    Merge tSaved = ^OcuRush.Snapshot("rows", tTable)
    Do $$$AssertTrue($Data(tSaved) > 1, "the snapshot holds the shipment rows")
    Kill ^OcuRush.Snapshot("rows", tTable)
    Set tSC = ##class(OcuRush.Engine.Reset).Reset()
    Kill ^OcuRush.Snapshot("rows", tTable)
    Merge ^OcuRush.Snapshot("rows", tTable) = tSaved
    Do $$$AssertStatusOK(tSC, "the reset succeeds with no shipment rows in the snapshot")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 0, "the game is ready")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("supplyshipments", .tShipped, 1000, , {"status": "Shipped"}), "the trucks in transit are read")
    Do $$$AssertEquals($Select($IsObject($Get(tShipped)): tShipped.%Size(), 1: -1), 110, "every truck is still in transit")
    Do $$$AssertEquals(..Unclean(), "", "the start is clean with the snapshot put back")
}

/// A truck the world step landed is out of the shipments table's scope, so the reset patches it back with its snapshot row; when
/// the product refuses that patch the reset stops with an error that names the shipment or the table and the game stays
/// <b>resetting</b>. Once the snapshot row is right again the next reset succeeds and the 110 trucks are in transit.
Method TestAScopedRestoreThatCannotPatchARowStaysResetting()
{
    Set tTable = "SC_Data.SupplyShipment"
    Do $$$AssertStatusOK(##class(OcuRush.Test.World).Step(1, .tPlan), "day 1 is planned and applied")
    If '$IsObject($Get(tPlan)) || (tPlan.arrivals.%Size() < 1) {
        Do $$$AssertFailure("day 1 landed no truck")
        Return
    }
    Set tUid = tPlan.arrivals.%Get(0).uid
    Set tRow = $Get(^OcuRush.Snapshot("rows", tTable, tUid))
    Do $$$AssertTrue(tRow '= "", "the snapshot holds the landed truck's row")
    If tRow = "" Return
    Set tBad = {}.%FromJSON(tRow)
    Set tBad.noSuchColumn = 1
    Set ^OcuRush.Snapshot("rows", tTable, tUid) = tBad.%ToJSON()
    Set tSC = ##class(OcuRush.Engine.Reset).Reset()
    Set ^OcuRush.Snapshot("rows", tTable, tUid) = tRow
    Do $$$AssertStatusNotOK(tSC, "the reset cannot patch the truck back")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ tTable) || (tText [ tUid), "the error names the table or the shipment")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 1, "the game stays resetting")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the next reset succeeds")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 0, "the game is ready again")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("supplyshipments", .tShipped, 1000, , {"status": "Shipped"}), "the trucks in transit are read")
    Do $$$AssertEquals($Select($IsObject($Get(tShipped)): tShipped.%Size(), 1: -1), 110, "every truck is in transit again")
}

/// A snapshot truck that the SQL restore finds in no row (the snapshot holds a shipment the table does not) stops the reset with an error that names
/// the table and the shipment, and the game stays <b>resetting</b>; once the snapshot is right the next reset succeeds. The work unit of the data
/// API's calls (<method>OcuRush.Engine.Reset.RestoreRow</method>) fails a delete of a record the product does not hold, and refuses an action it does
/// not know.
Method TestAResetStopsWhenARestoreWritesNoRow()
{
    Set tTable = "SC_Data.SupplyShipment", tUid = "NOSUCH-SHIPMENT-1"
    Set ^OcuRush.Snapshot("rows", tTable, tUid) = {"status": "Shipped", "actualTimeOfArrival": null, "updatedEta": null}.%ToJSON()
    Set tSC = ##class(OcuRush.Engine.Reset).Reset()
    Kill ^OcuRush.Snapshot("rows", tTable, tUid)
    Do $$$AssertStatusNotOK(tSC, "the reset cannot restore a truck that no row holds")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ tTable) && (tText [ tUid), "the error names the table and the shipment")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 1, "the game stays resetting")
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Reset).RestoreRow("supplyshipments", tTable, "delete", tUid, ""), "a delete of a record the product does not hold fails")
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Reset).RestoreRow("supplyshipments", tTable, "other", tUid, ""), "an action the reset does not know fails")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the next reset succeeds")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 0, "the game is ready again")
    Do $$$AssertEquals(..Unclean(), "", "the start is clean again")
}

/// A truck whose snapshot row holds more than the registry's columns at their starting values is not restored by SQL: its patch goes through the data API, as
/// before the SQL restore. A snapshot row with a non-null <b>updatedEta</b> for one landed truck and one with a non-null <b>actualTimeOfArrival</b> for another make the
/// reset (through <class>OcuRush.Test.ResetDouble</class>, which stops it after the tables are restored) send exactly two <b>PATCH</b> calls for the trucks, both
/// answered with a status below 300, and no more: the other 87 landed trucks go back by SQL. The two trucks hold their snapshot times then; with the snapshot rows put back,
/// the next reset puts them back by SQL, and the fingerprint is the starting one.
Method TestARowTheSQLRestoreCannotTakeIsPatchedThroughTheDataAPI()
{
    Set tTable = "SC_Data.SupplyShipment", tTrucks = ..#DATAPATH _ "supplyshipments/"
    Do $$$AssertStatusOK(##class(OcuRush.Test.World).Step(1, .tPlan), "day 1 is planned and applied")
    If '$IsObject($Get(tPlan)) || (tPlan.arrivals.%Size() < 3) {
        Do $$$AssertFailure("day 1 landed fewer than three trucks")
        Return
    }
    Set tEta = tPlan.arrivals.%Get(0).uid, tArrival = tPlan.arrivals.%Get(1).uid
    Set tEtaRow = $Get(^OcuRush.Snapshot("rows", tTable, tEta)), tArrivalRow = $Get(^OcuRush.Snapshot("rows", tTable, tArrival))
    Do $$$AssertTrue((tEtaRow '= "") && (tArrivalRow '= ""), "the snapshot holds both landed trucks' rows")
    If (tEtaRow = "") || (tArrivalRow = "") Return
    Set tTimed = {}.%FromJSON(tEtaRow)
    Do tTimed.%Set("updatedEta", "2026-12-17T09:00:00Z")
    Set ^OcuRush.Snapshot("rows", tTable, tEta) = tTimed.%ToJSON()
    Set tTimed = {}.%FromJSON(tArrivalRow)
    Do tTimed.%Set("actualTimeOfArrival", "2026-12-14T09:00:00Z")
    Set ^OcuRush.Snapshot("rows", tTable, tArrival) = tTimed.%ToJSON()
    Set tMark = ..Count("SELECT MAX(ID) FROM OcuRush_Store.CallLog")
    Set tSC = ##class(OcuRush.Test.ResetDouble).Reset()
    Set ^OcuRush.Snapshot("rows", tTable, tEta) = tEtaRow
    Set ^OcuRush.Snapshot("rows", tTable, tArrival) = tArrivalRow
    Do $$$AssertStatusNotOK(tSC, "the double's reset stops after the tables are restored")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE ID > ? AND Method = 'PATCH' AND Path %STARTSWITH ? AND Status < 300", tMark, tTrucks), 2, "two trucks were patched through the data API, and the product took both")
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE ID > ? AND Method = 'PATCH' AND Path %STARTSWITH ?", tMark, tTrucks), 2, "and no other truck was patched")
    Set tOwn = "SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE ID > ? AND Method = 'PATCH' AND Path %STARTSWITH ?"
    Do $$$AssertEquals(..Count(tOwn, tMark, tTrucks _ tEta) _ "|" _ ..Count(tOwn, tMark, tTrucks _ tArrival), "1|1", "the two are the trucks whose snapshot rows held a time")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the next reset succeeds")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 0, "the game is ready again")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", tEta, .tBack), "the first truck is read")
    Do $$$AssertEquals(tBack.status _ "|" _ tBack.%IsDefined("updatedEta"), "Shipped|0", "it is in transit with no updated arrival")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord("supplyshipments", tArrival, .tBack), "the second truck is read")
    Do $$$AssertEquals(tBack.status _ "|" _ tBack.%IsDefined("actualTimeOfArrival"), "Shipped|0", "it is in transit with no arrival time")
    Do $$$AssertEquals(..Unclean(), "", "the start is clean")
}

/// A kit lot that no longer holds the quantity the reset listed stops the reset: the SQL restore writes no row, and the error names the table and the lot. The game stays
/// <b>resetting</b>, the lot keeps its lowered quantity, and the next reset puts the quantity back. <class>OcuRush.Test.ResetRowDouble</class> lists the lot one below what it holds.
Method TestAResetStopsWhenALotNoLongerHoldsTheListedQuantity()
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords(..#LOTAPI, .tStock))
    Set tUid = "", tQuantity = 0, tIter = tStock.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        If tLot.quantity >= 3 Set tUid = tLot.uid, tQuantity = tLot.quantity Quit
    }
    Do $$$AssertTrue(tUid '= "", "the kit holds a lot of at least 3 units")
    If tUid = "" Return
    Do $$$AssertStatusOK(##class(OcuRush.Product.World).SetLotQuantity(tUid, tQuantity, tQuantity - 1), "the lot is lowered by 1")
    Do ##class(OcuRush.Test.ResetRowDouble).Lowered(tUid)
    Set tSC = ##class(OcuRush.Test.ResetRowDouble).Reset()
    Do ##class(OcuRush.Test.ResetRowDouble).Clear()
    Do $$$AssertStatusNotOK(tSC, "the reset cannot restore a lot that does not hold the listed quantity")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ ..#LOTTABLE) && (tText [ tUid), "the error names the table and the lot")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 1, "the game stays resetting")
    Do $$$AssertEquals(..Lot(tUid).quantity, tQuantity - 1, "the lot keeps the quantity it held")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the next reset succeeds")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 0, "the game is ready again")
    Do $$$AssertEquals(..Lot(tUid).quantity, tQuantity, "the lot holds its snapshot quantity again")
    Do $$$AssertEquals(..Unclean(), "", "the start is clean")
}

/// A delete the product refuses in a worker stops the reset: <class>OcuRush.Test.ResetRowDouble</class> lists a game event the product does not hold, so its delete through
/// the data API fails in one of the workers, and the reset ends with an error that names the table. The game stays <b>resetting</b>, and the next reset succeeds.
Method TestAResetStopsWhenADeleteFailsInAWorker()
{
    Set tTable = "SC_Data.RushEvent"
    Do ##class(OcuRush.Test.ResetRowDouble).Phantom()
    Set tSC = ##class(OcuRush.Test.ResetRowDouble).Reset()
    Do ##class(OcuRush.Test.ResetRowDouble).Clear()
    Do $$$AssertStatusNotOK(tSC, "the reset cannot delete a row the product does not hold")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ tTable, "the error names the table")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 1, "the game stays resetting")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the next reset succeeds")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 0, "the game is ready again")
    Do $$$AssertEquals(..Unclean(), "", "the start is clean")
}

/// The run number goes back only to an earlier run, and never while a reset is in progress (AD-5 as amended, U-70:
/// <method>OcuRush.Engine.Reset.RestoreRun</method>, which only the installer's warm-up calls). A run above the current one, a negative run and a run
/// that is not a whole number are refused and change nothing. After a new game, a reset that stops (<class>OcuRush.Test.ResetDouble</class>) leaves the
/// game <b>resetting</b>, and the run is not set back then; once the next reset has finished it is, and the next new game is the run after it.
Method TestTheRunGoesBackOnlyToAnEarlierRunAndNeverDuringAReset()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Reset).RestoreRun(tRun + 1), "a run above the current one is refused")
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Reset).RestoreRun(-1), "a negative run is refused")
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Reset).RestoreRun("1.5"), "a run that is not a whole number is refused")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "the refused calls changed nothing")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).NewGame(.tNew), "a new game starts")
    Do $$$AssertEquals(tNew, tRun + 1, "it is one run higher")
    Do ##class(OcuRush.Test.ResetDouble).Clear()
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.ResetDouble).Reset(), "the double's reset stops")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 1, "the game stays resetting")
    Do $$$AssertStatusNotOK(##class(OcuRush.Engine.Reset).RestoreRun(tRun), "the run is not set back while a reset is in progress")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "and it is unchanged")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the next reset finishes")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).RestoreRun(tRun), "an earlier run is set back once no reset is in progress")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "the run is the earlier one")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).NewGame(.tNext), "the next new game starts")
    Do $$$AssertEquals(tNext, tRun + 1, "it is the run after the earlier one")
    Do ##class(OcuRush.Test.ResetDouble).Clear()
}

/// The starting fingerprint is the kit: 120 lots with 122783 units, no game row anywhere, an empty ledger cube, no
/// issue and no analysis.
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
    Do $$$AssertEquals(tFingerprint.analyses, 0, "no analysis")
}

}
