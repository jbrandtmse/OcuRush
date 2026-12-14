/// The one game clock (AD-19): the only "today" in business logic. It is the game date that
/// <class>OcuRush.Store.Game</class> holds, never the real date.
Class OcuRush.Engine.Clock Extends %RegisteredObject
{

/// The current game date, ISO <b>YYYY-MM-DD</b>; "" when there is no game row yet.
ClassMethod Today() As %String
{
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Return $Select($IsObject(tGame): tGame.Date, 1: "")
}

}
