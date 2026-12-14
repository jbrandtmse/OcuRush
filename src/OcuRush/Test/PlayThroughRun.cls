/// Pins a whole passing play-through (AD-7, AD-17) on an installed instance whose active season is <b>fixture-3day</b>, in the test's own
/// process and through <class>OcuRush.Engine.Turn</class>, on a scratch copy of the content folder: <method>OcuRush.Engine.PlayThrough.Run</method>
/// takes every option, finds no fault, unreachable scene or literal field, measures the three timings within their limits and writes a report
/// whose hash is the copy's and whose engineHash is the installed engine source's, and plays in recorded weather mode whatever mode is stored. It resets and plays three games, so it runs only on a throwaway stack.
Class OcuRush.Test.PlayThroughRun Extends OcuRush.Test.GameCase
{

/// An address on this machine that nothing listens at: a request to it would fail at once, and the engine log would hold its fallback.
Parameter CLOSED = "http://127.0.0.1:1/forecast/hourly";

/// A run on a scratch copy returns OK; every option of the four scenes was taken; <b>unreachable</b>, <b>faults</b> and <b>literal</b> are empty;
/// the report holds one score for each game, a number other than the starting score (every game ended at <b>seasonEnd</b> with a result; a day with no board or a season that does not end with a result is a fault); the timings have 9 advances, 18 choices and 3 resets and none is over its limit; the fingerprint is <b>starting</b>; the most rows the
/// registry tables held at a game's end are recorded (155 lots, 5 event rows (the humidity events have none), 9 ledger rows, 3 humidity readings, 8 trucks in transit); each timing names its 3 slowest steps, slowest first (each advance with its probe <b>{call, queue, scenes, reraised}</b>, each click with its probe, <b>{sent, completing, facts, read, settle, close, state, synchAttempts, buildAttempts, lockRows, at}</b>: it was seen sent and completing, the choices' reads took time and the state read that showed it applied has its three parts, its three sync counts, all "" or all counts (at least one of the slowest clicks made its board in that read), and the time of the click's first call), the first click of each game is listed in <b>clickToApplied.first</b>, the first equal to its max, and the three resets name games 1, 2 and 3 (the last ended by the run's final new game); and the copy's <b>playthrough.json</b> parses, equals the report and holds the hash of the copy, the hash of its inputs (the art ids and the weather samples the season names) and the engine source's hash.
Method TestAPassingPlayThroughCoversEveryOptionAndWritesItsReport()
{
    Set tDir = ..ContentCopy()
    Set tSC = ##class(OcuRush.Engine.PlayThrough).Run(..#SEASON, .tReport, tDir)
    Do $$$AssertStatusOK(tSC, "the run passes: " _ $Select($IsObject($Get(tReport)): tReport.faults.%ToJSON(), 1: ""))
    Do $$$AssertEquals(tReport.result, "pass", "the result is pass")
    Do $$$AssertEquals(tReport.games, 3, "three games were played")
    Set tIter = tReport.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        Set tOptions = tScene.options.%GetIterator()
        While tOptions.%GetNext(, .tOption) {
            Do $$$AssertTrue(tOption.taken > 0, "the option " _ tOption.id _ " of " _ tScene.id _ " was taken " _ tOption.taken _ " time(s)")
        }
    }
    Do $$$AssertEquals(tReport.scenes.%Size(), 4, "all four scenes are reported")
    Set tLater = "", tLaterIter = tReport.later.%GetIterator()
    While tLaterIter.%GetNext(, .tEntry) {
        Set tLater = tLater _ $Select(tLater = "": "", 1: ";") _ tEntry.option _ "|" _ tEntry.verb _ "|" _ (tEntry.applied > 0)
    }
    Do $$$AssertEquals(tLater, "whole-lot-keep|write-off-lot|1;damp-air-dry|dry-lot|1", "the report lists the season's two later effects in content order, each applied by at least one game: " _ tReport.later.%ToJSON())
    Do $$$AssertEquals(tReport.%GetTypeOf("scores"), "array", "the report holds the scores")
    Do $$$AssertEquals(tReport.scores.%Size(), tReport.games, "one score for each game")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tActive), "the active season is read")
    For i = 0:1:tReport.scores.%Size() - 1 {
        Do $$$AssertEquals(tReport.scores.%GetTypeOf(i), "number", "the score of game " _ (i + 1) _ " is a number")
        Do $$$AssertNotEquals(tReport.scores.%Get(i), tActive.rules.score.start, "and not the starting score: the game's choices wrote ledger lines")
    }
    Do $$$AssertEquals(tReport.unreachable.%Size(), 0, "no scene is unreachable")
    Do $$$AssertEquals(tReport.faults.%Size(), 0, "no fault")
    Do $$$AssertEquals(tReport.literal.%Size(), 0, "no literal field")
    Do $$$AssertEquals(tReport.fingerprint, "starting", "every reset found the starting fingerprint")
    Set tTimings = tReport.timings
    Do $$$AssertEquals(tTimings.advanceToReady.samples _ "/" _ tTimings.clickToApplied.samples _ "/" _ tTimings.reset.samples, "9/18/3", "9 advances, 18 choices and 3 resets after a game were timed")
    For tName = "advanceToReady", "clickToApplied", "reset" {
        Set tTiming = tTimings.%Get(tName)
        Do $$$AssertEquals(##class(OcuRush.Engine.PlayThrough).Over(tTiming), 0, tName _ " is within its limit: max " _ tTiming.max _ " of " _ tTiming.limit)
    }
    Set tSceneIds = ",", tSceneIter = tReport.scenes.%GetIterator()
    While tSceneIter.%GetNext(, .tSceneEntry) {
        Set tSceneIds = tSceneIds _ tSceneEntry.id _ ","
    }
    For tName = "advanceToReady", "clickToApplied", "reset" {
        Set tSlowest = tTimings.%Get(tName).slowest
        Do $$$AssertEquals(tSlowest.%Size(), 3, tName _ " names its three slowest steps")
        Do $$$AssertEquals(tSlowest.%Get(0).seconds, tTimings.%Get(tName).max, tName _ ": the slowest step is the max")
        For i = 0:1:tSlowest.%Size() - 1 {
            Set tStep = tSlowest.%Get(i)
            Do $$$AssertTrue(tStep.game >= 1, tName _ " step " _ i _ " has its game")
            Do $$$AssertTrue(tStep.game <= tReport.games, tName _ " step " _ i _ " names a game that was played")
            If i > 0 Do $$$AssertTrue(tStep.seconds <= tSlowest.%Get(i - 1).seconds, tName _ " step " _ i _ " is not slower than the one before")
            If tName = "reset" {
                Do $$$AssertNotTrue(tStep.%IsDefined("day"), "a reset step has no day")
                Do $$$AssertTrue(tStep.%IsDefined("settle") && (tStep.settle '= "") && (tStep.settle >= 0), "a reset step carries the settle wait it leaves out: " _ tStep.%ToJSON())
                Continue
            }
            Do $$$AssertTrue(tStep.day >= 1, tName _ " step " _ i _ " has its day")
            If tName = "advanceToReady" {
                Set tAdvanceProbe = tStep.probe
                If '$$$AssertTrue($IsObject(tAdvanceProbe), "the advance step " _ i _ " has its probe") Continue
                Do $$$AssertTrue((tAdvanceProbe.call > 0) && (tAdvanceProbe.call <= tStep.seconds), "the first call took part of the advance's seconds: " _ tAdvanceProbe.%ToJSON() _ " of " _ tStep.seconds)
                Do $$$AssertTrue(tAdvanceProbe.scenes >= 1, "the day has a scene: " _ tAdvanceProbe.scenes)
                Do $$$AssertEquals(tAdvanceProbe.%GetTypeOf("reraised"), "number", "the advances again are counted")
                If tAdvanceProbe.scenes >= 2 {
                    Set tTwoScenes = $Get(tTwoScenes) + 1
                    Do $$$AssertTrue((tAdvanceProbe.queue '= "") && (tAdvanceProbe.queue > 0) && (tAdvanceProbe.queue < tStep.seconds), "a day of " _ tAdvanceProbe.scenes _ " scenes waited in the product's queue for part of its seconds: " _ tAdvanceProbe.%ToJSON() _ " of " _ tStep.seconds)
                }
            }
            If tName = "clickToApplied" {
                Do $$$AssertTrue(tSceneIds [ ("," _ tStep.scene _ ","), "the click step " _ i _ " names a scene of the season")
                Do $$$AssertTrue(tStep.option '= "", "and its option")
                Set tProbe = tStep.probe
                Do $$$AssertTrue($IsObject(tProbe), "and its probe")
                Do $$$AssertEquals(tProbe.%IsDefined("sent") + tProbe.%IsDefined("completing") + tProbe.%IsDefined("facts") + tProbe.%IsDefined("read"), 4, "which holds sent, completing, facts and read: " _ tProbe.%ToJSON())
                Do $$$AssertTrue(tProbe.read > 0, "the seconds of the state read that showed the click applied are measured: " _ tProbe.read)
                Do $$$AssertTrue((tProbe.sent '= "") && (tProbe.completing '= ""), "an applied click was seen sent and completing: " _ tProbe.%ToJSON())
                Set tFactSeconds = $Get(tFactSeconds) + tProbe.facts
                Set tParts = tProbe.%GetTypeOf("settle") _ "/" _ tProbe.%GetTypeOf("close") _ "/" _ tProbe.%GetTypeOf("state")
                Do $$$AssertEquals(tParts, "number/number/number", "the state read that showed the click applied is split into settle, close and state: " _ tProbe.%ToJSON())
                If tParts = "number/number/number" Do $$$AssertTrue(tProbe.settle + tProbe.close + tProbe.state <= (tProbe.read + 0.005), "the parts add up to at most the read: " _ tProbe.%ToJSON())
                Do $$$AssertTrue(tProbe.state > 0, "the state read itself took measured time: " _ tProbe.state)
                Do $$$AssertEquals(tProbe.%IsDefined("synchAttempts") + tProbe.%IsDefined("buildAttempts") + tProbe.%IsDefined("lockRows"), 3, "which holds synchAttempts, buildAttempts and lockRows: " _ tProbe.%ToJSON())
                For tKey = "synchAttempts", "buildAttempts", "lockRows" {
                    Set tCount = tProbe.%Get(tKey)
                    Do $$$AssertTrue((tCount = "") || ((tCount ? 1.N) && ((tKey = "lockRows") || (tCount >= 1))), tKey _ " is empty or a count (attempts at least 1): '" _ tCount _ "'")
                }
                Set tFilled = (tProbe.synchAttempts '= "") + (tProbe.buildAttempts '= "") + (tProbe.lockRows '= "")
                Do $$$AssertTrue((tFilled = 0) || (tFilled = 3), "the three sync counts are all empty (no board made in that read) or all counts: " _ tProbe.%ToJSON())
                If tFilled = 3 Set tSynced = $Get(tSynced) + 1
                Do $$$AssertTrue(tProbe.at ? 4N1"-"2N1"-"2N1"T".E, "the click's first call has its time: " _ tProbe.at)
            }
        }
    }
    Do $$$AssertTrue($Get(tTwoScenes) >= 1, "at least one of the slowest advances is a day of two scenes or more")
    Do $$$AssertTrue($Get(tFactSeconds) > 0, "the choices' product reads of the slowest clicks took measured time: " _ $Get(tFactSeconds))
    Do $$$AssertTrue($Get(tSynced) >= 1, "at least one of the slowest clicks read a board made in that read, so its three sync counts are counts: " _ $Get(tSynced))
    Do $$$AssertEquals(tTimings.clickToApplied.first.%Size(), tReport.games, "the report holds the first click of each game")
    Do $$$AssertTrue(tTimings.clickToApplied.first.%Get(0) > 0, "and the first game's is a number of seconds: " _ tTimings.clickToApplied.first.%ToJSON())
    Kill tResetGame
    Set tResetIter = tTimings.reset.slowest.%GetIterator()
    While tResetIter.%GetNext(, .tResetStep) {
        Set tResetGame(tResetStep.game) = ""
    }
    Set tResetGames = "", tGame = ""
    For {
        Set tGame = $Order(tResetGame(tGame))
        Quit:tGame=""
        Set tResetGames = tResetGames _ $Select(tResetGames = "": "", 1: ",") _ tGame
    }
    Do $$$AssertEquals(tResetGames, "1,2,3", "the three resets are named by the games they ended, each game once, the last by the run's final new game")
    Do $$$AssertTrue(tReport.rows.%Get("SC_Data.ProductInventory") > 120, "the registry rows are recorded: " _ tReport.rows.%ToJSON())
    Do $$$AssertEquals(tReport.rows.%Get("SC_Data.ProductInventory") _ "|" _ tReport.rows.%Get("SC_Data.RushEvent") _ "|" _ tReport.rows.%Get("SC_Data.HumidityReading"), "155|5|3", "the most rows at a game's end are 155 lots, 5 event rows and 3 humidity readings: " _ tReport.rows.%ToJSON())
    Do $$$AssertEquals(tReport.rows.%Get("SC_Data.SupplyShipment"), 8, "eight trucks are still in transit at a game's end: " _ tReport.rows.%ToJSON())
    Do $$$AssertEquals(tReport.rows.%Get("SC_Data.RushLedger"), 9, "the most ledger rows at a game's end are 9: " _ tReport.rows.%ToJSON())
    Set tFile = tDir _ ..#SEASON _ "/" _ ##class(OcuRush.Content.Loader).#REPORTFILE
    Do $$$AssertTrue(##class(%File).Exists(tFile), "the report file is written")
    Set tWritten = {}.%FromJSON(..Bytes(tFile))
    Do $$$AssertEquals(tWritten.%ToJSON(), tReport.%ToJSON(), "the file holds the report")
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).Hash(tDir, ..#SEASON, .tHash), "the copy is hashed")
    Do $$$AssertEquals(tReport.hash, tHash, "the report's hash is the copy's, with the report left out")
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).FilesHash(tDir, ##class(OcuRush.Content.Loader).Inputs(tActive), .tInputsHash), "the copy's inputs are hashed")
    Do $$$AssertEquals($Length(tReport.inputsHash), 64, "the report holds an inputsHash of 64 hex digits")
    Do $$$AssertEquals(tReport.inputsHash, tInputsHash, "it is the hash of the art ids and the weather samples the season names")
    Do $$$AssertEquals(tWritten.inputsHash, tReport.inputsHash, "and the file holds it")
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).TreeHash(##class(OcuRush.Engine.Config).Root() _ ##class(OcuRush.Engine.PlayThrough).#SOURCEDIR, ##class(OcuRush.Engine.PlayThrough).#SOURCESKIP, .tEngine), "the installed engine source is hashed without its Test folder")
    Do $$$AssertEquals($Length(tReport.engineHash), 64, "the report holds an engineHash of 64 hex digits")
    Do $$$AssertEquals(tReport.engineHash, tEngine, "it is the hash of the installed source, tests left out")
    Do $$$AssertEquals(tWritten.engineHash, tReport.engineHash, "and the file holds it")
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).TreeHash(##class(OcuRush.Engine.Config).Root() _ "src/OcuRush", "Test", .tLeftOut), "the installed source is hashed with the literal folder name Test left out")
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).TreeHash(##class(OcuRush.Engine.Config).Root() _ "src/OcuRush", "", .tWhole), "and with nothing left out")
    Do $$$AssertEquals(tReport.engineHash, tLeftOut, "the report's engineHash is the hash without the Test folder, whatever the class parameters say")
    Do $$$AssertNotEquals(tReport.engineHash, tWhole, "and it is not the hash with the Test folder in")
    Do $$$AssertEquals(..Unclean(), "", "the game is at day 0 with the starting fingerprint")
}

/// The play-through plays in recorded weather mode whatever the stored mode is (AD-7, AD-19): with the stored mode <b>live</b> and an address that nothing listens at
/// (127.0.0.1, port 1), a run passes; every reading of every game (3 for each) is <b>recorded</b>, was asked for <b>recorded</b> and holds no fallback; the engine
/// log holds no <b>weather-fallback</b> and no <b>forecast-failed</b> row (no forecast fetch was armed); and afterwards <method>OcuRush.Engine.Weather.Mode</method> is the stored <b>live</b> again. The settings are put back after the test.
Method TestThePlayThroughPlaysRecordedWhateverTheStoredModeIs()
{
    Do ..KeepWeather()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", ..#CLOSED, "40.2641,-76.7954"), "the stored mode is live, with an address nothing listens at")
    Do ##class(OcuRush.Test.PlayThroughWeatherDouble).Clear()
    Set tSC = ##class(OcuRush.Test.PlayThroughWeatherDouble).Run(..#SEASON, .tReport, ..ContentCopy())
    Do $$$AssertStatusOK(tSC, "the run passes: " _ $Select($IsObject($Get(tReport)): tReport.faults.%Size(), 1: "no report") _ " fault(s)")
    Set tSeen = ##class(OcuRush.Test.PlayThroughWeatherDouble).Seen()
    Set tReadings = 3 * tReport.games
    Do $$$AssertEquals(tSeen.readings _ "|" _ tSeen.recorded _ "|" _ tSeen.requested _ "|" _ tSeen.fallbacks, tReadings _ "|" _ tReadings _ "|" _ tReadings _ "|0", "every reading of the " _ tReport.games _ " games is recorded, asked for recorded, with no fallback")
    Do $$$AssertEquals(..LogRows("OcuRush.Engine.Weather:Take", "weather-fallback").%Size(), 0, "the engine log holds no weather-fallback row")
    Do $$$AssertEquals(..LogRows("OcuRush.Engine.Weather:Prefetch", "forecast-failed").%Size(), 0, "the engine log holds no forecast-failed row")
    Do $$$AssertEquals(##class(OcuRush.Engine.Weather).Mode() _ "|" _ ##class(OcuRush.Engine.Config).WeatherMode(), "live|live", "the mode is the stored live again")
    Do $$$AssertEquals(..Unclean(), "", "the game is at day 0 with the starting fingerprint")
}

/// <method>OcuRush.Engine.PlayThrough.TimeAdvance</method> in recorded weather: it returns OK with exactly the keys <b>seconds, call, queue, scenes, kinds, reraised, run, day, mode, fallback, log</b>,
/// times one advance of day 1 (<b>seconds</b> a positive number that is not below <b>call</b>), counts the fixture's 2 scenes of the day and names their kinds, reads the reading as <b>recorded</b> with no
/// fallback, holds the engine log rows of the advance as an array, and leaves the game at day 1 of the run it started.
Method TestTimeAdvanceTimesOneDayWithoutTheDayChecks()
{
    Set tSC = ##class(OcuRush.Engine.PlayThrough).TimeAdvance(.tResult)
    Do $$$AssertStatusOK(tSC, "the advance is timed: " _ $Select($IsObject($Get(tResult)): tResult.%ToJSON(), 1: "no result"))
    Set tKeys = "", tIter = tResult.%GetIterator()
    While tIter.%GetNext(.tKey) {
        Set tKeys = tKeys _ $Select(tKeys = "": "", 1: ",") _ tKey
    }
    Do $$$AssertEquals(tKeys, "seconds,call,queue,scenes,kinds,reraised,run,day,mode,fallback,log", "the result holds exactly the documented keys")
    Do $$$AssertTrue((tResult.seconds > 0) && (tResult.seconds >= tResult.call), "the advance took " _ tResult.seconds _ " s, not less than its call of " _ tResult.call _ " s")
    Do $$$AssertEquals(tResult.scenes, 2, "the fixture's day 1 holds 2 scenes")
    Do $$$AssertEquals(tResult.kinds.%ToJSON(), "[""expiry"",""humidity""]", "and the result names them in the scenes' order")
    Do $$$AssertEquals(tResult.reraised, 0, "no advance was repeated")
    Do $$$AssertEquals(tResult.mode _ "|" _ tResult.fallback, "recorded|", "the reading is recorded, with no fallback")
    Do $$$AssertEquals(tResult.%GetTypeOf("log"), "array", "the engine log rows of the advance are an array")
    Do $$$AssertEquals(tResult.day, 1, "the result is for day 1")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day, 1, "the game is at day 1")
    Do $$$AssertEquals(tResult.run, ##class(OcuRush.Engine.Reset).Run(), "of the run the call started")
}

/// <method>OcuRush.Engine.PlayThrough.TimeAdvance</method> follows the stored mode, <b>live</b> included: with an address that nothing listens at (127.0.0.1, port 1) the forecast fetch of the
/// new game fails at once, <b>AwaitForecast</b> sees its outcome, the day's reading is the recorded one with the fallback code <b>not-reached</b>, and <b>log</b> holds the
/// engine log's <b>weather-fallback</b> row that the advance wrote. The settings are put back after the test.
Method TestTimeAdvanceFollowsTheStoredLiveModeAndReportsAFallback()
{
    Do ..KeepWeather()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Config).SetWeather("live", ..#CLOSED, "40.2641,-76.7954"), "the stored mode is live, with an address nothing listens at")
    Set tSC = ##class(OcuRush.Engine.PlayThrough).TimeAdvance(.tResult)
    Do $$$AssertStatusOK(tSC, "the advance is timed: " _ $Select($IsObject($Get(tResult)): tResult.%ToJSON(), 1: "no result"))
    Do $$$AssertEquals(tResult.mode _ "|" _ tResult.fallback, "recorded|not-reached", "the reading's mode and fallback code")
    Set tFound = 0, tIter = tResult.log.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        If (tRow.Source = "OcuRush.Engine.Weather:Take") && (tRow.Code = "weather-fallback") Set tFound = tFound + 1
    }
    Do $$$AssertEquals(tFound, 1, "the log holds the advance's weather-fallback row: " _ tResult.log.%ToJSON())
}

}
