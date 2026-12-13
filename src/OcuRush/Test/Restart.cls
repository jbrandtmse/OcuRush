/// Pins the start duty (<class>OcuRush.Engine.Restart</class>, AD-18) on an installed instance whose active season is <b>fixture-3day</b>: when the duty is due (<b>^OcuRush.Start("done")</b>
/// defined and not the start of the production now, no failure within 30 seconds), that an install is never due, that a run clears the seat and the queue, resets a game that left its start,
/// gives the service user a new password that signs in, records the start as done and writes one <b>restart</b> row; that a game at day 0 that is not <b>resetting</b> runs no reset, and one that is gets a new game; that
/// the duty purges the engine log; and that a failure writes a <b>restart-failed</b> row, keeps the start undone and is tried again after 30 seconds. Each test puts back the record of the start, the seat, the snapshot's signature and the
/// service user's pair as it found them (the pair is made again by a run of the duty). It resets, so it runs only on a throwaway stack.
Class OcuRush.Test.Restart Extends OcuRush.Test.GameCase
{

/// The snapshot's signature as <method>BreakSignature</method> found it; "" when it did not break it.
Property Signature As %String;

/// 1 while the signature is broken.
Property Broken As %Boolean [ InitialExpression = 0 ];

/// Keeps the record of the start, empties the seat, then the base class's set-up; the test then holds the engine's turn, so that the production's own start duty (a pass of <b>OcuRush Entry</b>)
/// cannot run while the test makes the duty due.
Method OnBeforeOneTest(testname As %String) As %Status
{
    Kill ^||OcuRush.Test.Restart
    Merge ^||OcuRush.Test.Restart = ^OcuRush.Start
    Do ##class(OcuRush.Engine.Seat).Clear()
    Set tSC = ##super(testname)
    If $$$ISOK(tSC) Set tSC = ##class(OcuRush.Engine.Turn).Hold()
    Return tSC
}

/// Puts back the signature, the record of the start and the seat, gives back the turn, then the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    If ..Broken {
        Set ^OcuRush.Snapshot("signature") = ..Signature
        Set ..Broken = 0
    }
    Do ..PutLogBack()
    Kill ^OcuRush.Start
    Merge ^OcuRush.Start = ^||OcuRush.Test.Restart
    Kill ^||OcuRush.Test.Restart
    Do ##class(OcuRush.Engine.Seat).Clear()
    Do ##class(OcuRush.Engine.Turn).Free()
    Return ##super(testname)
}

/// The digest of the service user's credential's password (never the password).
ClassMethod Digest() As %String
{
    Return ##class(OcuRush.Product.ServiceUser).ServiceUserState().passwordDigest
}

/// Makes the duty due: the record says the start the duty finished for was another.
Method MakeDue()
{
    Set ^OcuRush.Start("done") = "an earlier start"
    Kill ^OcuRush.Start("retry")
}

/// <b>Due</b> is 0 with no record of a start, 0 when the record is the start now, 1 when it is another, 0 for 30 seconds after a failure and 1 after that, and 1 for a failure stamp
/// later than the clock (the counter started again). It writes nothing.
Method TestDueCases()
{
    Set tClass = "OcuRush.Engine.Restart"
    Kill ^OcuRush.Start
    Do $$$AssertEquals($ClassMethod(tClass, "Due"), 0, "no record of a start: not due")
    Set ^OcuRush.Start("done") = ##class(OcuRush.Product.Production).ProductionStartedAt()
    Do $$$AssertEquals($ClassMethod(tClass, "Due"), 0, "the start now is the recorded one: not due")
    Do $$$AssertEquals($ClassMethod(tClass, "Ready"), 1, "and the server is ready")
    Set ^OcuRush.Start("done") = "an earlier start"
    Do $$$AssertEquals($ClassMethod(tClass, "Due"), 1, "another start is recorded: due")
    Do $$$AssertEquals($ClassMethod(tClass, "Ready"), 0, "and the server is not ready")
    Merge tBefore = ^OcuRush.Start
    Do $ClassMethod(tClass, "Due")
    Merge tAfter = ^OcuRush.Start
    Do $$$AssertEquals($Get(tAfter("done")) _ "|" _ $Data(tAfter("retry")), $Get(tBefore("done")) _ "|" _ $Data(tBefore("retry")), "Due wrote nothing")
    Set ^OcuRush.Start("retry") = ##class(OcuRush.Engine.Seat).Clock() - 10
    Do $$$AssertEquals($ClassMethod(tClass, "Due"), 0, "10 seconds after a failure: not due")
    Set ^OcuRush.Start("retry") = ##class(OcuRush.Engine.Seat).Clock() - 29
    Do $$$AssertEquals($ClassMethod(tClass, "Due"), 0, "29 seconds after it: not due")
    Set ^OcuRush.Start("retry") = ##class(OcuRush.Engine.Seat).Clock() - 31
    Do $$$AssertEquals($ClassMethod(tClass, "Due"), 1, "31 seconds after it: due")
    Set ^OcuRush.Start("retry") = ##class(OcuRush.Engine.Seat).Clock() + 1000
    Do $$$AssertEquals($ClassMethod(tClass, "Due"), 1, "a stamp later than the clock counts as expired: due")
}

/// An install is never due: with the record removed, as the installer does when it begins, the duty is not due and a run changes nothing (the password's digest, the seat and the log are as they were);
/// the installer's last step records the start now, and the duty is then not due either.
Method TestAnInstallIsNeverDue()
{
    Kill ^OcuRush.Start("done")
    Set tToken = ##class(OcuRush.Engine.Seat).NewToken(), tDigest = ..Digest(), tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Join(tToken), "a visitor joins")
    Do $$$AssertEquals(##class(OcuRush.Engine.Restart).Due(), 0, "with no record the duty is not due")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Restart).Run(), "a run returns OK")
    Do $$$AssertEquals(..Digest() _ "|" _ ##class(OcuRush.Engine.Reset).Run() _ "|" _ ##class(OcuRush.Engine.Seat).Status().queue, tDigest _ "|" _ tRun _ "|1", "and changes the password, the run and the queue not at all")
    Do $$$AssertEquals(..LogRows("OcuRush.Engine.Restart:Run").%Size(), 0, "and writes no row")
    Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).StepStart("", "local"), "the installer's last step runs")
    Do $$$AssertEquals(##class(OcuRush.Engine.Restart).Due(), 0, "after it the duty is not due")
}

/// A start after a game that left its start: a seated player, a visitor waiting and a game at day 1. The duty clears the seat and the queue, starts a new game (the run is one higher, the game
/// at day 0 and the starting fingerprint), gives the service user a new password that the gateway signs in with, records the start and writes one <b>restart</b> row; the old token reads <b>none</b>.
Method TestTheDutyClearsTheSeatAndTheQueueAndResetsAGameThatLeftItsStart()
{
    Do ..PlayDayOne()
    Set tA = ##class(OcuRush.Engine.Seat).NewToken(), tB = ##class(OcuRush.Engine.Seat).NewToken()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Join(tA), "a visitor joins")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.WorldLock).Take(), "the world lock is taken")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Admit(), 1, "and the visitor is seated")
    Do ##class(OcuRush.Engine.WorldLock).Release()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Join(tB), "another visitor waits")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Status().seat _ "|" _ ##class(OcuRush.Engine.Seat).Status().queue, "taken|1", "the seat is taken and one place waits")
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tDigest = ..Digest()
    Do ..MakeDue()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Restart).Run(), "the duty runs")
    Do $$$AssertEquals(##class(OcuRush.Engine.Restart).Ready(), 1, "the server is ready")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Status().seat _ "|" _ ##class(OcuRush.Engine.Seat).Status().queue, "free|0", "the seat is free and nobody waits")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).View(tA).status _ "|" _ ##class(OcuRush.Engine.Seat).View(tB).status, "none|none", "the old tokens read none")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "the run is one higher")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Status, "0|ready", "the game is at day 0, ready")
    Set tUnclean = ..Unclean()
    Do $$$AssertEquals(tUnclean, "", "at the starting fingerprint: " _ tUnclean)
    Do $$$AssertTrue((..Digest() '= "") && (..Digest() '= tDigest), "the service user has a new password")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("GET", "/api/SC/scmodel/v1/objects", , .tReply), "which the gateway signs in with")
    Do $$$AssertEquals(##class(OcuRush.Engine.Restart).Due(), 0, "the duty is not due again for this start")
    Set tRows = ..LogRows("OcuRush.Engine.Restart:Run", "restart")
    Do $$$AssertEquals(tRows.%Size(), 1, "one restart row is written: " _ ..RowCodes(..LogRows(), 1))
}

/// A start after a game that never left day 0 (the first start of a container): the duty gives the password, clears the seat and writes its row, and starts no new game: the run is the same.
Method TestAnUntouchedDayZeroStartRunsNoReset()
{
    Set tToken = ##class(OcuRush.Engine.Seat).NewToken()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Join(tToken), "a visitor waits")
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tDigest = ..Digest()
    Do ..MakeDue()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Restart).Run(), "the duty runs")
    Do $$$AssertEquals(##class(OcuRush.Engine.Restart).Ready(), 1, "the server is ready")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "no new game was started: the run is the same")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Status().seat _ "|" _ ##class(OcuRush.Engine.Seat).Status().queue, "free|0", "the queue is cleared")
    Do $$$AssertTrue((..Digest() '= "") && (..Digest() '= tDigest), "the service user has a new password")
    Do $$$AssertEquals(..LogRows("OcuRush.Engine.Restart:Run", "restart").%Size(), 1, "one restart row is written")
}

/// The duty purges the engine log (<method>OcuRush.Engine.Log.Purge</method>, the kept days of the config): with a log of a row five days old and a row one day old, a run removes the old row and keeps the other.
Method TestTheDutyPurgesTheLogRowsOlderThanTheKeptDays()
{
    Do ..SetLogAside()
    Do ..PutLogRow(..LogAgo(5), "a row of the purge test", "purge-old")
    Do ..PutLogRow(..LogAgo(1), "a row of the purge test", "purge-kept")
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ..MakeDue()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Restart).Run(), "the duty runs")
    Do $$$AssertEquals(##class(OcuRush.Engine.Restart).Ready(), 1, "the server is ready")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "no new game ran, whose finish would also purge: the purge is the duty's own")
    Do $$$AssertEquals(..LogCount("purge-old"), 0, "the row older than the kept days is gone")
    Do $$$AssertEquals(..LogCount("purge-kept"), 1, "the row inside the kept days stays")
}

/// A start that finds a game at day 0 still marked <b>resetting</b> (a new game that the stop cut short) is not an untouched start: the duty starts a new game, so the run is one higher, the game is
/// <b>ready</b> and no reset is in progress.
Method TestADayZeroGameStillResettingGetsANewGame()
{
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertTrue($IsObject(tGame) && (tGame.Day = 0), "the game is at day 0")
    Set tGame.Status = "resetting"
    Do $$$AssertStatusOK(tGame.%Save(), "and is marked resetting")
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ..MakeDue()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Restart).Run(), "the duty runs")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "it started a new game: the run is one higher")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Status, "0|ready", "the game is at day 0, ready")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 0, "and no reset is in progress")
    Do $$$AssertEquals(##class(OcuRush.Engine.Restart).Ready(), 1, "the server is ready")
}

/// A duty that fails (the snapshot's signature is broken, so the game that left its start cannot be reset) returns the error, writes one <b>restart-failed</b> row, leaves the start undone (the server
/// is not ready) and is not due for 30 seconds; after that, with the signature back, it is due and finishes.
Method TestAFailureIsLoggedAndTriedAgainAfterThirtySeconds()
{
    Do ..PlayDayOne()
    Set ..Signature = $Get(^OcuRush.Snapshot("signature")), ..Broken = 1
    Set ^OcuRush.Snapshot("signature") = ..Signature _ "-broken"
    Do ..MakeDue()
    Set tSC = ##class(OcuRush.Engine.Restart).Run()
    Do $$$AssertStatusNotOK(tSC, "the duty fails")
    Do $$$AssertEquals(##class(OcuRush.Engine.Restart).Ready(), 0, "the server is not ready")
    Do $$$AssertEquals($Get(^OcuRush.Start("done")), "an earlier start", "the start is not recorded as done")
    Do $$$AssertEquals(..LogRows("OcuRush.Engine.Restart:Run", "restart-failed").%Size(), 1, "one restart-failed row is written")
    Do $$$AssertEquals(##class(OcuRush.Engine.Restart).Due(), 0, "the duty is not due at once")
    Set ^OcuRush.Start("retry") = ##class(OcuRush.Engine.Seat).Clock() - 31
    Do $$$AssertEquals(##class(OcuRush.Engine.Restart).Due(), 1, "it is due 31 seconds after the failure")
    Set ^OcuRush.Snapshot("signature") = ..Signature
    Set ..Broken = 0
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Restart).Run(), "the duty runs again and finishes")
    Do $$$AssertEquals(##class(OcuRush.Engine.Restart).Ready(), 1, "the server is ready")
    Do $$$AssertEquals(..LogRows("OcuRush.Engine.Restart:Run", "restart").%Size(), 1, "and one restart row is written")
}

}
