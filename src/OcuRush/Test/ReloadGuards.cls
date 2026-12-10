/// Pins the guards under the reload (Story 5.1): DW-120, a snapshot taken for a reset registry that lacked a table the registry now lists with columns (here
/// <b>SC_Data.SupplyShipment</b>, whose rows the snapshot never kept): after a played day, when the trucks have landed, <method>OcuRush.Install.Installer.ActivateSeason</method>
/// and <method>OcuRush.Install.Installer.ReloadContent</method> are both refused with the table named and change nothing (the landed trucks, the signature, the
/// snapshot rows and the day are kept), while a game at day 0 is reset and the snapshot is taken again, with the 110 shipments in transit and the current signature; a played game
/// with the current registry is not refused. DW-104: with the turn held in another process, <method>OcuRush.Install.Installer.StepNewGame</method> and an activation that would
/// take the snapshot again return the busy words and change nothing, and the installer's activation step holds the turn for the whole activation. <method>OcuRush.Engine.Seat.Held</method> and <method>OcuRush.Engine.Turn.Hold</method> read and take what they name. The data
/// API name of every kit manifest entry answers for a uid that <method>OcuRush.Product.Dataset.KitTableUids</method> lists, and that method refuses a name that is not a table of
/// SC_Data and an empty prefix. It resets, so it runs only on a throwaway stack.
Class OcuRush.Test.ReloadGuards Extends OcuRush.Test.GameCase
{

/// The table whose rows the old registry of the tests lacked.
Parameter TABLE = "SC_Data.SupplyShipment";

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// Empties the seat and stops a stale lock holder, then the base class's start.
Method OnBeforeOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Do ##class(OcuRush.Engine.Seat).Clear()
    Return ##super(testname)
}

/// Stops the lock holder and empties the seat, then the base class puts the snapshot back and resets.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Do ##class(OcuRush.Engine.Seat).Clear()
    Return ##super(testname)
}

/// Makes the snapshot the one of a registry that lacked <parameter>TABLE</parameter>: its signature is the current registry without that table's entry, and the snapshot
/// holds none of the table's rows.
ClassMethod LackTable()
{
    Set tOld = [], tIter = ##class(OcuRush.Engine.ResetRegistry).Tables().%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If tEntry.table '= ..#TABLE Do tOld.%Push(tEntry)
    }
    Set ^OcuRush.Snapshot("signature") = tOld.%ToJSON()
    Kill ^OcuRush.Snapshot("rows", ..#TABLE)
}

/// The number of trucks in transit (the registry's scope of the table: status <b>Shipped</b>), read through the data API.
ClassMethod InTransit() As %Integer
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("supplyshipments", .tRows, 1000, "", {"status": "Shipped"}))
    Return tRows.%Size()
}

/// What an activation or a reload that is refused must leave as it was: the signature, the number of snapshot rows of the table, the day and the trucks in transit, as one string.
ClassMethod Kept() As %String
{
    Do ##class(OcuRush.Engine.Snapshot).RowCounts(.tCounts)
    Return $Get(^OcuRush.Snapshot("signature")) _ "|" _ +$Get(tCounts(..#TABLE)) _ "|" _ ##class(OcuRush.Store.Game).Current().Day _ "|" _ ..InTransit() _ "|" _ ##class(OcuRush.Engine.Reset).Run()
}

/// AC6 (DW-120): after a played day, with trucks landed, an activation and a reload are refused with <b>SC_Data.SupplyShipment</b> named when the snapshot's registry lacked it, and
/// the signature, the snapshot, the day, the run and the trucks that landed are kept.
Method TestAPlayedGameRefusesAnOldRegistryThatLackedATable()
{
    Do ..LackTable()
    Do $$$AssertEquals(##class(OcuRush.Engine.Snapshot).Matches(##class(OcuRush.Season.Active).Dataset()), 0, "the snapshot is for another registry")
    Set tAtStart = ..InTransit()
    Do ..PlayDayOne()
    Set tLanded = ..InTransit()
    Do $$$AssertTrue(tLanded < tAtStart, "trucks landed on day 1: " _ tAtStart _ " in transit before, " _ tLanded _ " after")
    Set tKept = ..Kept()
    Set tSC = ..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON)
    Do $$$AssertStatusNotOK(tSC, "the activation is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ ..#TABLE, "the refusal names the table: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals($System.Status.GetOneStatusText(tSC), "The starting snapshot was taken for a reset registry that did not list SC_Data.SupplyShipment (status, actualTimeOfArrival, updatedEta), and a day has been played since the last reset, so that table cannot be put back. Nothing was changed. Install a fresh instance to activate the season.", "the refusal holds the ruled words (R-e), byte for byte")
    Do $$$AssertEquals(tText, "", "the activation printed nothing")
    Do $$$AssertEquals(..Kept(), tKept, "the activation changed nothing: the signature, the snapshot rows, the day, the trucks and the run")
    Set tSC = ..CallText("OcuRush.Install.Installer", "ReloadContent", .tText, ..#SEASON)
    Do $$$AssertStatusNotOK(tSC, "the reload is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ ..#TABLE, "the refusal names the table: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(..Kept(), tKept, "the reload changed nothing: the signature, the snapshot rows, the day, the trucks and the run")
}

/// AC6 (DW-120): with the same snapshot at day 0, ready, the activation resets to the old snapshot and takes a new one: the signature is the current registry's, the snapshot holds
/// the 110 shipments in transit, and the trucks in transit are still 110.
Method TestADayZeroGameRetakesAnOldRegistry()
{
    Do ..LackTable()
    Set tSC = ..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON)
    Do $$$AssertStatusOK(tSC, "the activation succeeds: " _ tText)
    Do $$$AssertTrue(tText [ "Snapshot: taken for dataset ", "the snapshot is taken: " _ tText)
    Do $$$AssertEquals($Get(^OcuRush.Snapshot("signature")), ##class(OcuRush.Engine.ResetRegistry).Signature(), "the signature is the current registry's")
    Do ##class(OcuRush.Engine.Snapshot).RowCounts(.tCounts)
    Do $$$AssertEquals(+$Get(tCounts(..#TABLE)), 110, "the snapshot holds the 110 shipments in transit")
    Do $$$AssertEquals(..InTransit(), 110, "110 trucks are in transit")
    Do $$$AssertTrue(##class(OcuRush.Engine.Snapshot).Matches(##class(OcuRush.Season.Active).Dataset()), "the snapshot matches")
}

/// A played game whose snapshot was taken for the current registry is not refused by the guard: <method>OcuRush.Engine.Reset.Precondition</method> with an old registry is OK after a played
/// day, and so is a reset to that snapshot.
Method TestAPlayedGameWithTheCurrentRegistryIsNotRefused()
{
    Do ..PlayDayOne()
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).RegistryGap(), "", "the registry has no gap")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Precondition(1), "the precondition holds after a played day")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(1), "the reset to the snapshot succeeds")
}

/// A registry whose entry for the table lists other columns or another scope is a gap too, and an unreadable signature covers nothing.
Method TestAChangedEntryAndAnUnreadableSignatureAreGaps()
{
    Set tSignature = ##class(OcuRush.Engine.ResetRegistry).Tables().%ToJSON()
    Set tOld = {}.%FromJSON(tSignature)
    Set tIter = tOld.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If tEntry.table = ..#TABLE Do tEntry.%Set("scope", {"status": "Delivered"})
    }
    Set ^OcuRush.Snapshot("signature") = tOld.%ToJSON()
    Do $$$AssertTrue(##class(OcuRush.Engine.Reset).RegistryGap() [ ..#TABLE, "another scope is a gap")
    Set ^OcuRush.Snapshot("signature") = "not json"
    Do $$$AssertNotEquals(##class(OcuRush.Engine.Reset).RegistryGap(), "", "an unreadable signature is a gap")
    Set ^OcuRush.Snapshot("signature") = tSignature
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).RegistryGap(), "", "the current signature is no gap")
}

/// AC7 (DW-104): with the turn held in another process, a new game through <method>OcuRush.Install.Installer.StepNewGame</method> and an activation that would take the snapshot again
/// both return the busy words and change nothing: the run, the game and the snapshot are as they were.
Method TestTheTurnHeldElsewhereRefusesTheNewGameAndARegistryChange()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tGame = ##class(OcuRush.Store.Game).Current().Status _ "|" _ ##class(OcuRush.Store.Game).Current().Day
    Do $$$AssertStatusOK(##class(OcuRush.Test.WorldLock).StartHolder("OcuRush.Engine.TurnLock"), "another process holds the turn")
    If $Get(^OcuRush.Test.WorldLock) '= "held" Return
    Set tSC = ..CallText("OcuRush.Install.Installer", "StepNewGame", .tText, "", "")
    Do $$$AssertStatusNotOK(tSC, "the new game is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ ##class(OcuRush.Engine.Turn).#BUSYTEXT, "with the busy words: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "the run is unchanged")
    Set ^OcuRush.Snapshot("signature") = "[]"
    Set tKept = ..Kept()
    Set tSC = ..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON)
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Do $$$AssertStatusNotOK(tSC, "the activation that takes the snapshot again is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ ##class(OcuRush.Engine.Turn).#BUSYTEXT, "with the busy words: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(..Kept(), tKept, "nothing changed: the signature, the snapshot rows, the day, the trucks and the run")
    Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Status _ "|" _ ##class(OcuRush.Store.Game).Current().Day, tGame, "the game is as it was")
}

/// DW-104: the installer's activation step holds the turn for the whole activation, so that no player request runs between the reset and the new snapshot: with the turn held
/// in another process, <method>OcuRush.Install.Installer.StepActivateSeason</method> returns the busy words, prints nothing and changes nothing, even with a snapshot that
/// matches, where the activation would reset nothing; with the turn free it succeeds, keeps the snapshot and gives the turn back.
Method TestTheInstallersActivationHoldsTheTurn()
{
    Set tKept = ..Kept()
    Do $$$AssertTrue(##class(OcuRush.Engine.Snapshot).Matches(##class(OcuRush.Season.Active).Dataset()), "the snapshot matches, so the activation would reset nothing")
    Do $$$AssertStatusOK(##class(OcuRush.Test.WorldLock).StartHolder("OcuRush.Engine.TurnLock"), "another process holds the turn")
    If $Get(^OcuRush.Test.WorldLock) '= "held" Return
    Set tSC = ..CallText("OcuRush.Install.Installer", "StepActivateSeason", .tText, "", "test")
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Do $$$AssertStatusNotOK(tSC, "the installer's activation is refused while the turn is held elsewhere")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ ##class(OcuRush.Engine.Turn).#BUSYTEXT, "the refusal holds the busy words")
    Do $$$AssertEquals(tText, "", "the refused activation printed nothing")
    Do $$$AssertEquals(..Kept(), tKept, "nothing changed: the signature, the snapshot rows, the day, the trucks and the run")
    Set tSC = ..CallText("OcuRush.Install.Installer", "StepActivateSeason", .tText, "", "test")
    Do $$$AssertStatusOK(tSC, "with the turn free the installer's activation succeeds")
    Do $$$AssertTrue(tText [ "already taken", "the matching snapshot is kept")
    Do $$$AssertEquals(##class(OcuRush.Engine.TurnLock).Held(), 0, "the turn is given back")
}

/// <method>OcuRush.Engine.Turn.Hold</method> takes the turn and <method>OcuRush.Engine.Turn.Free</method> gives it back, one hold for each call; <method>OcuRush.Engine.Seat.Held</method> is 1 while
/// the seat holds a player and 0 when it is empty or holds only a place.
Method TestHoldAndFreeAndTheSeatRead()
{
    Do $$$AssertEquals(##class(OcuRush.Engine.TurnLock).Held(), 0, "the turn is not held at the start")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Turn).Hold(), "the turn is held")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Turn).Hold(), "and held again")
    Do ##class(OcuRush.Engine.Turn).Free()
    Do $$$AssertEquals(##class(OcuRush.Engine.TurnLock).Held(), 1, "one free leaves it held")
    Do ##class(OcuRush.Engine.Turn).Free()
    Do $$$AssertEquals(##class(OcuRush.Engine.TurnLock).Held(), 0, "the second free gives it back")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Held(), 0, "an empty seat is not held")
    Do $$$AssertNotEquals(..Queued(), "", "a place joins")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Held(), 0, "a place is not the seat")
    Do ##class(OcuRush.Engine.Seat).Clear()
    Do $$$AssertNotEquals(..Seated(), "", "a player is seated")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Held(), 1, "the seat is held")
}

/// The data API name of each of the 17 kit manifest entries answers <b>GetRecord</b> for a uid that <method>OcuRush.Product.Dataset.KitTableUids</method> lists for a one-character prefix, with
/// the same uid in the record; the method refuses a name that is not a table of SC_Data and an empty prefix, and returns nothing for a prefix no row has.
Method TestEveryManifestApiAnswersForAUidTheTableLists()
{
    Set tChars = "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ", tChecked = 0
    Set tIter = ##class(OcuRush.Install.KitManifest).Get().files.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tUid = ""
        For i = 1:1:$Length(tChars) {
            Set tSC = ##class(OcuRush.Product.Dataset).KitTableUids(tEntry.table, $Extract(tChars, i), .tUids)
            If $$$ISERR(tSC) Quit
            If tUids.%Size() Set tUid = tUids.%Get(0) Quit
        }
        Do $$$AssertNotEquals(tUid, "", tEntry.table _ " lists a uid")
        If tUid = "" Continue
        Set tRead = ##class(OcuRush.Product.Dataset).GetRecord(tEntry.api, tUid, .tRecord, "", .tHttp)
        Do $$$AssertStatusOK(tRead, tEntry.api _ " reads a record of " _ tEntry.table)
        Do $$$AssertEquals(tHttp, 200, tEntry.api _ " answers 200")
        Do $$$AssertEquals($Select($IsObject($Get(tRecord)): tRecord.uid, 1: ""), tUid, tEntry.api _ " answers the record that was asked for")
        Set tChecked = tChecked + 1
    }
    Do $$$AssertEquals(tChecked, 17, "all 17 entries were checked")
    Do $$$AssertStatusNotOK(##class(OcuRush.Product.Dataset).KitTableUids("OcuRush_Store.CallLog", "A", .tNone), "a table outside SC_Data is refused")
    Do $$$AssertStatusNotOK(##class(OcuRush.Product.Dataset).KitTableUids("SC_Data.Carrier", "", .tNone), "an empty prefix is refused")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).KitTableUids("SC_Data.Carrier", "no-such-prefix-", .tNone), "a prefix that no row has is no error")
    Do $$$AssertEquals(tNone.%Size(), 0, "and lists no uid")
}

}
