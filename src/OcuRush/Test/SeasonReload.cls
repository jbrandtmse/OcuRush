/// Pins <method>OcuRush.Install.Installer.ReloadContent</method> (Story 5.1, AD-6, AD-4, AD-10) on an installed instance whose active season is
/// <b>fixture-3day</b>, without the play-through: a reload of scenes and rules keeps the dataset, the rows and the snapshot, updates the copy and the humidity KPI and starts a
/// new game; a changed design over a played game resets to the old snapshot, replaces the season's generated row and takes a new snapshot, with no game row left and the
/// kit rows as they were; another season's rows replace the fixture's, and the fixture comes back from the installed folder; content with a fault is refused with one line for
/// each fault and nothing changes; a seat that a player holds refuses, and one past its idle time does not; a queued place survives and is admitted at day 0 of the new content;
/// a busy turn refuses; a snapshot that is not for the registry is taken again; the replace removes the planted rows of five tables and both prefixes and leaves a planted game
/// row alone (the test drops what it planted in its own cleanup); a reload of the same design over a stray season row or a season row that is gone puts the rows in line; a reload whose only change is the season's <b>dayZero</b> activates the season again. The
/// rows are planted, read and deleted through the documented data API (AD-1). Each test starts only when the fixture's rows are intact (<method>OcuRush.Test.SeasonActivation.Precondition</method>), which the hook that starts it restores first from the installed <b>fixture-3day</b> when they are not (<method>RestoreFixture</method>), and,
/// when it left another season, design or copy active or the fixture's rows out of line, loads the installed <b>fixture-3day</b> again before the base class puts the snapshot and
/// the record back; a load that fails is reported as the error of that test. The class
/// claims a lock that a second session on the same instance cannot get, because it replaces the season's rows. It resets, so it runs only on a throwaway stack.
Class OcuRush.Test.SeasonReload Extends OcuRush.Test.GameCase
{

/// The season id of the scratch copy of another season that <method>TestAnotherSeasonReplacesTheRowsAndTheFixtureComesBack</method> reloads.
Parameter OTHER = "other-season";

/// The scene whose text the tests edit.
Parameter SCENE = "expiry-whole-lot";

/// The season record, the copy and the snapshot of the running test as it started: <method>Stand</method> and <method>OcuRush.Test.SeasonActivation.Snapshot</method>.
Property Baseline As %String(MAXLEN = "");

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The base class's checks, and the class lock (no wait): another session running this class on the instance, which also replaces the season's rows, is refused.
Method OnBeforeAllTests() As %Status
{
    Set tSC = ##super()
    If $$$ISERR(tSC) Return tSC
    Lock +^OcuRush.Test.SeasonReload:0
    If '$TEST Return $$$ERROR($$$GeneralError, "Another session is running OcuRush.Test.SeasonReload on this instance; run one batch at a time.")
    Return $$$OK
}

/// Releases the class lock.
Method OnAfterAllTests() As %Status
{
    Lock -^OcuRush.Test.SeasonReload
    Return ##super()
}

/// Empties the seat and stops the stale lock holder; when the fixture is not intact (<method>OcuRush.Test.SeasonActivation.Precondition</method>) it writes a message to the
/// test's log and restores it (<method>RestoreFixture</method>), and it stops the test when the restore fails: with the reload's error, or with the counts of the check when the
/// fixture is still not intact. Then the base class's start; keeps what the test starts from.
Method OnBeforeOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Do ##class(OcuRush.Engine.Seat).Clear()
    Set tSC = ##class(OcuRush.Test.SeasonActivation).Precondition()
    If $$$ISERR(tSC) {
        Do $$$LogMessage("The fixture was not intact when " _ testname _ " started; the installed fixture-3day is loaded again.")
        Set tSC = ..RestoreFixture()
    }
    If $$$ISERR(tSC) Return tSC
    Set tSC = ##super(testname)
    If $$$ISERR(tSC) Return tSC
    Set ..Baseline = ##class(OcuRush.Test.SeasonActivation).Snapshot()
    Return $$$OK
}

/// Stops the lock holder, empties the seat, drops the planted rows and, when the fixture's rows are not intact (<method>OcuRush.Test.SeasonActivation.Precondition</method>) or the active id,
/// prefix, dataset or copy differs from the start of the test, restores the fixture (<method>RestoreFixture</method>); the check of the rows does not need <property>Baseline</property>, so
/// it also runs when <property>Baseline</property> is "" (as when the hook is called by a test itself); then the base class puts the
/// snapshot and the record back and resets. A restore that fails is returned as the error of the test, after the base class's steps.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Do ##class(OcuRush.Engine.Seat).Clear()
    Do ..ReleaseLocks()
    Try {
        Do ..DropPlanted()
    } Catch ex {
    }
    Set tRestored = $$$OK
    Try {
        If $$$ISERR(##class(OcuRush.Test.SeasonActivation).Precondition()) || ((..Baseline '= "") && (##class(OcuRush.Test.SeasonActivation).Snapshot() '= ..Baseline)) {
            Set tRestored = ..RestoreFixture()
        }
    } Catch ex {
        Set tRestored = ex.AsStatus()
    }
    Set ..Baseline = ""
    Set tSC = ##super(testname)
    If $$$ISERR(tRestored) Return tRestored
    Return tSC
}

/// The run, the game's day and status and a hash of the starting snapshot (its rows, signature, fingerprint and dataset), as one string.
ClassMethod Stand() As %String
{
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Set tText = "", tRef = "^OcuRush.Snapshot"
    For {
        Set tRef = $Query(@tRef)
        Quit:tRef=""
        Set tText = tText _ tRef _ "=" _ @tRef _ $Char(10)
    }
    Set tHash = $System.Encryption.Base64Encode($System.Encryption.SHAHash(256, tText))
    Return ##class(OcuRush.Engine.Reset).Run() _ "|" _ tGame.Day _ "|" _ tGame.Status _ "|" _ tHash
}

/// Reloads the season <var>id</var> from <var>dir</var> ("" for the installed content folder) through <method>OcuRush.Install.Installer.ReloadContent</method>; <var>text</var>
/// returns what it printed.
Method Reload(id As %String, dir As %String, Output text As %String) As %Status
{
    Return ..CallText("OcuRush.Install.Installer", "ReloadContent", .text, id, dir)
}

/// Writes a scratch copy of the active season to a new folder and returns it, with the edits of <var>recommendation</var> (the text of the scene <parameter>SCENE</parameter>'s
/// <b>recommendation</b>, when not ""), <var>threshold</var> (<b>rules.humidity.threshold</b>, when not "") and <var>maxScenes</var> (<b>rules.maxScenesPerDay</b>, when not "") and <var>dayZero</var> (the season's <b>dayZero</b>, when not "").
Method EditedCopy(recommendation As %String = "", threshold As %Integer = "", maxScenes As %Integer = "", dayZero As %String = "") As %String
{
    Set tDir = ..NewDir()
    Do ..WriteContent(tDir, ..#SEASON)
    Set tFiles = {}
    If recommendation '= "" {
        Set tRel = ..#SEASON _ "/scenes/" _ ..#SCENE _ ".json"
        Set tScene = {}.%FromJSON(..Bytes(tDir _ tRel))
        Set tScene.recommendation = recommendation
        Do tFiles.%Set(tRel, tScene)
    }
    If (threshold '= "") || (maxScenes '= "") || (dayZero '= "") {
        Set tRel = ..#SEASON _ "/" _ ..ContentNames().season
        Set tSeason = {}.%FromJSON(..Bytes(tDir _ tRel))
        If threshold '= "" Set tSeason.rules.humidity.threshold = threshold
        If maxScenes '= "" Set tSeason.rules.maxScenesPerDay = maxScenes
        If dayZero '= "" Set tSeason.dayZero = dayZero
        Do tFiles.%Set(tRel, tSeason)
    }
    Do ..WriteFiles(tDir, tFiles)
    Return tDir
}

/// The scene <var>id</var> of the accepted copy <var>season</var>, or "".
ClassMethod SceneOf(season As %RegisteredObject, id As %String) As %RegisteredObject
{
    For i = 1:1:season.sceneObjects.Count() {
        If season.sceneObjects.GetAt(i).id = id Return season.sceneObjects.GetAt(i)
    }
    Return ""
}

/// 1 when the humidity KPI definition that the product holds is the one <var>rules</var> make (<method>OcuRush.Install.KpiDefinitions.ForKind</method>): making sure of it changes nothing.
ClassMethod KpiHolds(rules As %RegisteredObject) As %Boolean
{
    Set tSC = ##class(OcuRush.Product.Issues).EnsureKpiDefinition(##class(OcuRush.Install.KpiDefinitions).ForKind("humidity", rules), .tChange)
    Return $$$ISOK(tSC) && (tChange = "unchanged")
}

/// The number of rows of the kit tables whose uid starts <var>prefix</var> (with its dash), over every kit table, as one number.
ClassMethod Rows(prefix As %String) As %Integer
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).KitTableCounts(##class(OcuRush.Install.Kit).Tables(), .tCounts, "", prefix _ "-"))
    Set tSum = 0, tTable = ""
    For {
        Set tTable = $Order(tCounts(tTable))
        Quit:tTable=""
        Set tSum = tSum + tCounts(tTable)
    }
    Return tSum
}

/// The rows the active season recorded as generated, as one string (<method>OcuRush.Season.Active.Generated</method>).
ClassMethod GeneratedText() As %String
{
    Do ##class(OcuRush.Season.Active).Generated(.tGenerated)
    Set tText = "", tTable = ""
    For {
        Set tTable = $Order(tGenerated(tTable))
        Quit:tTable=""
        Set tText = tText _ tTable _ "=" _ tGenerated(tTable) _ ";"
    }
    Return tText
}

/// The pool size of the production item <var>name</var>, or "" when the production has no such item.
ClassMethod PoolOf(name As %String) As %String
{
    Set tIter = ##class(OcuRush.Product.Production).ProductionItems().%GetIterator()
    While tIter.%GetNext(, .tItem) {
        If tItem.name = name Return tItem.poolSize
    }
    Return ""
}

/// Runs <method>OcuRush.Install.Installer.ReloadSeason</method> for the season <var>id</var> from <var>dir</var> and keeps the report it returns, as JSON, in
/// the process-private global <b>^||OcuRush.Test.SeasonReload("report")</b>; returns the method's status.
ClassMethod ReloadSeasonReport(id As %String, dir As %String) As %Status
{
    Set tSC = ##class(OcuRush.Install.Installer).ReloadSeason(id, dir, .tReport)
    Set ^||OcuRush.Test.SeasonReload("report") = tReport.%ToJSON()
    Return tSC
}

/// Asserts that this process holds no turn (<method>OcuRush.Engine.TurnLock.Held</method> reads the lock's owner): a reload, which runs in this process, gives back every
/// hold it took, on success and on each refusal.
Method AssertTurnFree(what As %String)
{
    Do $$$AssertEquals(##class(OcuRush.Engine.TurnLock).Held(), 0, what _ ": the turn is not held afterwards")
}

/// 1 when a member of the data API record <var>record</var> is the number <var>value</var>.
ClassMethod HasNumber(record As %DynamicObject, value As %Numeric) As %Boolean
{
    Set tIter = record.%GetIterator()
    While tIter.%GetNext(, .tValue, .tType) {
        If (tType = "number") && (tValue = value) Return 1
    }
    Return 0
}

/// The rows that <method>TestReplaceModeRemovesEveryTableOfBothPrefixes</method> plants, as a $List of "api|table|uid|parent" pieces in the order that a parent comes before
/// its child: generated-looking rows of two prefixes (<b>FX-</b>, the active season's, and <b>OT-</b>, the other season's) over five kit tables, one of them a parent with a
/// child, and last a game row (<b>OCR-</b>) in a kit table that the reset registry does not list, so that neither the reset nor anything but the removal could take it away.
ClassMethod Planted() As %List
{
    Return $ListBuild("salesorders|SC_Data.SalesOrder|FX-QA-SO|", "salesorderlines|SC_Data.SalesOrderLine|FX-QA-SOL|FX-QA-SO", "carriers|SC_Data.Carrier|FX-QA-CA|",
        "customers|SC_Data.Customer|OT-QA-CU|", "purchaseorders|SC_Data.PurchaseOrder|OT-QA-PO|", "carriers|SC_Data.Carrier|OCR-QA-CA|")
}

/// Plants the rows of <method>Planted</method> (only the one whose uid is <var>only</var>, when not ""), each through the documented data API (AD-1): a copy of a kit row of
/// its table, read through the data API, with the planted uid (and, for a child, the parent's uid in <b>salesOrderId</b>), without the product's two time stamps and without
/// <b>lineItems</b> (an order posted with them gets a line row for each), posted through <class>OcuRush.Test.GatewayOpenDouble</class>. Returns the number planted.
ClassMethod Plant(only As %String = "") As %Integer
{
    Set tCount = 0, tPointer = 0, tChars = "0123456789abcdefghijklmnopqrstuvwxyz"
    While $ListNext(..Planted(), tPointer, tRow) {
        Set tApi = $Piece(tRow, "|", 1), tTable = $Piece(tRow, "|", 2), tUid = $Piece(tRow, "|", 3), tKit = ""
        If (only '= "") && (tUid '= only) Continue
        For i = 1:1:$Length(tChars) {
            If $$$ISERR(##class(OcuRush.Product.Dataset).KitTableUids(tTable, $Extract(tChars, i), .tUids)) Quit
            If tUids.%Size() {
                Set tKit = tUids.%Get(0)
                Quit
            }
        }
        If tKit = "" Continue
        If $$$ISERR(##class(OcuRush.Product.Dataset).GetRecord(tApi, tKit, .tRecord)) || '$IsObject($Get(tRecord)) Continue
        Do tRecord.%Remove("recordCreatedTime"), tRecord.%Remove("lastUpdatedTime"), tRecord.%Remove("lineItems")
        Set tRecord.uid = tUid
        If $Piece(tRow, "|", 4) '= "" Set tRecord.salesOrderId = $Piece(tRow, "|", 4)
        If $$$ISOK(##class(OcuRush.Test.GatewayOpenDouble).Rest("POST", ..#DATAPATH _ tApi, tRecord)) Set tCount = tCount + 1
    }
    Return tCount
}

/// Deletes, through the data API, every row of <method>Planted</method> that is still there, the child before its parent; a row that is not there is fine.
ClassMethod DropPlanted()
{
    Set tList = ..Planted(), tRows = $ListLength(tList)
    For i = tRows:-1:1 {
        Set tRow = $ListGet(tList, i)
        Do ##class(OcuRush.Product.Dataset).DeleteRecord($Piece(tRow, "|", 1), $Piece(tRow, "|", 3))
    }
}

/// The planted rows that are still in their tables, as "<uid>," pieces (the empty string when none is left): one data API read of each planted uid.
ClassMethod PlantedLeft() As %String
{
    Set tLeft = "", tPointer = 0
    While $ListNext(..Planted(), tPointer, tRow) {
        Set tHttp = 0
        Do ##class(OcuRush.Product.Dataset).GetRecord($Piece(tRow, "|", 1), $Piece(tRow, "|", 3), .tRecord, "", .tHttp)
        If tHttp = 200 Set tLeft = tLeft _ $Piece(tRow, "|", 3) _ ","
    }
    Return tLeft
}

/// AC2: with the same season, design and a matching snapshot, a changed scene text and humidity threshold are loaded over a played day: the line says so and no <b>Season:</b>
/// line is printed, the copy holds both edits, the humidity KPI holds the new threshold, the dataset, the rows and the snapshot are as they were, and the game is at day 0 of the
/// next run with the starting fingerprint, and the rows of every table are those of the start of the test (the day's game rows are gone).
Method TestScenesAndRulesAreLoadedAndTheDatasetIsKept()
{
    Set tCounts = ##class(OcuRush.Test.SeasonActivation).Counts(), tDataset = ##class(OcuRush.Season.Active).Dataset()
    Do ..PlayDayOne()
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tSnapshot = ..Stand(), tGenerated = ..GeneratedText(), tPool = ..PoolOf("OcuRush Scene")
    Set tText = "The recommendation was edited. Move the whole lot while it still sells."
    Set tDir = ..EditedCopy(tText, 87, 4)
    Set tSC = ..Reload(..#SEASON, tDir, .tOut)
    Do $$$AssertStatusOK(tSC, "the reload succeeds: " _ tOut)
    Do ..AssertTurnFree("a reload")
    Do $$$AssertEquals(..GeneratedText(), tGenerated, "the generated rows the season recorded are unchanged")
    Do $$$AssertEquals(tPool, 6, "the scene pool is that of three scenes a day at the start")
    Do $$$AssertEquals(..PoolOf("OcuRush Scene"), 8, "the scene pool follows the new maximum of scenes a day")
    Do $$$AssertTrue(tOut [ ("Reload: " _ ..#SEASON _ ": scenes and rules loaded; dataset " _ $Extract(tDataset, 1, 12) _ " unchanged"), "the line says the scenes and rules were loaded: " _ tOut)
    Do $$$AssertNotTrue(tOut [ "Season:", "no Season: line is printed")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tCopy), "the accepted copy is read")
    Do $$$AssertEquals(..SceneOf(tCopy, ..#SCENE).recommendation, tText, "the copy holds the edited scene text")
    Do $$$AssertEquals(tCopy.rules.humidity.threshold, 87, "the copy holds the new threshold")
    Do $$$AssertTrue(..KpiHolds(tCopy.rules), "the humidity KPI holds the new threshold")
    Do $$$AssertEquals(##class(OcuRush.Season.Active).Dataset(), tDataset, "the dataset is unchanged")
    Do $$$AssertEquals(##class(OcuRush.Test.SeasonActivation).Counts(), tCounts, "every row count is unchanged")
    Do $$$AssertTrue(##class(OcuRush.Engine.Snapshot).Matches(tDataset), "the snapshot still matches")
    Do $$$AssertEquals($Piece(..Stand(), "|", 4), $Piece(tSnapshot, "|", 4), "the snapshot is unchanged")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Status, "0|ready", "the game is at day 0, ready")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "the run is one higher")
    Do $$$AssertTrue(tOut [ ("Game: new game, run " _ (tRun + 1) _ ", day 0"), "the Game: line names the new run: " _ tOut)
    Do $$$AssertEquals(..Unclean(), "", "the start is clean, at the starting fingerprint")
}

/// AC3, DW-54, R-d: a changed design (the forecast quantity 60 to 61) over a game with a played day resets to the old snapshot first, replaces the season's one generated row, takes a
/// new snapshot for the new dataset and starts a new game: the <b>Season:</b> line says one generated row was loaded in at most 30 seconds, the snapshot matches the new dataset, no game
/// row is left and the kit rows are the manifest's.
Method TestAChangedDesignReplacesTheSeasonRowOverAPlayedGame()
{
    Do ..PlayDayOne()
    Set tDataset = ##class(OcuRush.Season.Active).Dataset(), tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tDir = ..NewDir()
    Do ..WriteContent(tDir, ..#SEASON, 61)
    Set tSC = ..Reload(..#SEASON, tDir, .tOut)
    Do $$$AssertStatusOK(tSC, "the reload succeeds: " _ tOut)
    Do ..AssertTurnFree("a design reload")
    Set tNew = ##class(OcuRush.Season.Active).Dataset(), tHash = $Extract(tNew, 1, 12)
    Do $$$AssertNotEquals(tNew, tDataset, "the dataset is the new one")
    Do $$$AssertTrue(tOut [ ("Season: " _ ..#SEASON _ " active; loaded 1 generated row (SC_Data.DemandPlan 1) in "), "the line says the generated row was loaded: " _ tOut)
    Set tSeconds = +$Piece($Piece($Piece(tOut, "Season: ", 2), " in ", 2), " s;", 1)
    Do $$$AssertTrue(tSeconds <= 30, "the activation took at most 30 seconds: " _ tSeconds)
    Do $$$AssertTrue(tOut [ ("Snapshot: taken for dataset " _ tHash), "the snapshot was taken for the new dataset: " _ tOut)
    Do $$$AssertTrue(tOut [ ("; dataset " _ tHash), "the Season: line names the new dataset")
    Do $$$AssertTrue(##class(OcuRush.Engine.Snapshot).Matches(tNew), "the snapshot matches the new dataset")
    Set tRead = ##class(OcuRush.Product.Dataset).GetRecord("demandplans", "FX-DP-001", .tRow)
    Do $$$AssertStatusOK(tRead, "the season's row is read")
    Do $$$AssertTrue(..HasNumber(tRow, 61), "the season's row holds the new quantity")
    Do $$$AssertEquals(..Rows("FX"), 1, "the season holds its one generated row")
    Do $$$AssertEquals(..Rows("OCR"), 0, "no game row is left in the kit tables")
    Do $$$AssertEquals(##class(OcuRush.Install.Kit).State(.tDetail), "loaded", "the kit tables are the manifest's: " _ tDetail)
    Do $$$AssertStatusOK(##class(OcuRush.Install.Kit).CheckCounts(), "the kit rows equal the manifest's counts")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Status, "0|ready", "the game is at day 0, ready")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "the run is one higher")
    Do $$$AssertEquals(..Unclean(), "", "the start is clean, at the new starting fingerprint")
}

/// AC4: another season id and prefix replaces the active season's rows: no <b>FX-</b> row and one <b>OT-</b> row are left, the active id is the other season's and the snapshot matches
/// its dataset; loading the fixture from the installed folder puts both counts back.
Method TestAnotherSeasonReplacesTheRowsAndTheFixtureComesBack()
{
    Set tCounts = ##class(OcuRush.Test.SeasonActivation).Counts()
    Set tDir = ..NewDir()
    Do ..WriteContent(tDir, ..#OTHER, "", "OT")
    Set tSC = ..Reload(..#OTHER, tDir, .tOut)
    Do $$$AssertStatusOK(tSC, "the other season is loaded: " _ tOut)
    Do $$$AssertEquals(##class(OcuRush.Season.Active).Id() _ "|" _ ##class(OcuRush.Season.Active).Prefix(), ..#OTHER _ "|OT", "the other season is active")
    Do $$$AssertEquals(..Rows("FX") _ "|" _ ..Rows("OT"), "0|1", "no FX- row is left and one OT- row is loaded")
    Do $$$AssertTrue(##class(OcuRush.Engine.Snapshot).Matches(##class(OcuRush.Season.Active).Dataset()), "the snapshot matches the other season's dataset")
    Do $$$AssertStatusOK(##class(OcuRush.Install.Kit).CheckCounts(), "the kit rows equal the manifest's counts")
    Set tSC = ..Reload(..#SEASON, "", .tBack)
    Do $$$AssertStatusOK(tSC, "the fixture is loaded again from the installed folder: " _ tBack)
    Do $$$AssertEquals(##class(OcuRush.Season.Active).Id() _ "|" _ ##class(OcuRush.Season.Active).Prefix(), ..#SEASON _ "|FX", "the fixture is active")
    Do $$$AssertEquals(..Rows("FX") _ "|" _ ..Rows("OT"), "1|0", "the FX- row is back and no OT- row is left")
    Do $$$AssertEquals(##class(OcuRush.Test.SeasonActivation).Counts(), tCounts, "every row count is as it was")
    Do $$$AssertTrue(##class(OcuRush.Engine.Snapshot).Matches(##class(OcuRush.Season.Active).Dataset()), "the snapshot matches the fixture's dataset")
}

/// AC4, R-d: replace mode removes the rows of every kit table that start the active season's prefix (<b>FX-</b>) and the new season's prefix (<b>OT-</b>), not one table or one
/// prefix only: planted rows in five tables (a parent and its child among them) of both prefixes are all gone after the other season is loaded, and the kit rows are the manifest's.
/// A planted game row (<b>OCR-</b>) in a kit table that the reset does not restore is left alone by both replaces (R-d: never a kit row or a game row).
/// The fixture's own generated row goes with them and comes back with the fixture.
Method TestReplaceModeRemovesEveryTableOfBothPrefixes()
{
    Set tPlanted = ..Plant()
    Do $$$AssertEquals(tPlanted, 6, "six rows are planted in five tables")
    Do $$$AssertEquals(..PlantedLeft(), "FX-QA-SO,FX-QA-SOL,FX-QA-CA,OT-QA-CU,OT-QA-PO,OCR-QA-CA,", "each planted row is in its table")
    Do $$$AssertEquals(..Rows("FX") _ "|" _ ..Rows("OT"), "4|2", "the active prefix holds the fixture's row and three planted rows, the other prefix two")
    Set tDir = ..NewDir()
    Do ..WriteContent(tDir, ..#OTHER, "", "OT")
    Set tSC = ..Reload(..#OTHER, tDir, .tOut)
    Do $$$AssertStatusOK(tSC, "the other season is loaded over the planted rows: " _ tOut)
    Do ..AssertTurnFree("a replace over planted rows")
    Do $$$AssertEquals(..PlantedLeft(), "OCR-QA-CA,", "no planted season row is left in any table, and the game row is still there")
    Do $$$AssertEquals(..Rows("FX") _ "|" _ ..Rows("OT"), "0|1", "no FX- row is left and the other season's one row is loaded")
    Do $$$AssertStatusOK(##class(OcuRush.Install.Kit).CheckCounts(), "the kit rows equal the manifest's counts")
    Set tSC = ..Reload(..#SEASON, "", .tBack)
    Do $$$AssertStatusOK(tSC, "the fixture is loaded again: " _ tBack)
    Do $$$AssertEquals(..Rows("FX") _ "|" _ ..Rows("OT"), "1|0", "the fixture's row is back and no OT- row is left")
    Do $$$AssertEquals(..PlantedLeft(), "OCR-QA-CA,", "the game row is still there after the second replace")
}

/// A reload of the same season and design, with a snapshot that matches, takes the design path when the season's rows are out of line and puts them in line, instead of
/// saying that the dataset is unchanged: a stray row under the season's prefix is removed (replace mode over this dataset, recorded but out of line), and a season row that
/// is gone, as a removal that no load followed leaves it, is loaded again. The snapshot and the dataset stay the same.
Method TestRowsOutOfLineAreReplacedOnAReloadOfTheSameDesign()
{
    Set tDataset = ##class(OcuRush.Season.Active).Dataset()
    Do $$$AssertTrue(##class(OcuRush.Engine.Snapshot).Matches(tDataset), "the snapshot matches at the start")
    Do $$$AssertEquals(..Plant("FX-QA-CA"), 1, "a stray row is planted under the season's prefix")
    Do $$$AssertEquals(..Rows("FX"), 2, "the season's prefix holds its row and the stray one")
    Set tSC = ..Reload(..#SEASON, "", .tOut)
    Do $$$AssertStatusOK(tSC, "the reload over a stray row succeeds")
    Do ..AssertTurnFree("a reload over a stray row")
    Do $$$AssertNotTrue(tOut [ "scenes and rules loaded", "the scenes-and-rules path is not taken over a stray row")
    Do $$$AssertTrue(tOut [ ("Season: " _ ..#SEASON _ " active; loaded 1 generated row"), "the season's row is loaded again after the removal")
    Do $$$AssertEquals(..PlantedLeft(), "", "the stray row is removed")
    Do $$$AssertEquals(..Rows("FX"), 1, "the season holds its one row")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("demandplans", "FX-DP-001"), "the season's row is deleted through the data API")
    Do $$$AssertEquals(..Rows("FX"), 0, "the season's row is gone")
    Set tSC = ..Reload(..#SEASON, "", .tOut)
    Do $$$AssertStatusOK(tSC, "the reload over a missing row succeeds")
    Do ..AssertTurnFree("a reload over a missing row")
    Do $$$AssertNotTrue(tOut [ "scenes and rules loaded", "the scenes-and-rules path is not taken over a missing row")
    Do $$$AssertEquals(..Rows("FX"), 1, "the season's row is loaded again")
    Do $$$AssertEquals(##class(OcuRush.Season.Active).Dataset(), tDataset, "the dataset is unchanged")
    Do $$$AssertTrue(##class(OcuRush.Engine.Snapshot).Matches(tDataset), "the snapshot still matches the dataset")
    Do $$$AssertStatusOK(##class(OcuRush.Install.Kit).CheckCounts(), "the kit rows equal the manifest's counts")
}

/// A fixture that an earlier test left broken (the season's row <b>FX-DP-001</b> gone) is repaired before the next test starts: <method>OnBeforeOneTest</method> loads the installed
/// content again and the fixture is intact, so that one broken test does not refuse every test after it.
Method TestABrokenFixtureIsRepairedBeforeTheNextTest()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("demandplans", "FX-DP-001"), "the season's row is deleted through the data API")
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.SeasonActivation).Precondition(), "the fixture is broken")
    Set tCallMark = ..CallLogMark, tLogMark = ..EngineLogMark
    Do $$$AssertStatusOK(..OnBeforeOneTest("TestABrokenFixtureIsRepairedBeforeTheNextTest"), "the hook that starts the next test repairs the fixture and lets it run")
    Set ..CallLogMark = tCallMark, ..EngineLogMark = tLogMark
    Do $$$AssertStatusOK(##class(OcuRush.Test.SeasonActivation).Precondition(), "the fixture is intact")
    Do $$$AssertEquals(..Rows("FX"), 1, "the season holds its one row")
}

/// <method>OnAfterOneTest</method> repairs a broken fixture (the season's row <b>FX-DP-001</b> gone) whatever <property>Baseline</property> holds, also "", because its check of the rows
/// comes first. %UnitTest.Manager calls it only after a start that set <property>Baseline</property>, so here the test calls it itself with <property>Baseline</property> "". The hooks of this
/// test are armed again after the call, so that the hook that really ends the test puts back what the test started from.
Method TestAnAfterHookRepairsABrokenFixtureWhenTheTestNeverStarted()
{
    Set ..Baseline = ""
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("demandplans", "FX-DP-001"), "the season's row is deleted through the data API")
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.SeasonActivation).Precondition(), "the fixture is broken")
    Do $$$AssertStatusOK(..OnAfterOneTest("TestAnAfterHookRepairsABrokenFixtureWhenTheTestNeverStarted"), "the hook that ends the test repairs the fixture")
    Do $$$AssertStatusOK(##class(OcuRush.Test.SeasonActivation).Precondition(), "the fixture is intact")
    Do $$$AssertEquals(..Rows("FX"), 1, "the season holds its one row")
    Do $$$AssertStatusOK(..OnBeforeOneTest("TestAnAfterHookRepairsABrokenFixtureWhenTheTestNeverStarted"), "the hooks are armed again for the end of this test")
}

/// AC1: content with a fault over a played game is refused with one <b>Reload: fault</b> line that names the file and the JSON path, and the record, the copy, the rows, the snapshot,
/// the run and the game's day are as they were.
Method TestFaultyContentChangesNothing()
{
    Do ..PlayDayOne()
    Set tCounts = ##class(OcuRush.Test.SeasonActivation).Counts(), tFootprint = ##class(OcuRush.Test.SeasonActivation).Snapshot(), tStand = ..Stand()
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tBefore), "the accepted copy is read")
    Set tDir = ..EditedCopy("The recommendation holds the digit 7.", 87)
    Set tSC = ..Reload(..#SEASON, tDir, .tOut)
    Do $$$AssertStatusNotOK(tSC, "the reload is refused")
    Do ..AssertTurnFree("a faulty reload")
    Do $$$AssertTrue(tOut [ ("Reload: fault " _ ..#SEASON _ "/scenes/" _ ..#SCENE _ ".json $.recommendation:"), "the output holds a fault line with the file and the path")
    Do $$$AssertEquals(##class(OcuRush.Test.SeasonActivation).Snapshot(), tFootprint, "the record and the copy are unchanged")
    Do $$$AssertEquals(##class(OcuRush.Test.SeasonActivation).Counts(), tCounts, "every row count is unchanged")
    Do $$$AssertEquals(..Stand(), tStand, "the run, the game and the snapshot are unchanged")
    Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Day, 1, "the game is still at day 1")
    Do $$$AssertTrue(..KpiHolds(tBefore.rules), "the humidity KPI is unchanged")
}

/// AC1: <method>OcuRush.Install.Installer.ReloadSeason</method> with content that has a fault refuses before the play-through: the status is an error, the report says <b>refused</b>
/// for the season with the status text as its one fault, the turn is given back and the run, the game and the snapshot are as they were.
Method TestReloadSeasonRefusesFaultyContentWithARefusedReport()
{
    Do ..PlayDayOne()
    Set tStand = ..Stand()
    Set tDir = ..EditedCopy("The recommendation holds the digit 7.")
    Kill ^||OcuRush.Test.SeasonReload
    Set tSC = ..CallText("OcuRush.Test.SeasonReload", "ReloadSeasonReport", .tOut, ..#SEASON, tDir)
    Do $$$AssertStatusNotOK(tSC, "the reload is refused")
    Set tReport = {}.%FromJSON($Get(^||OcuRush.Test.SeasonReload("report"), "{}"))
    Do $$$AssertEquals(tReport.result, "refused", "the report says refused")
    Do $$$AssertEquals(tReport.season, ..#SEASON, "the report names the season")
    Do $$$AssertEquals(tReport.faults.%Size(), 1, "the report holds the status text as its one fault")
    Do ..AssertTurnFree("a refused ReloadSeason")
    Do $$$AssertEquals(..Stand(), tStand, "the run, the game and the snapshot are unchanged")
}

/// AC5 (AD-10, R-a): a player who holds the seat refuses the reload: the error says the seat is held, and the seat, its game, the queue, the record and the rows are kept. A seat
/// past its idle time is dropped by the gate as any request drops it, and then the reload runs.
Method TestAHeldSeatRefusesTheReloadAndAnIdleOneDoesNot()
{
    Set tSeated = ..Seated()
    Set tQueued = ..Queued()
    Do $$$AssertTrue((tSeated '= "") && (tQueued '= ""), "a player is seated and another place waits")
    Do ..PlayDayOne()
    Set tCounts = ##class(OcuRush.Test.SeasonActivation).Counts(), tFootprint = ##class(OcuRush.Test.SeasonActivation).Snapshot(), tStand = ..Stand()
    Set tDir = ..EditedCopy("The recommendation was edited. Move the whole lot while it still sells.")
    Set tSC = ..Reload(..#SEASON, tDir, .tOut)
    Do $$$AssertStatusNotOK(tSC, "the reload is refused")
    Do ..AssertTurnFree("a refusal for a held seat")
    Do $$$AssertEquals($System.Status.GetOneStatusText(tSC), "The seat is held by a player, so the season fixture-3day was not reloaded and nothing was changed. The player can give up the seat, or it ends after its idle time; then run the reload again.", "the error holds the ruled words, byte for byte")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).View(tSeated).status, "seated", "the player keeps the seat")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).View(tQueued).status _ "|" _ ##class(OcuRush.Engine.Seat).View(tQueued).position, "queued|1", "the place keeps its position")
    Do $$$AssertEquals(##class(OcuRush.Test.SeasonActivation).Snapshot(), tFootprint, "the record and the copy are unchanged")
    Do $$$AssertEquals(##class(OcuRush.Test.SeasonActivation).Counts(), tCounts, "every row count is unchanged")
    Do $$$AssertEquals(..Stand(), tStand, "the run, the game and the snapshot are unchanged")
    Do ##class(OcuRush.Engine.Seat).Age(##class(OcuRush.Engine.Config).SeatIdleAlone() + 100)
    Set tSC = ..Reload(..#SEASON, tDir, .tOut)
    Do $$$AssertStatusOK(tSC, "past its idle time the seat no longer refuses: " _ tOut)
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Held(), 0, "the seat is empty")
    Do $$$AssertEquals(##class(OcuRush.Store.Game).Current().Day, 0, "the game is at day 0")
}

/// AC5 (AD-10): a place in the queue with the seat empty survives the reload, nobody is admitted during it, and the first gated request after it admits the place with a new game at
/// day 0 of the new content.
Method TestAPlaceThatWaitsSurvivesAndIsAdmittedAtDayZero()
{
    Set tQueued = ..Queued()
    Do $$$AssertNotEquals(tQueued, "", "a place waits")
    Do ..PlayDayOne()
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tDir = ..EditedCopy("The recommendation was edited. Move the whole lot while it still sells.")
    Set tSC = ..Reload(..#SEASON, tDir, .tOut)
    Do $$$AssertStatusOK(tSC, "the reload runs: " _ tOut)
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).View(tQueued).status _ "|" _ ##class(OcuRush.Engine.Seat).View(tQueued).position, "queued|1", "the place still waits at 1")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Held(), 0, "nobody was admitted during the reload")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "the reload started one new game")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Turn).Route("state", tQueued, .tReply), "the first gated request after the reload")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).View(tQueued).status, "seated", "admits the place")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Status, "0|ready", "at day 0 of the new content")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 2, "after one more new game, the admission's")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tCopy), "the accepted copy is read")
    Do $$$AssertEquals(..SceneOf(tCopy, ..#SCENE).recommendation, "The recommendation was edited. Move the whole lot while it still sells.", "the copy holds the edit")
}

/// AC5: while another process holds the turn for more than its wait of 5 seconds the reload is refused with the busy words, and the record, the rows, the run and the snapshot are unchanged.
Method TestABusyTurnRefusesTheReload()
{
    Do ..PlayDayOne()
    Set tCounts = ##class(OcuRush.Test.SeasonActivation).Counts(), tFootprint = ##class(OcuRush.Test.SeasonActivation).Snapshot(), tStand = ..Stand()
    Set tDir = ..EditedCopy("The recommendation was edited. Move the whole lot while it still sells.")
    Do $$$AssertStatusOK(##class(OcuRush.Test.WorldLock).StartHolder("OcuRush.Engine.TurnLock"), "another process holds the turn")
    If $Get(^OcuRush.Test.WorldLock) '= "held" Return
    Set tSC = ..Reload(..#SEASON, tDir, .tOut)
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Do $$$AssertStatusNotOK(tSC, "the reload is refused")
    Do $$$AssertEquals($System.Status.GetOneStatusText(tSC), ##class(OcuRush.Engine.Turn).#BUSYTEXT, "the error holds the busy words")
    Do $$$AssertEquals(##class(OcuRush.Test.SeasonActivation).Snapshot(), tFootprint, "the record and the copy are unchanged")
    Do $$$AssertEquals(##class(OcuRush.Test.SeasonActivation).Counts(), tCounts, "every row count is unchanged")
    Do $$$AssertEquals(..Stand(), tStand, "the run, the game and the snapshot are unchanged")
}

/// AC5: <method>OcuRush.Install.Installer.ReloadSeason</method> while another process holds the turn for more than its wait of 5 seconds returns the busy error with a <b>refused</b> report that
/// names the season and holds the busy words as its one fault, before it touches the content; the record, the rows, the run, the game and the snapshot are unchanged.
Method TestReloadSeasonOnABusyTurnReportsARefusal()
{
    Do ..PlayDayOne()
    Set tCounts = ##class(OcuRush.Test.SeasonActivation).Counts(), tFootprint = ##class(OcuRush.Test.SeasonActivation).Snapshot(), tStand = ..Stand()
    Set tDir = ..EditedCopy("The recommendation was edited. Move the whole lot while it still sells.")
    Do $$$AssertStatusOK(##class(OcuRush.Test.WorldLock).StartHolder("OcuRush.Engine.TurnLock"), "another process holds the turn")
    If $Get(^OcuRush.Test.WorldLock) '= "held" Return
    Kill ^||OcuRush.Test.SeasonReload
    Set tSC = ..CallText("OcuRush.Test.SeasonReload", "ReloadSeasonReport", .tOut, ..#SEASON, tDir)
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Do $$$AssertStatusNotOK(tSC, "the reload is refused")
    Do $$$AssertEquals($System.Status.GetOneStatusText(tSC), ##class(OcuRush.Engine.Turn).#BUSYTEXT, "the error holds the busy words")
    Set tReport = {}.%FromJSON($Get(^||OcuRush.Test.SeasonReload("report"), "{}"))
    Do $$$AssertEquals(tReport.result _ "|" _ tReport.season _ "|" _ tReport.faults.%Size(), "refused|" _ ..#SEASON _ "|1", "the report says refused for the season with one fault")
    Do $$$AssertEquals(tReport.faults.%Get(0), ##class(OcuRush.Engine.Turn).#BUSYTEXT, "and the fault is the busy words")
    Do $$$AssertEquals(##class(OcuRush.Test.SeasonActivation).Snapshot(), tFootprint, "the record and the copy are unchanged")
    Do $$$AssertEquals(##class(OcuRush.Test.SeasonActivation).Counts(), tCounts, "every row count is unchanged")
    Do $$$AssertEquals(..Stand(), tStand, "the run, the game and the snapshot are unchanged")
}

/// With the same season and design and a snapshot that is not for the registry, the reload takes the design path: it loads nothing it already holds, takes the snapshot again and says so, and
/// prints no scenes-and-rules line.
Method TestAStaleSnapshotIsTakenAgain()
{
    Set tCounts = ##class(OcuRush.Test.SeasonActivation).Counts(), tDataset = ##class(OcuRush.Season.Active).Dataset()
    Set ^OcuRush.Snapshot("signature") = "[]"
    Do $$$AssertNotTrue(##class(OcuRush.Engine.Snapshot).Matches(tDataset), "the snapshot is stale")
    Set tSC = ..Reload(..#SEASON, "", .tOut)
    Do $$$AssertStatusOK(tSC, "the reload succeeds: " _ tOut)
    Do $$$AssertTrue(tOut [ ("Season: " _ ..#SEASON _ " active; dataset " _ $Extract(tDataset, 1, 12) _ " already loaded"), "the season's rows were already loaded: " _ tOut)
    Do $$$AssertTrue(tOut [ ("Snapshot: taken for dataset " _ $Extract(tDataset, 1, 12)), "the snapshot was taken again: " _ tOut)
    Do $$$AssertNotTrue(tOut [ "scenes and rules loaded", "the scenes-and-rules path was not taken")
    Do $$$AssertTrue(##class(OcuRush.Engine.Snapshot).Matches(tDataset), "the snapshot matches again")
    Do $$$AssertEquals(##class(OcuRush.Season.Active).Dataset(), tDataset, "the dataset is unchanged")
    Do $$$AssertEquals(##class(OcuRush.Test.SeasonActivation).Counts(), tCounts, "every row count is unchanged")
}

/// A copy of the season whose only change is its <b>dayZero</b> (one day earlier, still before day 1) is no reload of scenes and rules: the reload activates the season again (a
/// <b>Season:</b> line, no scenes-and-rules line), the accepted copy holds the new <b>dayZero</b>, the game is at day 0 of the next run, ready, and the start is clean.
Method TestAChangedDayZeroActivatesTheSeasonAgain()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tDir = ..EditedCopy("", "", "", "2026-12-10")
    Set tSC = ..Reload(..#SEASON, tDir, .tOut)
    Do $$$AssertStatusOK(tSC, "the reload succeeds: " _ tOut)
    Do $$$AssertTrue(tOut [ ("Season: " _ ..#SEASON _ " active"), "the season was activated again: " _ tOut)
    Do $$$AssertNotTrue(tOut [ "scenes and rules loaded", "the scenes-and-rules path was not taken")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tCopy), "the accepted copy is read")
    Do $$$AssertEquals(tCopy.dayZero, "2026-12-10", "the copy holds the new dayZero")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Day _ "|" _ tGame.Status, "0|ready", "the game is at day 0, ready")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "the run is one higher")
    Do $$$AssertEquals(..Unclean(), "", "the start is clean, at the starting fingerprint")
}

}
