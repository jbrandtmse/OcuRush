/// A double of <class>OcuRush.Engine.PlayThrough</class> that makes the two faults of the day's board happen for real (Story 3.4b, QA), so that a test sees <b>Game</b> return an error and <b>Run</b> end <b>fail</b>
/// with the ruled fault text. The fault is chosen by <method>SetMode</method> (a process-private switch, so it never reaches another process or test) and is one of: <b>no-board</b> (before the check of day 1's
/// board, its kept board is deleted and its scenes are set <b>ready</b> by SQL, so that the state read after the scenes finds no board and makes none), <b>no-result</b> (before the check of the season's last
/// day, the kept result is set to NULL by SQL, as <b>Keep</b> keeps none, so that the state shows no result), <b>no-result-unkept</b> (the same, with the last day's board deleted first, as when the engine has not kept it yet) and <b>no-result-never-kept</b> (the last day's board is deleted and its scenes are set <b>ready</b> by SQL, as <b>no-board</b> does for day 1, so that no state read keeps a board: the double's own "no board" fault) and <b>no-result-vanished</b> (the board the double found is deleted before its UPDATE, so that the UPDATE clears no board: the double's own "cleared 0 boards" fault).
/// The no-result modes first read the state until the store holds the day's board (at most <parameter>OcuRush.Engine.Board.ATTEMPTS</parameter> reads, no sleep), because the board is kept by the state read and
/// another process may still be settling the last decision (DW-171); with no board after those reads the double returns its own fault, and an UPDATE that does not change exactly one board is the double's own fault too, so
/// a missed UPDATE is never taken for a game that passed. With no mode it is the engine's own game. Everything else is the engine's own and runs for real, so a test uses it only on a
/// throwaway stack. This class has no tests of its own.
Class OcuRush.Test.PlayThroughBoardDouble Extends OcuRush.Engine.PlayThrough
{

/// The mode of this process: "" or one of the names in the class description.
ClassMethod Mode() As %String
{
    Return $Get(^||OcuRushPlayThroughBoardMode)
}

/// Sets the mode of this process (<var>mode</var> "" turns it off).
ClassMethod SetMode(mode As %String = "")
{
    If mode = "" {
        Kill ^||OcuRushPlayThroughBoardMode
    } Else {
        Set ^||OcuRushPlayThroughBoardMode = mode
    }
}

/// <b>no-board</b>, <b>no-result</b>, <b>no-result-unkept</b>, <b>no-result-never-kept</b> and <b>no-result-vanished</b>: the store is changed as the mode says, then the engine's own check reads the state. Returns the double's own fault when it could not make the board's fault happen, else the engine's check.
ClassMethod CheckBoard(day As %Integer, record As %DynamicObject) As %String [ Private ]
{
    If (..Mode() = "no-board") && (day = 1) {
        Do ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.Board WHERE Run = ? AND Day = ?", +record.run, day)
        Do ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'ready' WHERE Run = ? AND Day = ?", +record.run, day)
    }
    If $ListFind($ListBuild("no-result", "no-result-unkept", "no-result-never-kept", "no-result-vanished"), ..Mode()) && (day = 3) {
        If ..Mode() = "no-result-never-kept" {
            Do ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.Board WHERE Run = ? AND Day = ?", +record.run, day)
            Do ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'ready' WHERE Run = ? AND Day = ?", +record.run, day)
        }
        If ..Mode() = "no-result-unkept" {
            Do ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.Board WHERE Run = ? AND Day = ?", +record.run, day)
        }
        Set tKept = ##class(OcuRush.Store.Board).Has(+record.run, 3)
        For tRead = 1:1:##class(OcuRush.Engine.Board).#ATTEMPTS {
            Quit:tKept
            Do ##class(OcuRush.Engine.Turn).State(.tReply)
            Set tKept = ##class(OcuRush.Store.Board).Has(+record.run, 3)
        }
        If 'tKept Return "The board double found no board of day 3 to clear."
        If ..Mode() = "no-result-vanished" {
            Do ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.Board WHERE Run = ? AND Day = ?", +record.run, day)
        }
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Board SET Result = NULL WHERE Run = ? AND Day = ?", +record.run, day)
        If tRS.%ROWCOUNT '= 1 Return "The board double cleared " _ +tRS.%ROWCOUNT _ " boards of day 3, not 1."
    }
    Return ##super(day, record)
}

}
