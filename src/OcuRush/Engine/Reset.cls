/// Reset and new game (AD-5). <method>Reset</method> puts the product's tables back to the active season's starting
/// snapshot (<class>OcuRush.Engine.Snapshot</class>) and the store back to a game at day 0; <method>NewGame</method>
/// does the same and starts the next run. The run number, <b>^OcuRush.Run</b>, is changed by <method>NewGame</method>, by one, and
/// otherwise only by the installer's warm-up game, which sets it back to its value before the warm-up (<method>RestoreRun</method>). The steps, in order:
/// <ol>
/// <li>The precondition, which changes nothing when it fails: a season is active, and the snapshot is the one to
/// reset to (<method>OcuRush.Engine.Snapshot.Problem</method>); for the installer's reset to the snapshot of an older registry, one that lacks a table
/// the registry now lists is refused after a played day (<method>Precondition</method>).</li>
/// <li>Under the world lock, <class>OcuRush.Engine.WorldLock</class> (10 seconds): the game row's status becomes <b>resetting</b> (the row
/// is made when there is none), and <method>NewGame</method> adds one to the run.</li>
/// <li>Outside the lock, the work the scenes left is cleared (<method>ClearWork</method>) right after the game is marked: the
/// queues of the production items that hold a message, the waiting processes and the workflow tasks. A process that starts while
/// the game is <b>resetting</b> writes nothing, and a scene process that waits in its own code to report an action status (<method>OcuRush.Production.SceneProcess.OnResponse</method>) ends by itself
/// when it sees the reset, so the deletion finds it ended; one that is already inside the product's wait for an action status is deleted by the retry of
/// <method>OcuRush.Product.Analysis.ClearSceneWork</method>, which takes up to about 25 seconds.</li>
/// <li>Outside the lock, with the run in the call context: each registry table's rows are listed (only the rows in the scope for a
/// table whose registry entry has a <b>scope</b>) through the documented data API, and in a table the snapshot holds rows for each row whose
/// listed columns differ from the snapshot's is put back. A kit lot's quantity is set back through
/// <method>OcuRush.Product.World.SetLotQuantity</method> and a truck through <method>OcuRush.Product.World.RestoreShipment</method> (SQL, letter
/// (e)) when its snapshot row holds exactly the registry's columns of the right types (<method>RestoreBySQL</method>); any other row is patched
/// through the data API. Each row whose uid starts <b>OCR-</b> is deleted through the data API. A snapshot row the table no longer holds
/// stops the reset with an error naming the table and the uid, except in a scoped table, where the snapshot rows that are no longer in
/// the scope are put back with their snapshot columns; the data API's deletes and patches of a table run in parallel worker jobs
/// (<method>PatchBack</method>, which the installer's removal of a season's rows calls too), and any call or write that fails stops the reset; a row that is neither a game row nor in the snapshot also
/// stops the reset.</li>
/// <li>The product's cubes are synchronized and OcuRush's own cubes are rebuilt; then the cubes that only the dashboard reads
/// (<method>DashboardCubes</method>) are rebuilt too, here and in the board that ends the season, never in an advance. One of those that cannot be rebuilt is written to the
/// engine log and does not stop the reset (<method>BuildDashboardCubes</method>).</li>
/// <li>Outside the lock, first the wait for the analyses the product has queued or is running in its own engine (<method>SettleAnalyses</method>: at most
/// <parameter>ANALYSISWAIT</parameter> seconds, none when none is unfinished; the seconds it took are kept in the process-private node <b>^||OcuRush.Settled</b>), so that an analysis the product starts a moment later cannot
/// write into the next game; a wait that runs out is written to the engine log as one <b>failure</b> row, code <b>settle-wait-expired</b>
/// (<class>OcuRush.Engine.Log</class>), and the reset goes on. Then, after the event cube is rebuilt empty, so that the product's minute task cannot raise a deleted
/// issue again from a stale cube: every issue analysis of a game issue or of an issue that no longer exists is deleted with
/// the options it lists (<method>OcuRush.Product.Issues.DeleteGameAnalyses</method>), and then every game issue
/// (<method>OcuRush.Product.Issues.IsGameIssue</method>: an <b>impactedObjectId</b> that starts <b>OCR-</b>, or none with one of
/// OcuRush's own KPIs as the raiser) is deleted through the documented data API, with the run in the call
/// context (<method>ClearIssues</method> deletes the analyses, <method>DeleteIssues</method> lists and deletes the issues).</li>
/// <li>Outside the lock, the product's issue cube is synchronized (<method>SyncIssueCube</method>), so that the
/// issue cube, which the dashboard reads, lists no issue the reset deleted.</li>
/// <li>Outside the lock, <method>ClearWork</method> runs a second time, so that work a process started while the reset ran
/// is taken too, and the game's analyses and options are deleted once more
/// (<method>OcuRush.Product.Issues.DeleteGameAnalyses</method>), so that an analysis the product finished meanwhile is gone.</li>
/// <li>Under the lock: every <b>OcuRush.Store.*</b> table is cleared except <class>OcuRush.Store.Game</class>
/// (and, in the call log, the rows that carry no run), and the game row becomes day 0 of the active season, on the
/// season's <b>dayZero</b> date, with the status <b>ready</b>.</li>
/// <li>Once the game is ready, with no lock, the choice path's reads are done once (<method>OcuRush.Engine.Choice.Warm</method>), so that the game's first
/// click is not the first use of that code; it writes only the call-log row of its one product read (and, when it fails, one engine-log row), and it never fails the reset.</li>
/// </ol>
/// An error at any step is returned, and the status stays <b>resetting</b>, so the next call runs in full. No lock
/// is held while a call to the product or a cube build runs (Conventions, Concurrency). Nothing is written to the
/// current device.
Class OcuRush.Engine.Reset Extends %RegisteredObject
{

/// The prefix of the class names of the engine's store.
Parameter STORE = "OcuRush.Store.";

/// The cube that only the dashboard reads (<method>DashboardCubes</method>).
Parameter DASHBOARDCUBE = "OcuRushStockCube";

/// The store class that is never cleared.
Parameter GAME = "OcuRush.Store.Game";

/// The store class whose rows that carry no run are kept: the calls of the installer and of tests.
Parameter CALLLOG = "OcuRush.Store.CallLog";

/// The most seconds <method>SettleAnalyses</method> waits for analyses the product has not finished.
Parameter ANALYSISWAIT = 3;

/// The class that reads and deletes the product's issues through the documented data API (<method>DeleteIssues</method>).
Parameter DATASET = "OcuRush.Product.Dataset";

/// The most worker jobs that delete and patch a table's rows at once (<method>PatchBack</method>).
Parameter WORKERS = 4;

/// The run number, 0 before the first new game.
ClassMethod Run() As %Integer
{
    Return +$Get(^OcuRush.Run)
}

/// Sets the run number back to <var>run</var>, a run number <method>Run</method> returned earlier. Only the installer's warm-up game uses it
/// (<method>OcuRush.Install.Installer.StepWarm</method>), once the game's new game has finished and nothing of it is left, so that the first game
/// after an install is counted from the run the instance had before the warm-up. It refuses a <var>run</var> that is above the current run,
/// and while a reset is in progress (the game is <b>resetting</b>).
ClassMethod RestoreRun(run As %Integer) As %Status
{
    If (run '? 1.N) || (+run > ..Run()) {
        Return $$$ERROR($$$GeneralError, "The run number is set back to an earlier run only; it was given '" _ run _ "' and the run is " _ ..Run() _ ".")
    }
    If ..InProgress() Return $$$ERROR($$$GeneralError, "The run number is not set back while a reset is in progress.")
    Set ^OcuRush.Run = +run
    Return $$$OK
}

/// 1 while the game is marked <b>resetting</b>: a reset or a new game began and has not finished. Every mutating route
/// answers <b>409 reset-in-progress</b> while it is 1, except <b>POST /game</b>, which is the way out of a reset that stopped.
ClassMethod InProgress() As %Boolean
{
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Return $IsObject(tGame) && (tGame.Status = "resetting")
}

/// Starts a new game: <method>Reset</method>, and in its marking step one is added to the run. <var>run</var>
/// returns the run number, the new one when the marking step happened. When the reset succeeded, in live weather mode it arms the forecast
/// fetch of the new run (<method>OcuRush.Engine.Weather.Ahead</method> for day 0), which the weather item runs in the background; a plain
/// <method>Reset</method> arms nothing.
ClassMethod NewGame(Output run As %Integer) As %Status
{
    Set tSC = ..Execute(1, 0, .run)
    If $$$ISOK(tSC) Do ##class(OcuRush.Engine.Weather).Ahead(run, 0, 1)
    Return tSC
}

/// Resets the game to day 0 of the active season and leaves the run number as it is, so work that carries the
/// current run is not refused by its run after it; a game is started over with <method>NewGame</method>, whose new
/// run makes the old game's late work refused (AD-5). <var>oldRegistry</var> is 1
/// only for <method>OcuRush.Install.Installer.ActivateSeason</method>, which restores what a snapshot taken for an
/// older registry holds before it takes a new one: the snapshot's dataset must match, its registry signature need
/// not.
ClassMethod Reset(oldRegistry As %Boolean = 0) As %Status
{
    Return ..Execute(0, oldRegistry, .tRun)
}

/// The steps of <method>Reset</method> and <method>NewGame</method>; <var>newRun</var> is 1 for a new game.
ClassMethod Execute(newRun As %Boolean, oldRegistry As %Boolean, Output run As %Integer) As %Status [ Private ]
{
    Set run = ..Run()
    Try {
        Set tSC = ..Precondition(oldRegistry)
        If $$$ISERR(tSC) Return tSC
        Set tSC = ..Mark(newRun, .run)
        If $$$ISERR(tSC) Return tSC
        Set tSC = ..ClearWork()
        If $$$ISERR(tSC) Return tSC
        Set tSC = ..RestoreTables({"run": (run)})
        If $$$ISERR(tSC) Return tSC
        Set tSC = ..SyncCubes()
        If $$$ISERR(tSC) Return tSC
        Do ..BuildDashboardCubes()
        Set ^||OcuRush.Settled = 0
        Set tSC = ..SettleAnalyses()
        If $$$ISERR(tSC) Return tSC
        Set tSC = ..ClearIssues({"run": (run)})
        If $$$ISERR(tSC) Return tSC
        Set tSC = ..SyncIssueCube()
        If $$$ISERR(tSC) Return tSC
        Set tSC = ..ClearWork()
        If $$$ISERR(tSC) Return tSC
        Set tSC = ##class(OcuRush.Product.Issues).DeleteGameAnalyses(, ..KpiNames())
        If $$$ISERR(tSC) Return tSC
        Set tSC = ..Finish(newRun)
        If $$$ISERR(tSC) Return tSC
        Do ##class(OcuRush.Engine.Choice).Warm()
    } Catch ex {
        Return $$$ERROR($$$GeneralError, "The reset stopped on a runtime error: " _ ex.DisplayString())
    }
    Return $$$OK
}

/// An error, changing nothing, unless a season is active and the snapshot is the one to reset to. With <var>oldRegistry</var> 1 the snapshot
/// must be for the active dataset and may have been taken for another registry, but not one that lacked a table the registry now lists with
/// columns or listed other columns or another scope for it (<method>RegistryGap</method>): a reset cannot put back what the snapshot never kept, so
/// the reset is refused, naming the table, unless the game is at day 0 and <b>ready</b> (no game has changed the world since the last reset). The
/// installer calls it before it changes anything, so that an activation or a reload is refused whole.
ClassMethod Precondition(oldRegistry As %Boolean) As %Status
{
    If ##class(OcuRush.Season.Active).Id() = "" {
        Return $$$ERROR($$$GeneralError, "No season is active, so there is no game to reset; run the installer again.")
    }
    Set tDataset = ##class(OcuRush.Season.Active).Dataset()
    If oldRegistry {
        If (##class(OcuRush.Engine.Snapshot).Dataset() = "") || (##class(OcuRush.Engine.Snapshot).Dataset() '= tDataset) {
            Return $$$ERROR($$$GeneralError, "The starting snapshot is not for the active season's dataset, so the game was not reset; run the installer again.")
        }
        Set tGame = ##class(OcuRush.Store.Game).Current()
        If $IsObject(tGame) && ((tGame.Day '= 0) || (tGame.Status '= "ready")) {
            Set tGap = ..RegistryGap()
            If tGap '= "" {
                Return $$$ERROR($$$GeneralError, "The starting snapshot was taken for a reset registry that did not list " _ tGap _ ", and a day has been played since the last reset, so that table cannot be put back. Nothing was changed. Install a fresh instance to activate the season.")
            }
        }
        Return $$$OK
    }
    Set tProblem = ##class(OcuRush.Engine.Snapshot).Problem(tDataset)
    If tProblem '= "" Return $$$ERROR($$$GeneralError, tProblem _ ", so the game was not reset; run the installer again.")
    Return $$$OK
}

/// The first table of the current registry that lists columns and that the starting snapshot's registry signature does not cover, as
/// <b>&lt;table&gt; (&lt;columns&gt;)</b>, or "": the signature has no entry for the table, or its entry holds other columns or another scope. A
/// signature that cannot be read covers nothing.
ClassMethod RegistryGap() As %String
{
    Kill tOld
    Try {
        Set tSignature = {}.%FromJSON($Get(^OcuRush.Snapshot("signature")))
        Set tIter = tSignature.%GetIterator()
        While tIter.%GetNext(, .tEntry) {
            Set tOld(tEntry.table) = tEntry.columns.%ToJSON() _ "|" _ $Select(tEntry.%IsDefined("scope"): tEntry.scope.%ToJSON(), 1: "")
        }
    } Catch ex {
        Kill tOld
    }
    Set tIter = ##class(OcuRush.Engine.ResetRegistry).Tables().%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If 'tEntry.columns.%Size() Continue
        Set tNow = tEntry.columns.%ToJSON() _ "|" _ $Select(tEntry.%IsDefined("scope"): tEntry.scope.%ToJSON(), 1: "")
        If $Get(tOld(tEntry.table)) '= tNow {
            Set tNames = "", tColumns = tEntry.columns.%GetIterator()
            While tColumns.%GetNext(, .tColumn) {
                Set tNames = tNames _ $Select(tNames = "": "", 1: ", ") _ tColumn
            }
            Return tEntry.table _ " (" _ tNames _ ")"
        }
    }
    Return ""
}

/// Under the world lock: marks the game <b>resetting</b>, and adds one to the run for a new game; <var>run</var>
/// returns the run number.
ClassMethod Mark(newRun As %Boolean, Output run As %Integer) As %Status [ Private ]
{
    If $$$ISERR(##class(OcuRush.Engine.WorldLock).Take()) {
        Return $$$ERROR($$$GeneralError, "The world lock was not taken within " _ ##class(OcuRush.Engine.WorldLock).#SECONDS _ " seconds, so nothing was changed.")
    }
    Set tSC = $$$OK
    Try {
        Set tGame = ##class(OcuRush.Store.Game).Current()
        If '$IsObject(tGame) Set tGame = ##class(OcuRush.Store.Game).%New()
        Set tGame.Status = "resetting"
        Set tSC = tGame.%Save()
        If $$$ISOK(tSC) && newRun Set run = $Increment(^OcuRush.Run)
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ##class(OcuRush.Engine.WorldLock).Release()
    Return tSC
}

/// Puts every registry table back as the snapshot holds it (step 3 of the class description), with <var>context</var>
/// on every call.
ClassMethod RestoreTables(context As %DynamicObject) As %Status [ Private ]
{
    Set tIter = ##class(OcuRush.Engine.ResetRegistry).Tables().%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tSC = ##class(OcuRush.Product.Dataset).ListRecords(tEntry.api, .tRows, 1000, context, tEntry.%Get("scope"))
        If $$$ISERR(tSC) Return tSC
        Set tSC = ..RestoreTable(tEntry, tRows, context)
        If $$$ISERR(tSC) Return tSC
    }
    Return $$$OK
}

/// Puts the table of the registry entry <var>entry</var> back: <var>rows</var> is what the table holds now (for an entry with a
/// <b>scope</b>, the rows in the scope). In a scoped table a snapshot row that <var>rows</var> lacks is a row the game moved out of the
/// scope, and it is put back with its snapshot row. A row to put back goes through <method>RestoreBySQL</method> when it can, and
/// otherwise its patch joins the data API calls of the table: those, with the deletes of the game's rows, run in parallel
/// (<method>PatchBack</method>) after the SQL restores.
ClassMethod RestoreTable(entry As %DynamicObject, rows As %DynamicArray, context As %DynamicObject) As %Status [ Private ]
{
    Set tHeld = ''##class(OcuRush.Engine.Snapshot).Uids(entry.table).%Size()
    Set tScoped = $IsObject(entry.%Get("scope"))
    Set tCalls = []
    Kill tSeen
    Set tIter = rows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tSeen(tRow.uid) = ""
    }
    If tHeld {
        Set tIter = ##class(OcuRush.Engine.Snapshot).Uids(entry.table).%GetIterator()
        While tIter.%GetNext(, .tUid) {
            If '$Data(tSeen(tUid)) {
                If 'tScoped {
                    Return $$$ERROR($$$GeneralError, "The reset could not restore " _ entry.table _ ": the row " _ tUid _ " of the starting snapshot is not in the table.")
                }
                Set tSC = ..PutBack(entry, tUid, "", tCalls)
                If $$$ISERR(tSC) Return tSC
            }
        }
    }
    Set tIter = rows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tUid = tRow.uid
        If $Extract(tUid, 1, $Length(##class(OcuRush.Engine.Snapshot).#GAMEPREFIX)) = ##class(OcuRush.Engine.Snapshot).#GAMEPREFIX {
            Do tCalls.%Push({"action": "delete", "uid": (tUid)})
            Continue
        }
        If 'tHeld Continue
        Set tSnap = ##class(OcuRush.Engine.Snapshot).Row(entry.table, tUid)
        If '$IsObject(tSnap) {
            Return $$$ERROR($$$GeneralError, "The reset could not restore " _ entry.table _ ": the row " _ tUid _ " is neither a game row nor in the starting snapshot.")
        }
        If ..Differs(tSnap, tRow) {
            Set tSC = ..PutBack(entry, tUid, tRow, tCalls)
            If $$$ISERR(tSC) Return tSC
        }
    }
    Return ..PatchBack(entry, tCalls, context)
}

/// Puts the row <var>uid</var> of the registry entry <var>entry</var>'s table back to its snapshot row: by SQL when
/// <method>RestoreBySQL</method> can, and otherwise by adding its patch to <var>calls</var>, the data API calls of the table
/// (a dynamic array of <b>{action, uid}</b>). <var>row</var> is the row as the table holds it now, "" for a row outside the scope. An
/// error says which table and row could not be put back and why.
ClassMethod PutBack(entry As %DynamicObject, uid As %String, row, calls As %DynamicArray) As %Status [ Private ]
{
    Set tSnap = ##class(OcuRush.Engine.Snapshot).Row(entry.table, uid)
    Set tSC = ..RestoreBySQL(entry, uid, tSnap, row, .tDone)
    If $$$ISERR(tSC) Return $$$ERROR($$$GeneralError, "The reset could not restore " _ entry.table _ " row " _ uid _ ": " _ $System.Status.GetOneStatusText(tSC))
    If 'tDone Do calls.%Push({"action": "patch", "uid": (uid)})
    Return $$$OK
}

/// Puts the row <var>uid</var> of the table of the registry entry <var>entry</var> back to the snapshot row <var>snap</var> by SQL, through the
/// gateway's typed write, when the row is one of two shapes, and returns in <var>done</var> 1 when it did. A <b>SC_Data.SupplyShipment</b> row
/// whose snapshot holds exactly the registry's three columns, <b>status</b> a string and <b>actualTimeOfArrival</b> and <b>updatedEta</b> JSON null,
/// is put back by <method>OcuRush.Product.World.RestoreShipment</method>, whatever <var>row</var> holds. A <b>SC_Data.ProductInventory</b> row
/// whose snapshot holds exactly <b>quantity</b>, a whole number, and whose listed <var>row</var> holds a whole number, is put back by
/// <method>OcuRush.Product.World.SetLotQuantity</method> from the listed quantity to the snapshot's. Any other row sets <var>done</var> to 0
/// and writes nothing. The status is the write's: a write that changes no row, or not exactly one, is an error that names the row.
ClassMethod RestoreBySQL(entry As %DynamicObject, uid As %String, snap, row, Output done As %Boolean) As %Status [ Private ]
{
    Set done = 0
    If '$IsObject(snap) Return $$$OK
    If entry.table = "SC_Data.SupplyShipment" {
        If (snap.%Size() '= 3) || (snap.%GetTypeOf("status") '= "string") || (snap.%GetTypeOf("actualTimeOfArrival") '= "null") || (snap.%GetTypeOf("updatedEta") '= "null") Return $$$OK
        Set done = 1
        Return ##class(OcuRush.Product.World).RestoreShipment(uid, snap.status)
    }
    If entry.table = "SC_Data.ProductInventory" {
        If '$IsObject(row) || (snap.%Size() '= 1) || (snap.%GetTypeOf("quantity") '= "number") || (row.%GetTypeOf("quantity") '= "number") Return $$$OK
        If (snap.quantity '? 1.N) || (row.quantity '? 1.N) Return $$$OK
        Set done = 1
        Return ##class(OcuRush.Product.World).SetLotQuantity(uid, row.quantity, snap.quantity)
    }
    Return $$$OK
}

/// Runs the data API calls <var>calls</var> (a dynamic array of <b>{action, uid}</b>, <b>action</b> <b>patch</b> or <b>delete</b>) of the registry entry
/// <var>entry</var>'s table (any object with <b>api</b> and <b>table</b>: the installer's removal of a season's rows passes a kit manifest entry), with <var>context</var> on every call. They run in parallel, in at most <parameter>WORKERS</parameter> worker jobs of
/// <class>%SYSTEM.WorkMgr</class>, each through <method>RestoreRow</method>; a worker runs in this namespace with this process's
/// security context, and nothing a worker does is written to the current device. Returns when every call has finished: OK when
/// each succeeded, otherwise an error that names the table and holds the first failure. Makes no call when <var>calls</var> is empty.
ClassMethod PatchBack(entry As %DynamicObject, calls As %DynamicArray, context As %DynamicObject) As %Status
{
    If calls.%Size() = 0 Return $$$OK
    Set tContext = $Select($IsObject(context): context.%ToJSON(), 1: "")
    Set tQueue = $System.WorkMgr.%New("-d", ..#WORKERS)
    If '$IsObject(tQueue) {
        Return $$$ERROR($$$GeneralError, "The reset could not start the workers that restore " _ entry.table _ ": " _ $System.Status.GetOneStatusText($Get(%objlasterror, $$$ERROR($$$GeneralError, "no work queue"))))
    }
    Set tSC = $$$OK
    Set tIter = calls.%GetIterator()
    While tIter.%GetNext(, .tCall) {
        Set tSC = tQueue.Queue("##class(OcuRush.Engine.Reset).RestoreRow", entry.api, entry.table, tCall.action, tCall.uid, tContext)
        If $$$ISERR(tSC) Quit
    }
    Set tWait = tQueue.Sync("-d")
    If $$$ISOK(tSC) Set tSC = tWait
    If $$$ISERR(tSC) {
        Return $$$ERROR($$$GeneralError, "The reset could not restore every row of " _ entry.table _ " through the data API: " _ $System.Status.GetOneStatusText(tSC))
    }
    Return $$$OK
}

/// The work unit of <method>PatchBack</method>, run in a worker job: for <var>action</var> <b>delete</b> deletes the record <var>uid</var> of the data API
/// <var>api</var> (<method>OcuRush.Product.Dataset.DeleteRecord</method>), and for <b>patch</b> patches it back to the row the starting snapshot holds
/// for it in <var>table</var> (<method>OcuRush.Product.Dataset.PatchRecord</method>), with the call context <var>context</var> (its JSON text; "" for
/// none). Writes nothing to the current device.
ClassMethod RestoreRow(api As %String, table As %String, action As %String, uid As %String, context As %String = "") As %Status
{
    Try {
        Set tContext = $Select(context = "": "", 1: {}.%FromJSON(context))
        If action = "delete" Return ##class(OcuRush.Product.Dataset).DeleteRecord(api, uid, tContext)
        If action '= "patch" Return $$$ERROR($$$GeneralError, "The reset does not know the restore action '" _ action _ "' for " _ table _ " " _ uid _ ".")
        Return ##class(OcuRush.Product.Dataset).PatchRecord(api, uid, ##class(OcuRush.Engine.Snapshot).Row(table, uid), tContext)
    } Catch ex {
        Return ex.AsStatus()
    }
}

/// 1 when a column that the snapshot row <var>snap</var> holds has another type or value in <var>row</var>. A column that the
/// snapshot holds as JSON null equals a column the record lacks.
ClassMethod Differs(snap As %DynamicObject, row As %DynamicObject) As %Boolean [ Private ]
{
    Set tIter = snap.%GetIterator()
    While tIter.%GetNext(.tKey, .tValue, .tType) {
        If tType = "null" {
            If (row.%GetTypeOf(tKey) '= "null") && (row.%GetTypeOf(tKey) '= "unassigned") Return 1
            Continue
        }
        If row.%GetTypeOf(tKey) '= tType Return 1
        If tType = "number" {
            If +tValue '= +row.%Get(tKey) Return 1
        } ElseIf tValue '= row.%Get(tKey) {
            Return 1
        }
    }
    Return 0
}

/// Synchronizes the product's issue cube (<method>OcuRush.Product.Cubes.SynchIssueCube</method>), the step after the game's issues are deleted, so that the
/// issue cube, which the dashboard reads, lists no issue the reset deleted. An error says the issue cube could not be synchronized.
ClassMethod SyncIssueCube() As %Status [ Private ]
{
    Set tSC = ##class(OcuRush.Product.Cubes).SynchIssueCube()
    If $$$ISERR(tSC) Return $$$ERROR($$$GeneralError, "The product's issue cube could not be synchronized: " _ $System.Status.GetOneStatusText(tSC))
    Return $$$OK
}

/// Synchronizes the product's cubes and rebuilds OcuRush's own cubes (step 4): those named in <var>cubes</var> (a dynamic array of cube names),
/// every one of <class>OcuRush.Install.CustomObjects</class> when <var>cubes</var> is "". The advance's phase 2 calls it too, so the
/// event cube lists the day's new rows, and <method>OcuRush.Engine.Board.Compute</method> calls it with the ledger cube alone. <var>probe</var> is, when it
/// succeeds, <b>{synchAttempts, buildAttempts, lockRows}</b>: the calls the product's synchronization made, the most calls any one cube's build made, and
/// how many finished rows of the cube event log, written from before the synchronization to the end of the builds, carry the lock error
/// (<method>OcuRush.Product.Cubes.LockRows</method>); "" when it fails. It counts and does not time.
ClassMethod SyncCubes(cubes As %DynamicArray = "", Output probe) As %Status
{
    Set probe = ""
    Set tMark = ##class(OcuRush.Product.Cubes).LastCubeEventId()
    Set tSC = ##class(OcuRush.Product.Cubes).SynchProductCubes(.tSynch)
    If $$$ISERR(tSC) Return $$$ERROR($$$GeneralError, "The product's cubes could not be synchronized: " _ $System.Status.GetOneStatusText(tSC))
    Set tSC = ##class(OcuRush.Product.Cubes).BuildOwnCubes($Select($IsObject(cubes): cubes, 1: ##class(OcuRush.Install.CustomObjects).List().cubes), , , .tAttempts, .tFacts, .tFailed)
    If $$$ISERR(tSC) Return $$$ERROR($$$GeneralError, "The cube " _ tFailed _ " could not be rebuilt: " _ $System.Status.GetOneStatusText(tSC))
    Set probe = {"synchAttempts": (+$Get(tSynch)), "buildAttempts": (+$Get(tAttempts)), "lockRows": (##class(OcuRush.Product.Cubes).LockRows(tMark))}
    Return $$$OK
}

/// The names of the cubes that only the dashboard reads, as a dynamic array: <b>OcuRushStockCube</b>, the stock figure's cube
/// (<class>OcuRush.BI.Late.StockCube</class>). A reset builds them (<method>BuildDashboardCubes</method>), the board that ends the season builds them
/// (<method>OcuRush.Engine.Board.Compute</method>) and the installer builds them with OcuRush's other cubes. The advance never does, so its seconds
/// do not move (AD-17).
ClassMethod DashboardCubes() As %DynamicArray
{
    Return [(..#DASHBOARDCUBE)]
}

/// Rebuilds the cubes of <method>DashboardCubes</method>, each retried when it loses its lock
/// (<method>OcuRush.Product.Cubes.BuildOwnCubes</method>). Only the dashboard reads them, so a cube that cannot be rebuilt stops neither a new game nor the season's result: an
/// error writes one engine log row (<method>OcuRush.Engine.Log.Failure</method>, source <b>OcuRush.Engine.Reset:BuildDashboardCubes</b>, code
/// <b>dashboard-cube-not-built</b>, the current run) that names the cube, and is returned; the reset and the board do not read the status and go on.
ClassMethod BuildDashboardCubes() As %Status
{
    Set tFailed = ""
    Try {
        Set tSC = ##class(OcuRush.Product.Cubes).BuildOwnCubes(..DashboardCubes(), , , .tAttempts, .tFacts, .tFailed)
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    If $$$ISOK(tSC) Return $$$OK
    Set tSC = $$$ERROR($$$GeneralError, "The cube " _ tFailed _ ", which only the dashboard reads, could not be rebuilt: " _ ##class(OcuRush.Engine.Log).StatusText(tSC))
    Do ##class(OcuRush.Engine.Log).Failure("OcuRush.Engine.Reset:BuildDashboardCubes", "dashboard-cube-not-built", ##class(OcuRush.Engine.Log).StatusText(tSC), ..Run())
    Return tSC
}

/// Clears the work the scenes left (the steps named in the class description): the queues of OcuRush's production items that hold a message, the waiting OcuRush
/// processes and the workflow tasks of the role <b>OcuRush Workflow</b>
/// (<method>OcuRush.Product.Analysis.ClearSceneWork</method>). It takes no lock and is safe to run twice.
ClassMethod ClearWork() As %Status
{
    Return ##class(OcuRush.Product.Analysis).ClearSceneWork()
}

/// Waits, outside every lock, while the product holds an analysis that is queued or running in its own engine
/// (<method>OcuRush.Product.Issues.UnsettledAnalysisCount</method>), reading it every 0.1 second for at most <parameter>ANALYSISWAIT</parameter> seconds: the
/// product's queue starts an analysis a moment after it is created, and one that starts after the game's analyses were deleted would write into the next game. One
/// read when none is unfinished, so a quiet reset waits for nothing. When the wait runs out with an analysis still unfinished (one last read after the wait), it writes one engine log
/// row (<method>OcuRush.Engine.Log.Failure</method>, source <b>OcuRush.Engine.Reset:SettleAnalyses</b>, code <b>settle-wait-expired</b>, the run of the reset) whose text holds
/// the seconds waited, to one decimal, and the number still unfinished, and goes on. Returns an error only when the count cannot be read. The seconds the wait took, to
/// three decimals (about 0 when no analysis was unfinished), go to the process-private node <b>^||OcuRush.Settled</b>, which <method>Execute</method> sets to 0 before the
/// wait: the play-through reads it to leave the wait out of the reset's seconds (AD-17).
ClassMethod SettleAnalyses() As %Status
{
    Try {
        Set tStart = $ZHorolog, tLeft = 0
        For tRound = 1:1:(..#ANALYSISWAIT * 10) {
            Set tLeft = ##class(OcuRush.Product.Issues).UnsettledAnalysisCount()
            If 'tLeft Quit
            Hang 0.1
        }
        Set ^||OcuRush.Settled = +$FNumber($ZHorolog - tStart, "", 3)
        If tLeft Set tLeft = ##class(OcuRush.Product.Issues).UnsettledAnalysisCount()
        If tLeft {
            Set tSeconds = $FNumber($ZHorolog - tStart, "", 1)
            Do ##class(OcuRush.Engine.Log).Failure("OcuRush.Engine.Reset:SettleAnalyses", "settle-wait-expired", "The reset waited " _ tSeconds _ " s, its limit, for the product's issue analyses to settle, and " _ tLeft _ " were still queued or running. It went on and deleted the game's analyses without them.", ..Run())
        }
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// Deletes the game's issue analyses and options (step 5, while their issues still say which are the game's; an analysis whose issue was deleted earlier goes too,
/// <method>OcuRush.Product.Issues.DeleteGameAnalyses</method>), then the game's issues (<method>DeleteIssues</method>), with <var>context</var> on every REST call.
ClassMethod ClearIssues(context As %DynamicObject) As %Status [ Private ]
{
    Set tKpis = ..KpiNames()
    Set tSC = ##class(OcuRush.Product.Issues).DeleteGameAnalyses(, tKpis)
    If $$$ISERR(tSC) Return tSC
    Return ..DeleteIssues(context, tKpis)
}

/// Lists every one of the product's issues through the documented data API (<method>OcuRush.Product.Dataset.ListAllRecords</method>: pages of 1000, at most 50, so a longer list fails the reset and names the page limit) and deletes each game issue, with <var>context</var> on every REST call. A game issue is one that
/// <method>OcuRush.Product.Issues.IsGameIssue</method> names: its impacted object starts
/// <b>OCR-</b>, or it has none and one of OcuRush's own KPIs (<class>OcuRush.Install.KpiDefinitions</class>, <var>kpis</var> as a <b>$List</b> of their names) raised it.
ClassMethod DeleteIssues(context As %DynamicObject, kpis As %List) As %Status [ Private ]
{
    Set tSC = $ClassMethod(..#DATASET, "ListAllRecords", "issues", .tIssues, context)
    If $$$ISERR(tSC) Return tSC
    Set tIter = tIssues.%GetIterator()
    While tIter.%GetNext(, .tIssue) {
        If '##class(OcuRush.Product.Issues).IsGameIssue(tIssue.impactedObjectId, tIssue.triggerObjectId, kpis) Continue
        Set tSC = $ClassMethod(..#DATASET, "DeleteRecord", "issues", tIssue.uid, context)
        If $$$ISERR(tSC) Return tSC
    }
    Return $$$OK
}

/// The names of the KPIs OcuRush defines (<class>OcuRush.Install.KpiDefinitions</class>), as a <b>$List</b>.
ClassMethod KpiNames() As %List [ Private ]
{
    Set tNames = "", tIter = ##class(OcuRush.Install.KpiDefinitions).List().kpis.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tNames = tNames _ $ListBuild(tEntry.definition.name)
    }
    Return tNames
}

/// Under the world lock: clears the store and sets the game row to day 0 of the active season, <b>ready</b> (step 6). For a new game
/// (<var>newGame</var> 1) in live weather mode, the kept forecast that is under an hour old (<method>OcuRush.Engine.Weather.Reusable</method>, read before the store is
/// cleared, when it holds only the ending run's rows) is copied into the new run as its own day-0 forecast
/// (<method>OcuRush.Store.WeatherCall.Carry</method>), so the new game makes no request for it (DW-135). A copy that fails does not stop the
/// new game: <method>NewGame</method> then arms its own fetch.
ClassMethod Finish(newGame As %Boolean = 0) As %Status [ Private ]
{
    Set tSC = ##class(OcuRush.Season.Active).Copy(.tSeason)
    If $$$ISERR(tSC) Return tSC
    If $$$ISERR(##class(OcuRush.Engine.WorldLock).Take()) {
        Return $$$ERROR($$$GeneralError, "The world lock was not taken within " _ ##class(OcuRush.Engine.WorldLock).#SECONDS _ " seconds, so the reset is not finished.")
    }
    Try {
        Set tSeries = $Select(newGame: ##class(OcuRush.Engine.Weather).Reusable(), 1: "")
        $$$ThrowOnError(..ClearStore())
        If $IsObject(tSeries) {
            // The copy is an optimization: when it fails, the new game goes on and arms its own fetch.
            Try {
                Do ##class(OcuRush.Store.WeatherCall).Carry(..Run(), tSeries)
            } Catch exCarry {
            }
        }
        Set tGame = ##class(OcuRush.Store.Game).Current()
        If '$IsObject(tGame) Set tGame = ##class(OcuRush.Store.Game).%New()
        Set tGame.Season = ##class(OcuRush.Season.Active).Id()
        Set tGame.Day = 0
        Set tGame.Date = tSeason.dayZero
        Set tGame.Status = "ready"
        $$$ThrowOnError(tGame.%Save())
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ##class(OcuRush.Engine.WorldLock).Release()
    If $$$ISOK(tSC) {
        Set tPurge = ##class(OcuRush.Engine.Log).Purge(##class(OcuRush.Engine.Config).LogKeptDays())
        If $$$ISERR(tPurge) Do ##class(OcuRush.Engine.Log).Failure("OcuRush.Engine.Reset:Finish", "log-purge-failed", ##class(OcuRush.Engine.Log).StatusText(tPurge))
    }
    Return tSC
}

/// Deletes every row of every persistent, concrete <b>OcuRush.Store.*</b> class except <parameter>GAME</parameter>;
/// of <parameter>CALLLOG</parameter> only the rows that carry a run. It also forgets the count of public call-log rows (<b>^OcuRush.PublicCalls</b>, <method>OcuRush.Engine.Lots.NextInStock</method>).
ClassMethod ClearStore() As %Status [ Private ]
{
    Kill ^OcuRush.PublicCalls
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Name FROM %Dictionary.CompiledClass WHERE Name %STARTSWITH ? ORDER BY Name", ..#STORE)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "Listing the store's classes failed, so the store was not cleared: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    While tRS.%Next() {
        Set tName = tRS.%GetData(1)
        If tName = ..#GAME Continue
        Set tClass = ##class(%Dictionary.CompiledClass).%OpenId(tName)
        If '$IsObject(tClass) || tClass.Abstract || (tClass.ClassType '= "persistent") Continue
        Set tSQL = "DELETE FROM " _ tClass.SqlQualifiedNameQ _ $Select(tName = ..#CALLLOG: " WHERE Run IS NOT NULL", 1: "")
        Set tResult = ##class(%SQL.Statement).%ExecDirect(, tSQL)
        If tResult.%SQLCODE < 0 {
            Return $$$ERROR($$$GeneralError, "Clearing " _ tName _ " failed: SQLCODE " _ tResult.%SQLCODE _ " " _ tResult.%Message)
        }
    }
    Return $$$OK
}

}
