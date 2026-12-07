/// A double of <class>OcuRush.Engine.PlayThrough</class> that makes the two faults of the day's board happen for real (Story 3.4b, QA), so that a test sees <b>Game</b> return an error and <b>Run</b> end <b>fail</b>
/// with the ruled fault text. The fault is chosen by <method>SetMode</method> (a process-private switch, so it never reaches another process or test) and is one of: <b>no-board</b> (before the check of day 1's
/// board, its kept board is deleted and its scenes are set <b>ready</b> by SQL, so that the state read after the scenes finds no board and makes none) and <b>no-result</b> (before the check of the season's last
/// day, the kept result is set to NULL by SQL, as <b>Keep</b> keeps none, so that the state shows no result). With no mode it is the engine's own game. Everything else is the engine's own and runs for real, so a test uses it only on a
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

/// <b>no-board</b> and <b>no-result</b>: the store is changed as the mode says, then the engine's own check reads the state.
ClassMethod CheckBoard(day As %Integer, record As %DynamicObject) As %String [ Private ]
{
    If (..Mode() = "no-board") && (day = 1) {
        Do ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.Board WHERE Run = ? AND Day = ?", +record.run, day)
        Do ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'ready' WHERE Run = ? AND Day = ?", +record.run, day)
    }
    If (..Mode() = "no-result") && (day = 3) {
        Do ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Board SET Result = NULL WHERE Run = ? AND Day = ?", +record.run, day)
    }
    Return ##super(day, record)
}

}
