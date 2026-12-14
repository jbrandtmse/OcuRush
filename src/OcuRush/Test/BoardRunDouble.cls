/// A double of <class>OcuRush.Engine.Board</class> for a test that needs the game to move on while a board is made: its <method>Read</method> is the engine's own, then
/// starts a new game (<method>OcuRush.Engine.Reset.NewGame</method>), so that the run is no longer the one the board was made for when <method>Close</method> comes to keep it.
/// Every other step is the engine's own and runs for real, so a test uses it only on a throwaway stack, and only by calling this class's <method>Close</method>. This class has no tests of its own.
Class OcuRush.Test.BoardRunDouble Extends OcuRush.Engine.Board
{

/// The engine's reads of the KPIs, after which a new game is started. The answers and the status are the engine's.
ClassMethod Read(context As %DynamicObject, Output answers As %DynamicObject) As %Status
{
    Set tSC = ##super(context, .answers)
    Do ##class(OcuRush.Engine.Reset).NewGame()
    Return tSC
}

}
