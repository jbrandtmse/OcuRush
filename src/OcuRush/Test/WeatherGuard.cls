/// Pins the error paths of the forecast fetch ahead of the advance (Story 3.3c, AD-5, AD-14) on an installed instance whose active season is <b>fixture-3day</b>, in process and with no
/// request to any service: <method>OcuRush.Engine.Weather.Prefetch</method> through <class>OcuRush.Test.WeatherGuardDouble</class>, whose fetch answers with a recorded sample.
/// The run's check under the world lock refuses a fetch that ended during a reset or in a later run (the first check passed); a world lock that another process holds fails the
/// keep, ends the call <b>failed</b> and logs one <b>weather-error</b>; an error during the fetch lets go of the fetch lock, and an error under the world lock lets go of the world lock;
/// <method>OcuRush.Engine.Weather.Ahead</method> logs an error and arms nothing instead of failing the advance that called it; and the activation of a season on the last
/// game day arms no fetch. Each test starts in recorded mode (<class>OcuRush.Test.GameCase</class>) and stores live with an address nothing is asked at. The forecast calls a test arms itself
/// are marked sent, so that the item does not take them; the calls that an activation or an advance makes go through the item.
Class OcuRush.Test.WeatherGuard Extends OcuRush.Test.GameCase
{

/// The seconds a test waits for an armed call to have an outcome.
Parameter WAITSECONDS = 8;

/// Lets the holder job of the world lock go, clears the double's mode and the locks of this process, then ends the test as every game test does.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Do ##class(OcuRush.Test.WeatherGuardDouble).Clear()
    Do ..FreeFetchLock()
    Return ##super(testname)
}

/// Stores the weather mode <b>live</b> with an address that is never asked (the double's fetch asks nothing) and the warehouse's point.
Method Live()
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", ##class(OcuRush.Test.PlayThroughRun).#CLOSED, ##class(OcuRush.Test.Weather).#POINT), "the weather mode is live")
}

/// Arms a forecast call of run <var>run</var> on game day <var>day</var>, marked sent so that the item does not take it; returns its id.
Method Arm(run As %Integer, day As %Integer) As %Integer
{
    Set tArm = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO OcuRush_Store.WeatherCall (Run, Day, Mode, Kind, Sent) VALUES (?, ?, 'live', 'forecast', 1)", run, day)
    Do $$$AssertEquals(tArm.%SQLCODE, 0, "a forecast call of day " _ day _ " is armed")
    Return tArm.%ROWID
}

/// 1 when no process holds the fetch lock.
ClassMethod FetchLockFree() As %Boolean
{
    Set tName = ##class(OcuRush.Engine.Weather).#FETCHLOCK
    Return $Get(^$LOCK(tName, "OWNER")) = ""
}

/// Lets go of every hold of the fetch lock that this process has.
ClassMethod FreeFetchLock()
{
    Set tName = ##class(OcuRush.Engine.Weather).#FETCHLOCK
    While $Get(^$LOCK(tName, "OWNER")) = $Job {
        Lock -@tName
    }
}

/// Asserts the end of a <b>Prefetch</b> that did not keep: the call <var>id</var> has the outcome <var>outcome</var> and no series, both locks are free, the double's fetch was reached
/// <var>fetches</var> time(s), and the engine log holds <var>count</var> row(s) of the code <var>code</var> from <b>Prefetch</b> and none of <b>forecast-failed</b>. <var>label</var> starts each message.
Method AssertEnded(id As %Integer, outcome As %String, fetches As %Integer, code As %String, count As %Integer, label As %String)
{
    Do $$$AssertEquals(##class(OcuRush.Store.WeatherCall).OutcomeOf(id), outcome, label _ "the call ends " _ outcome)
    Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM OcuRush_Store.WeatherCall WHERE ID = ? AND Series IS NOT NULL AND Series <> ''", id), 0, label _ "it holds no series")
    Do $$$AssertEquals(##class(OcuRush.Test.WeatherGuardDouble).Fetches(), fetches, label _ "the fetch was reached " _ fetches _ " time(s)")
    Do $$$AssertEquals(..FetchLockFree(), 1, label _ "the fetch lock is free")
    Do $$$AssertEquals(##class(OcuRush.Engine.WorldLock).Held(), 0, label _ "this process holds no world lock")
    Set tRows = ..LogRows(##class(OcuRush.Engine.Weather).#PREFETCHSOURCE, code)
    Do $$$AssertEquals(tRows.%Size(), count, label _ code _ " rows from Prefetch: " _ ..RowCodes(tRows))
    Set tRows = ..LogRows(##class(OcuRush.Engine.Weather).#PREFETCHSOURCE, "forecast-failed")
    Do $$$AssertEquals(tRows.%Size(), 0, label _ "no forecast-failed row: " _ ..RowCodes(tRows))
}

/// Matrix "Stale fetch" (AC 5): the run is checked again under the world lock, after the fetch. (a) The game is marked <b>resetting</b> during the fetch: the call ends <b>refused</b> with no series and
/// one <b>resetting</b> refusal. (b) The run moves on during the fetch: the call ends <b>refused</b> with no series and one <b>stale-run</b> refusal. The first check passed in both, so the fetch was made (once),
/// and the refusing check is the second, made while this process held the world lock. The game and the run are put back after each case.
Method TestAFetchThatEndsAfterAResetOrANewRunIsRefusedUnderTheLock()
{
    Do ..Live()
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    For tCase = "resetting", "stale-run" {
        Set tLabel = tCase _ ": "
        Do ##class(OcuRush.Test.WeatherGuardDouble).Behave(tCase)
        Do ..MarkEngineLog()
        Set tId = ..Arm(tRun, 0)
        Set tSC = ##class(OcuRush.Test.WeatherGuardDouble).Prefetch(tId, tRun, 0, .tOutcome)
        Do $$$AssertEquals(tSC _ "|" _ tOutcome, "1|refused", tLabel _ "Prefetch refuses the series")
        Do ..AssertEnded(tId, "refused", 1, tCase, 1, tLabel)
        Do $$$AssertEquals(##class(OcuRush.Test.WeatherGuardDouble).Checks(), "01", tLabel _ "the run was checked before the fetch with no world lock held, and again under it")
        Do ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.WeatherCall WHERE ID = ?", tId)
        Do ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'ready'")
        Set ^OcuRush.Run = tRun
        Do ##class(OcuRush.Test.WeatherGuardDouble).Clear()
    }
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress() _ "|" _ ##class(OcuRush.Engine.Reset).Run(), "0|" _ tRun, "the game is ready again, in its own run")
}

/// A world lock that another process holds fails the keep: <b>Prefetch</b> returns the error, the call ends <b>failed</b> with no series, one <b>weather-error</b> row is logged from
/// <b>Prefetch</b> and no <b>forecast-failed</b> row, the fetch lock is free and this process holds no world lock. The take waits the lock's own seconds, so this test takes about 10 seconds.
Method TestAWorldLockThatIsNotTakenEndsTheCallFailed()
{
    Do ..Live()
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ##class(OcuRush.Test.WeatherGuardDouble).Behave("")
    If '$$$AssertStatusOK(##class(OcuRush.Test.WorldLock).StartHolder(), "another process holds the world lock") Return
    Do ..MarkEngineLog()
    Set tId = ..Arm(tRun, 0)
    Set tSC = ##class(OcuRush.Test.WeatherGuardDouble).Prefetch(tId, tRun, 0, .tOutcome)
    Do $$$AssertStatusNotOK(tSC, "Prefetch returns the error of the lock")
    Do $$$AssertEquals(tOutcome, "failed", "its outcome is failed")
    Do ..AssertEnded(tId, "failed", 1, "weather-error", 1, "")
}

/// An error during the fetch (the double throws in <b>Fetch</b>, while the fetch lock is held): <b>Prefetch</b> returns the error and never throws, the call ends <b>failed</b> with no series, one
/// <b>weather-error</b> row is logged from <b>Prefetch</b>, and the fetch lock is free.
Method TestAnErrorDuringTheFetchLetsGoOfTheFetchLock()
{
    Do ..Live()
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ##class(OcuRush.Test.WeatherGuardDouble).Behave("throw-fetch")
    Do ..MarkEngineLog()
    Set tId = ..Arm(tRun, 0)
    Set tSC = ##class(OcuRush.Test.WeatherGuardDouble).Prefetch(tId, tRun, 0, .tOutcome)
    Do $$$AssertStatusNotOK(tSC, "Prefetch returns the error")
    Do $$$AssertEquals(tOutcome, "failed", "its outcome is failed")
    Do ..AssertEnded(tId, "failed", 1, "weather-error", 1, "")
}

/// An error under the world lock (the double throws in the first check of the run made while this process holds the keep's world lock): <b>Prefetch</b> returns the error and never throws, the call
/// ends <b>failed</b> with no series, one <b>weather-error</b> row is logged from <b>Prefetch</b>, and this process holds no world lock and no fetch lock.
Method TestAnErrorUnderTheWorldLockLetsGoOfIt()
{
    Do ..Live()
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ##class(OcuRush.Test.WeatherGuardDouble).Behave("throw-late")
    Do ..MarkEngineLog()
    Set tId = ..Arm(tRun, 0)
    Set tSC = ##class(OcuRush.Test.WeatherGuardDouble).Prefetch(tId, tRun, 0, .tOutcome)
    Do $$$AssertStatusNotOK(tSC, "Prefetch returns the error")
    Do $$$AssertEquals(tOutcome, "failed", "its outcome is failed")
    Do $$$AssertEquals(##class(OcuRush.Test.WeatherGuardDouble).ThrewLate(), 1, "the error was thrown while this process held the world lock")
    Do ..AssertEnded(tId, "failed", 1, "weather-error", 1, "")
}

/// <b>Ahead</b> never throws (AC 3, AC 4): an error in it (the double's rule throws) is logged as one <b>weather-error</b> failure from <b>Ahead</b>, subject the forecast's, arms nothing and returns 0; and the
/// advance that calls it, in process and in live mode, is still OK and reaches day 1, with the same row logged once more.
Method TestAFailingArmDoesNotFailTheAdvance()
{
    Do ..Live()
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tSource = ##class(OcuRush.Engine.Weather).#AHEADSOURCE
    Do ##class(OcuRush.Test.WeatherGuardDouble).Behave("throw-needs")
    Do ..MarkEngineLog()
    Do $$$AssertEquals(##class(OcuRush.Test.WeatherGuardDouble).Ahead(tRun, 0, 1), 0, "Ahead arms nothing")
    Set tRows = ..LogRows(tSource, "weather-error")
    Do $$$AssertEquals(tRows.%Size(), 1, "one weather-error row from Ahead: " _ ..RowCodes(tRows))
    If tRows.%Size() = 1 Do $$$AssertEquals(tRows.%Get(0).kind _ "|" _ tRows.%Get(0).run _ "|" _ tRows.%Get(0).day _ "|" _ tRows.%Get(0).subject, "failure|" _ tRun _ "|0|OCR-" _ tRun _ "-D0-forecast", "it is a failure of the run's day 0, whose subject is the forecast's")
    Do $$$AssertEquals(##class(OcuRush.Test.WeatherAhead).ForecastCount(tRun), 0, "no forecast call exists")
    Set tSC = ##class(OcuRush.Test.AdvanceGuardDouble).Advance(.tSummary)
    Do ##class(OcuRush.Engine.Reset).SyncCubes()
    Do $$$AssertStatusOK(tSC, "the advance is OK though its arm failed")
    Do $$$AssertEquals(tSummary.refusal _ "|" _ tSummary.day, "|1", "it reached day 1")
    Set tRows = ..LogRows(tSource, "weather-error")
    Do $$$AssertEquals(tRows.%Size(), 2, "the advance's arm logged its own weather-error row: " _ ..RowCodes(tRows))
    Do $$$AssertEquals(##class(OcuRush.Test.WeatherAhead).ForecastCount(tRun), 0, "no forecast call exists after the advance")
}

/// DW-134 (AC 3): the activation of a season arms the fetch for the game's next day only when that is a day of the season. With the game on day 2 of 3 it arms one call, on day 2; with the game on its
/// last day, day 3, it arms none. Live mode has no address, so an armed call ends <b>failed</b> at once, and the test waits for it.
Method TestActivatingASeasonOnTheLastDayArmsNoFetch()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", "", ##class(OcuRush.Test.Weather).#POINT), "the weather mode is live, with no address")
    Do ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Day = 2")
    Do $$$AssertStatusOK(..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON), "the season is activated on day 2")
    Set tRows = ##class(OcuRush.Store.WeatherCall).Forecasts(tRun)
    Do $$$AssertEquals(tRows.%Size(), 1, "the activation on day 2 armed one call")
    If tRows.%Size() = 1 Do $$$AssertEquals(tRows.%Get(0).day, 2, "it was armed on day 2")
    Set tBegan = ##class(OcuRush.Test.WeatherAhead).Elapsed()
    While ##class(OcuRush.Test.WeatherAhead).Pending(tRun) && (##class(OcuRush.Test.WeatherAhead).Elapsed() - tBegan < ..#WAITSECONDS) {
        Hang 0.02
    }
    Do $$$AssertEquals(##class(OcuRush.Test.WeatherAhead).Pending(tRun), 0, "the call has an outcome within " _ ..#WAITSECONDS _ " seconds")
    Do ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.WeatherCall WHERE Run = ?", tRun)
    Do ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Day = 3")
    Do $$$AssertStatusOK(..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON), "the season is activated on day 3, its last")
    Do $$$AssertEquals(##class(OcuRush.Test.WeatherAhead).ForecastCount(tRun), 0, "the activation on the last day armed no call")
}

}
