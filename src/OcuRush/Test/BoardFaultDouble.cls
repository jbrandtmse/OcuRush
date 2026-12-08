/// A double of <class>OcuRush.Engine.Board</class> for a test that needs the board's making or keeping to fail, or a reset to begin while a board is made (Story 4.0, QA and review): its <method>Read</method>
/// is the engine's own and then, by the mode <method>CloseWith</method> sets for this process, either returns an error (<b>fail</b>, so the board is not made), marks the game <b>resetting</b>
/// (<b>reset</b>, so that <method>OcuRush.Engine.Board.Close</method> finds a reset under way before it keeps the board) or keeps a board of the run and the game's day itself (<b>keep</b>, so that the
/// keep of <b>Close</b> is refused as a second board of the run and day). Every other step is the engine's own and runs for real, so a test uses it only on a
/// throwaway stack, and only through <method>CloseWith</method>. This class has no tests of its own, and the mode is forgotten when <method>CloseWith</method> returns.
Class OcuRush.Test.BoardFaultDouble Extends OcuRush.Engine.Board
{

/// <method>OcuRush.Engine.Board.Close</method> of this double in the mode <var>mode</var> (<b>fail</b>, <b>reset</b> or <b>keep</b>); returns its status.
ClassMethod CloseWith(mode As %String) As %Status
{
    Set ^||OcuRush.BoardFaultMode = mode
    Set tSC = ..Close()
    Kill ^||OcuRush.BoardFaultMode
    Return tSC
}

/// The engine's reads of the KPIs, then the mode's change. In mode <b>fail</b> the answer is an error (a test double) and <var>answers</var> is ""; in mode <b>keep</b> a board
/// <b>{day}</b> of run <b>context.run</b> and the game's day is kept (<method>OcuRush.Store.Board.Keep</method>, which throws a status when it cannot keep it).
ClassMethod Read(context As %DynamicObject, Output answers As %DynamicObject) As %Status
{
    Set tSC = ##super(context, .answers)
    Set tMode = $Get(^||OcuRush.BoardFaultMode)
    If tMode = "fail" {
        Set answers = ""
        Return $$$ERROR($$$GeneralError, "The reads of the board's figures failed (a test double).")
    }
    If tMode = "reset" {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Game SET Status = 'resetting'")
    }
    If tMode = "keep" {
        Set tDay = ##class(OcuRush.Store.Game).Current().Day
        Do ##class(OcuRush.Store.Board).Keep(context.run, tDay, {"day": (tDay)}, "")
    }
    Return tSC
}

}
