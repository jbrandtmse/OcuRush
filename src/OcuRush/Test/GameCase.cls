/// The base of the test classes that run on an installed instance whose active season is <b>fixture-3day</b> and whose
/// starting snapshot matches it and that make game rows, issues and analyses: before each test it lets go of the locks of its
/// process, turns off the switches of the doubles, resets the game and checks, through <method>Unclean</method>, that the
/// start is clean, and stops the test with the sentence that names every fault otherwise; after each test, also a failed one, it lets go of the locks and
/// turns the switches off again, puts back the snapshot and
/// the season record it found and the kit lots the test deleted, deletes the stray lot the test wrote and resets the game
/// again, so that a test leaves a game at day 0 with the starting fingerprint. A test reads the engine log only through
/// <method>LogRows</method>, which returns the rows after the mark that <method>MarkEngineLog</method> sets before each test; the rows
/// after the mark are deleted after the test. A subclass makes and removes its own rows. It
/// resets, so it runs only on a throwaway stack. Abstract, with no test of its own, so the test manager does not run it.
Class OcuRush.Test.GameCase Extends OcuRush.Test.ScratchCase [ Abstract ]
{

/// The id of the season every test expects to be active.
Parameter SEASON = "fixture-3day";

/// The data API name of the kit lots and of the game's lot.
Parameter LOTAPI = "productinventories";

/// The starting snapshot as the running test found it; put back after the test.
Property Snap As %String [ MultiDimensional ];

/// The active season's record (<b>^OcuRush.Season</b>) as the running test found it; put back after the test.
Property Season As %String [ MultiDimensional ];

/// The JSON text of the kit lots the running test deleted, as a dynamic array; posted back after the test.
Property DeletedLots As %String(MAXLEN = "");

/// The uid of a lot the running test wrote that is neither a game row nor in the snapshot; deleted after the test.
Property StrayUid As %String;

/// The highest engine log row id when <method>MarkEngineLog</method> ran; "" when it did not.
Property EngineLogMark As %Integer;

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The tests reset the game to the starting snapshot; an instance without the fixture or a matching snapshot stops
/// here with a message that says what is missing.
Method OnBeforeAllTests() As %Status
{
    If ##class(OcuRush.Season.Active).Id() '= ..#SEASON {
        Return $$$ERROR($$$GeneralError, ..%ClassName(1) _ " needs an installed instance whose active season is " _ ..#SEASON _ "; the active season is '" _ ##class(OcuRush.Season.Active).Id() _ "'.")
    }
    If '##class(OcuRush.Engine.Snapshot).Matches(##class(OcuRush.Season.Active).Dataset()) {
        Return $$$ERROR($$$GeneralError, ..%ClassName(1) _ " needs the starting snapshot of the active season; run the installer again.")
    }
    Return $$$OK
}

/// Starts the test from the starting snapshot whatever ran before it, in order: lets go of the world lock and the turn lock that
/// this process holds and turns the switches of the doubles off; stops the test, after rolling back, when a transaction is open;
/// resets the game; and stops the test with the sentence of <method>Unclean</method> when the start is not clean, also after a
/// reset that failed (a world lock held by another process fails the reset, and the sentence names its owner). Then marks the
/// call log and keeps the starting snapshot and the season record as they are, and keeps the weather settings and stores the
/// <b>recorded</b> mode with no address (AD-19: every gating test plays recorded, whatever the stack stored), which the end of the test puts back.
Method OnBeforeOneTest(testname As %String) As %Status
{
    Do ..ReleaseLocks()
    Do ..ClearSwitches()
    If $TLevel > 0 {
        Set tLevel = $TLevel
        TRollback
        Return $$$ERROR($$$GeneralError, ..%ClassName(1) _ " starts " _ testname _ " with a transaction open at level " _ tLevel _ ", which an earlier test left; it was rolled back.")
    }
    Set tSC = ##class(OcuRush.Engine.Reset).Reset()
    If $$$ISERR(tSC) {
        Set tUnclean = ..Unclean()
        Return $$$ERROR($$$GeneralError, ..%ClassName(1) _ " starts " _ testname _ " from the starting snapshot, and the reset before it failed: " _ $System.Status.GetOneStatusText(tSC) _ $Select(tUnclean = "": "", 1: " The start is not clean: " _ tUnclean))
    }
    Set tUnclean = ..Unclean()
    If tUnclean '= "" {
        Return $$$ERROR($$$GeneralError, ..%ClassName(1) _ " starts " _ testname _ " from the starting snapshot, and after a reset the start is not clean: " _ tUnclean)
    }
    Do ..MarkCallLog()
    Kill ^||OcuRush.Engine.Log
    Do ..MarkEngineLog()
    Kill i%Snap
    Merge i%Snap = ^OcuRush.Snapshot
    Kill i%Season
    Merge i%Season = ^OcuRush.Season
    Set ..DeletedLots = "", ..StrayUid = ""
    Do ..KeepWeather()
    Do ##class(OcuRush.Engine.Config).SetWeather("recorded")
    Return $$$OK
}

/// Best effort, also after a failed test: lets go of the locks and turns the switches of the doubles off, puts back the
/// snapshot, posts back the lots the test deleted, deletes the stray
/// lot it wrote and resets the game; then the base class removes the call log rows made after the mark.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ..ReleaseLocks()
    Do ..ClearSwitches()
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
    Do ..RemoveEngineLogRows()
    Return ##super(testname)
}

/// Notes the highest engine log row id (0 when there is none); <method>LogRows</method> and the end of the test use it, so that a test
/// reads only the rows its own work made.
Method MarkEngineLog()
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT MAX(ID) FROM OcuRush_Engine.Log")
    Set ..EngineLogMark = $Select(tRS.%Next(): +tRS.%GetData(1), 1: 0)
}

/// The engine log rows made after <method>MarkEngineLog</method>, in order, as a dynamic array of <b>{kind, code, source, run, day,
/// subject, at, text}</b> (<b>at</b> is when the row was written); only those whose source is <var>source</var> when it is not "", and whose code is <var>code</var> when it is not "".
/// Entries <class>OcuRush.Engine.Log</class> holds in this process are not rows yet.
Method LogRows(source As %String = "", code As %String = "") As %DynamicArray
{
    Set tRows = []
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Kind, Code, Source, Run, Day, Subject, LoggedAt, Text FROM OcuRush_Engine.Log WHERE ID > ? ORDER BY ID", +..EngineLogMark)
    While tRS.%Next() {
        If (source '= "") && (tRS.%Get("Source") '= source) Continue
        If (code '= "") && (tRS.%Get("Code") '= code) Continue
        Do tRows.%Push({"kind": (tRS.%Get("Kind")), "code": (tRS.%Get("Code")), "source": (tRS.%Get("Source")), "run": (tRS.%Get("Run")), "day": (tRS.%Get("Day")), "subject": (tRS.%Get("Subject")), "at": (tRS.%Get("LoggedAt")), "text": (tRS.%Get("Text"))})
    }
    Return tRows
}

/// The rows <var>rows</var> (of <method>LogRows</method>) for an assertion's words: their number and each row's <b>kind:code</b>, as
/// <b>n row(s): kind:code,...</b>. With <var>detail</var> 1 each row is <b>kind:code source run day subject at</b> instead, the rows joined by semicolons, so that a count
/// that is off says which request wrote each row and when (the scenes of two games of one run have the same ids). A row's text never goes into an assertion's words, because a failed assertion is printed.
ClassMethod RowCodes(rows As %DynamicArray, detail As %Boolean = 0) As %String
{
    Set tCodes = "", tIter = rows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tText = tRow.kind _ ":" _ tRow.code
        If detail Set tText = tText _ " " _ tRow.source _ " " _ tRow.run _ " " _ tRow.day _ " " _ tRow.subject _ " " _ tRow.at
        Set tCodes = tCodes _ $Select(tCodes = "": "", 1: $Select(detail: "; ", 1: ",")) _ tText
    }
    Return rows.%Size() _ " row(s)" _ $Select(tCodes = "": "", 1: ": " _ tCodes)
}

/// Asserts that no engine log row made after <method>MarkEngineLog</method> holds the service password (AD-13, U-9, the lead's ruling U-41):
/// <method>OcuRush.Product.Gateway.SecretIn</method> finds nothing in the rows as JSON, and does not answer -1 (the credential could not be
/// read, so nothing was searched). <var>label</var> starts the assertion's words.
Method AssertLogHoldsNoPassword(label As %String = "")
{
    Set tText = "", tIter = ..LogRows().%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tText = tText _ tRow.%ToJSON() _ $Char(10)
    }
    Do $$$AssertEquals(##class(OcuRush.Product.Gateway).SecretIn(tText), 0, label _ "no engine log row of the test holds the service password")
}

/// Deletes the engine log rows made after <method>MarkEngineLog</method> and forgets the mark. The log does not reuse the id of a deleted row, and
/// it counts its rows as the span of its ids (<method>OcuRush.Engine.Log.Save</method>), so it also gives the ids of the rows it deleted back: the
/// log's id counter goes back to the greatest id the log still holds.
Method RemoveEngineLogRows()
{
    If ..EngineLogMark = "" Return
    Do ##class(OcuRush.Engine.Log).RemoveAfter(..EngineLogMark)
    Set ..EngineLogMark = ""
}

/// Moves the game to day 1 through <method>OcuRush.Engine.Turn.Advance</method> (the day's rows and the trucks that land are written) and asserts that it
/// opened and that the game row says day 1.
Method PlayDayOne()
{
    Set tSC = ##class(OcuRush.Engine.Turn).Advance(.tReply)
    Do $$$AssertStatusOK(tSC, "day 1 is advanced to")
    Do $$$AssertEquals(tReply.refusal, "", "the advance is not refused")
    Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Day, 1, "the game is at day 1")
}

/// A new token that has joined the queue as a place (<method>OcuRush.Engine.Seat.Join</method>), or "" when the join failed or was refused.
ClassMethod Queued() As %String
{
    Set tToken = ##class(OcuRush.Engine.Seat).NewToken()
    If $$$ISERR(##class(OcuRush.Engine.Seat).Join(tToken, .tReply)) || (tReply.refusal '= "") Return ""
    Return tToken
}

/// A new token that holds the seat: it joined and the head of the queue was admitted (<method>OcuRush.Engine.Seat.Admit</method>, under the world lock), or ""
/// when that did not happen. The queue must be empty, or the head is another place.
ClassMethod Seated() As %String
{
    Set tToken = ..Queued()
    If tToken = "" Return ""
    If $$$ISERR(##class(OcuRush.Engine.WorldLock).Take()) Return ""
    Set tAdmitted = ##class(OcuRush.Engine.Seat).Admit()
    Do ##class(OcuRush.Engine.WorldLock).Release()
    Return $Select(tAdmitted: tToken, 1: "")
}

/// Gives back every hold of the world lock and of the turn lock that this process has.
ClassMethod ReleaseLocks()
{
    For tClass = "OcuRush.Engine.WorldLock", "OcuRush.Engine.TurnLock" {
        For i = 1:1:10 {
            If '$ClassMethod(tClass, "Held") Quit
            Do $ClassMethod(tClass, "Release")
        }
    }
}

/// Stops the lock holder, empties the seat and lets go of the locks of this process, loads the installed season <parameter>SEASON</parameter> (<b>fixture-3day</b>) again
/// (<method>OcuRush.Install.Installer.ReloadContent</method>, from the installed folder) and checks that the fixture is intact
/// (<method>OcuRush.Test.SeasonActivation.Precondition</method>). Returns the load's error when it failed, else the check's status.
Method RestoreFixture() As %Status
{
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Do ##class(OcuRush.Engine.Seat).Clear()
    Do ..ReleaseLocks()
    Try {
        Set tSC = ..CallText("OcuRush.Install.Installer", "ReloadContent", .tText, ..#SEASON)
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Set tCheck = ##class(OcuRush.Test.SeasonActivation).Precondition()
    If $$$ISERR(tSC) Return tSC
    Return tCheck
}

/// Turns off the switches of this process that the doubles of the game tests have: the failure of the day opening, the skip of
/// the early refusal check and the engine's own analysis process of <class>OcuRush.Test.AdvanceDouble</class>, and the count of <class>OcuRush.Test.ResetDouble</class>.
ClassMethod ClearSwitches()
{
    Do ##class(OcuRush.Test.AdvanceDouble).Fail(0)
    Do ##class(OcuRush.Test.AdvanceDouble).SkipEarlyCheck(0)
    Do ##class(OcuRush.Test.AdvanceDouble).RealAnalysis(0)
    Do ##class(OcuRush.Test.ResetDouble).Clear()
    Do ##class(OcuRush.Test.ResetRowDouble).Clear()
}

/// What is not clean about the start of a test, as one plain sentence that names every fault it finds, or "" when the start is
/// clean: a world lock or a turn lock that another process owns (with the owner's job number); a game row that is missing, or is not
/// at day 0, <b>ready</b>, of the active season and on its <b>dayZero</b> date; any row of <class>OcuRush.Store.Scene</class>,
/// <class>OcuRush.Store.Decision</class>, <class>OcuRush.Store.IssueCache</class>, <class>OcuRush.Store.WeatherCall</class>, <class>OcuRush.Store.Consequence</class>, <class>OcuRush.Store.Board</class> or <class>OcuRush.Store.BoardFailure</class>; any option
/// the product holds (<method>OcuRush.Product.Issues.OptionCount</method>, which the fingerprint does not count, though the tests count
/// options from 0); and a
/// fingerprint other than the starting one (with the keys that differ and, for each issue the product holds, its uid, trigger
/// object, impacted object and status). Reads only; it changes nothing.
ClassMethod Unclean() As %String
{
    Set tFaults = ""
    For tClass = "OcuRush.Engine.WorldLock", "OcuRush.Engine.TurnLock" {
        Set tName = $Parameter(tClass, "NAME")
        Set tOwner = $Get(^$LOCK(tName, "OWNER"))
        If (tOwner '= "") && (tOwner '= $Job) Set tFaults = tFaults _ $Select(tFaults = "": "", 1: "; ") _ "the " _ $Parameter(tClass, "LABEL") _ " " _ tName _ " is held by job " _ tOwner
    }
    Set tGame = ##class(OcuRush.Store.Game).Current()
    If '$IsObject(tGame) {
        Set tFaults = tFaults _ $Select(tFaults = "": "", 1: "; ") _ "the game row is missing"
    } Else {
        Set tDayZero = $Select(##class(OcuRush.Season.Active).Copy(.tSeason): tSeason.dayZero, 1: "")
        Set tWrong = ""
        If tGame.Season '= ##class(OcuRush.Season.Active).Id() Set tWrong = tWrong _ ", season " _ tGame.Season _ " (the active season is " _ ##class(OcuRush.Season.Active).Id() _ ")"
        If tGame.Day '= 0 Set tWrong = tWrong _ ", day " _ tGame.Day _ " (not 0)"
        If tGame.Date '= tDayZero Set tWrong = tWrong _ ", date " _ tGame.Date _ " (not " _ tDayZero _ ")"
        If tGame.Status '= "ready" Set tWrong = tWrong _ ", status " _ tGame.Status _ " (not ready)"
        If tWrong '= "" Set tFaults = tFaults _ $Select(tFaults = "": "", 1: "; ") _ "the game row is wrong:" _ $Extract(tWrong, 2, *)
    }
    For tTable = "Scene", "Decision", "IssueCache", "WeatherCall", "Consequence", "Board", "BoardFailure" {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store." _ tTable)
        If tRS.%Next(), tRS.%GetData(1) > 0 Set tFaults = tFaults _ $Select(tFaults = "": "", 1: "; ") _ "the store holds " _ tRS.%GetData(1) _ " " _ $ZConvert(tTable, "L") _ " row(s)"
    }
    Try {
        Set tOptions = ##class(OcuRush.Product.Issues).OptionCount()
        If tOptions > 0 Set tFaults = tFaults _ $Select(tFaults = "": "", 1: "; ") _ "the product holds " _ tOptions _ " option(s) (action scenarios) that no reset removed"
    } Catch ex {
        Set tFaults = tFaults _ $Select(tFaults = "": "", 1: "; ") _ "the options could not be counted: " _ $System.Status.GetOneStatusText(ex.AsStatus())
    }
    Set tSC = ##class(OcuRush.Engine.Snapshot).Fingerprint(.tFingerprint)
    If $$$ISERR(tSC) {
        Set tFaults = tFaults _ $Select(tFaults = "": "", 1: "; ") _ "the fingerprint could not be read: " _ $System.Status.GetOneStatusText(tSC)
    } ElseIf tFingerprint.%ToJSON() '= ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON() {
        Set tFaults = tFaults _ $Select(tFaults = "": "", 1: "; ") _ "the fingerprint is not the starting one (differs in " _ ##class(OcuRush.Engine.Snapshot).Differences(tFingerprint, ##class(OcuRush.Engine.Snapshot).Starting()) _ ")"
    }
    If tFaults = "" Return ""
    Return tFaults _ "."
}

/// A scratch content folder (removed after the test, with its trailing separator) that holds the season <var>id</var> (the active season when "") as the installed
/// <b>content/</b> folder has it: the art id list, the season file, each scene file the season lists and each weather sample it names
/// (<method>OcuRush.Content.Loader.Inputs</method>), and no report. A season that is not the active one is read through <method>OcuRush.Content.Loader.Load</method>
/// from the installed folder. A test runs the
/// play-through on it, so that a report is written to the copy and never to the installed folder.
Method ContentCopy(id As %String = "") As %String
{
    Set tDir = ..NewDir()
    Set tRoot = ##class(%File).NormalizeDirectory(##class(OcuRush.Engine.Config).Root() _ "content")
    If id = "" {
        Set tId = ##class(OcuRush.Season.Active).Id()
        Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the active season is read")
    } Else {
        Set tId = id
        Set tLoaded = ##class(OcuRush.Content.Loader).Load(tRoot, tId, .tSeason, .tFaults)
        Do $$$AssertStatusOK(tLoaded, "the season " _ tId _ " is read from the installed folder")
        If $$$ISERR(tLoaded) Return tDir
    }
    Set tFiles = {}
    Set tSeasonFile = tId _ "/" _ ##class(OcuRush.Content.Loader).#SEASONFILE
    Do tFiles.%Set(tSeasonFile, ..Bytes(tRoot _ tSeasonFile))
    Set tInputs = ##class(OcuRush.Content.Loader).Inputs(tSeason).%GetIterator()
    While tInputs.%GetNext(, .tInput) {
        Do tFiles.%Set(tInput, ..Bytes(tRoot _ tInput))
    }
    For i = 1:1:tSeason.scenes.Count() {
        Set tScene = tId _ "/" _ ##class(OcuRush.Content.Loader).#SCENEDIR _ "/" _ tSeason.scenes.GetAt(i) _ ".json"
        Do tFiles.%Set(tScene, ..Bytes(tRoot _ tScene))
    }
    Do ..WriteFiles(tDir, tFiles)
    Return tDir
}

/// The product's row <var>lot</var> (a GET record) written again: the same record without the two times the product
/// sets itself.
Method PostBack(lot As %DynamicObject) As %Status
{
    Set tBody = {}.%FromJSON(lot.%ToJSON())
    Do tBody.%Remove("recordCreatedTime")
    Do tBody.%Remove("lastUpdatedTime")
    Return ##class(OcuRush.Test.GatewayOpenDouble).Rest("POST", ..#DATAPATH _ ..#LOTAPI, tBody)
}

/// The seconds <method>OcuRush.Engine.Reset.Reset</method> takes; <var>status</var> returns its status.
Method Timed(Output status As %Status) As %Numeric
{
    Set tStart = $ZHorolog
    Set status = ##class(OcuRush.Engine.Reset).Reset()
    Return $ZHorolog - tStart
}

/// Waits until the product holds no issue analysis that is queued or running in its own engine (<method>OcuRush.Product.Issues.UnsettledAnalysisCount</method> reads 0:
/// each of the day's analyses has been handed to the scene process or has ended), so that
/// a reset timed after it does not wait for the product (DW-169). It reads the count, with <b>Hang 0.1</b> between reads, at most <var>rounds</var> times (the default 100 is about 10 seconds), and
/// reads no clock. Returns 1 when the count read 0, else 0.
Method AnalysesStarted(rounds As %Integer = 100) As %Boolean
{
    For i = 1:1:rounds {
        If ##class(OcuRush.Product.Issues).UnsettledAnalysisCount() = 0 Return 1
        Hang 0.1
    }
    Return 0
}

/// The number of call log rows that carry no run.
ClassMethod RunlessRows() As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Run IS NULL")
    Do tRS.%Next()
    Return +tRS.%GetData(1)
}

/// The number of rows the SQL <var>sql</var> counts (a <b>SELECT COUNT(*)</b>), with the arguments <var>arg1</var> and <var>arg2</var> when given.
ClassMethod Count(sql As %String, arg1 As %String = "", arg2 As %String = "") As %Integer
{
    Set tRS = $Select(arg2 '= "": ##class(%SQL.Statement).%ExecDirect(, sql, arg1, arg2), arg1 '= "": ##class(%SQL.Statement).%ExecDirect(, sql, arg1), 1: ##class(%SQL.Statement).%ExecDirect(, sql))
    Do tRS.%Next()
    Return +tRS.%GetData(1)
}

/// Sets the engine log's rows aside (the data and index globals, in a process-private global) and leaves the log empty, so that the rows a test makes are its first ids and the oldest
/// rows a purge reads. A class that calls it calls <method>PutLogBack</method> in its <b>OnAfterOneTest</b>, before the clean-up of this class.
Method SetLogAside()
{
    Kill ^||OcuRush.Test.LogAside
    Merge ^||OcuRush.Test.LogAside("D") = ^OcuRush.Engine.LogD
    Merge ^||OcuRush.Test.LogAside("I") = ^OcuRush.Engine.LogI
    Kill ^OcuRush.Engine.LogD, ^OcuRush.Engine.LogI
}

/// Puts back the rows <method>SetLogAside</method> kept, and does nothing when it kept none.
Method PutLogBack()
{
    If '$Data(^||OcuRush.Test.LogAside) Return
    Kill ^OcuRush.Engine.LogD, ^OcuRush.Engine.LogI
    Merge ^OcuRush.Engine.LogD = ^||OcuRush.Test.LogAside("D")
    Merge ^OcuRush.Engine.LogI = ^||OcuRush.Test.LogAside("I")
    Kill ^||OcuRush.Test.LogAside
}

/// The provenance time <var>days</var> days before now (UTC, as the engine log writes it).
ClassMethod LogAgo(days As %Integer) As %String
{
    Set tNow = $ZTimeStamp
    Return $Translate($ZDateTime(($Piece(tNow, ",", 1) - days) _ "," _ $Piece(tNow, ",", 2), 3, 1, 3), " ", "T") _ "Z"
}

/// Makes an engine log row with the time <var>loggedAt</var>, the text <var>text</var> and the code <var>code</var> straight in the table, as an old row would be, with the source
/// <b>&lt;test class&gt;:Test</b>. Returns its id.
Method PutLogRow(loggedAt As %String, text As %String, code As %String = "filler") As %Integer
{
    Set tRow = ##class(OcuRush.Engine.Log).%New()
    Set tRow.LoggedAt = loggedAt, tRow.Kind = "refusal", tRow.Code = code, tRow.Source = ..%ClassName(1) _ ":Test", tRow.Text = text
    Do $$$AssertStatusOK(tRow.%Save(), "the row '" _ text _ "' is saved")
    Return tRow.%Id()
}

/// The number of engine log rows whose code is <var>code</var>.
ClassMethod LogCount(code As %String) As %Integer
{
    Return ..Count("SELECT COUNT(*) FROM OcuRush_Engine.Log WHERE Code = ?", code)
}

/// Inserts a pending decision of the scene id <var>sceneId</var> by SQL, of the run <var>run</var>, the day 1, the option
/// <var>optionId</var> with the letter <var>letter</var> and the issue uid <var>issueId</var>, unsent when <var>sent</var> is 0 and
/// marked sent, and as completing (<b>Completing</b> = <var>sent</var>), when it is 1. Its <b>ChosenAt</b> is the <b>RaisedAt</b> of the store's scene of that id and run, so that the decision is as
/// fresh as its scene and no clock is read (<method>AgeDecision</method> makes it older), and 0 when the store holds no such scene.
/// Returns the SQLCODE; <var>id</var> returns the row's id ("" when the insert failed).
ClassMethod InsertDecision(sceneId As %String, run As %Integer, issueId As %String, letter As %String = "A", Output id As %String, optionId As %String = "test", sent As %Boolean = 0) As %Integer
{
    Set tScene = ##class(%SQL.Statement).%ExecDirect(, "SELECT RaisedAt FROM OcuRush_Store.Scene WHERE SceneId = ? AND Run = ?", sceneId, run)
    Set tChosenAt = $Select(tScene.%Next(): +tScene.%GetData(1), 1: 0)
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO OcuRush_Store.Decision (SceneId, Run, Day, OptionId, Letter, IssueId, Status, ProductStatus, ChosenAt, Sent, Completing) VALUES (?, ?, 1, ?, ?, ?, 'pending', 'awaiting', ?, ?, ?)", sceneId, run, optionId, letter, issueId, tChosenAt, +sent, +sent)
    Set id = $Select(tRS.%SQLCODE = 0: tRS.%ROWID, 1: "")
    Return tRS.%SQLCODE
}

/// Makes the decision of the scene <var>sceneId</var> older by <var>seconds</var> (15 by default, the age at which a decision that is still
/// pending reads as failed) by SQL: <b>ChosenAt</b> goes back that far. Returns the number of rows changed.
ClassMethod AgeDecision(sceneId As %String, seconds As %Numeric = 15) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET ChosenAt = ChosenAt - ? WHERE SceneId = ?", seconds, sceneId)
    Return +tRS.%ROWCOUNT
}

/// Inserts a row of the issue cache by SQL for the issue <var>issueId</var> of the run <var>run</var> with the status <var>status</var> and the
/// raising KPI <b>OcuRushExpiry</b>, as <method>OcuRush.Engine.Choice.Accept</method> would have written it. Returns the SQLCODE.
ClassMethod InsertCache(issueId As %String, run As %Integer, status As %String) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO OcuRush_Store.IssueCache (IssueId, Run, Status, Kpi) VALUES (?, ?, ?, 'OcuRushExpiry')", issueId, run, status)
    Return tRS.%SQLCODE
}

/// Deletes the decisions whose scene id starts <var>prefix</var> by SQL.
ClassMethod DeleteDecisions(prefix As %String)
{
    Do ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.Decision WHERE SceneId %STARTSWITH ?", prefix)
}

}
