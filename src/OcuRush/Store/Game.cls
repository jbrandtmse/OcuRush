/// The game's one row: the season being played (<b>Season</b>, the active season's id), the game day
/// (<b>Day</b>, 0 at a new game), the game date (<b>Date</b>, ISO <b>YYYY-MM-DD</b>) and the <b>Status</b>: <b>resetting</b>
/// from the moment a reset or a new game marks the game until it has finished, <b>ready</b> at day 0, <b>raising</b> from the
/// commit of an advance (phase 1) until its issues are raised (phase 2) and <b>open</b> from then until the next advance.
/// <class>OcuRush.Engine.Reset</class> and <class>OcuRush.Engine.Advance</class> write it; <class>OcuRush.Engine.Clock</class> reads the date. A reset keeps
/// this table when it clears the rest of the store.
Class OcuRush.Store.Game Extends %Persistent
{

/// The id of the season being played.
Property Season As %String(MAXLEN = 64);

/// The game day; 0 at a new game, before the first advance.
Property Day As %Integer;

/// The current game date, ISO <b>YYYY-MM-DD</b>.
Property Date As %String(MAXLEN = 10);

/// <b>resetting</b>, <b>ready</b>, <b>raising</b> or <b>open</b>.
Property Status As %String(MAXLEN = 16);

/// The statement <method>Current</method> reads the game row with: the id of the first row.
Parameter CURRENTSQL = "SELECT TOP 1 ID FROM OcuRush_Store.Game ORDER BY ID";

/// The game row, or "" when there is none. Throws a status when the read fails (<method>Row</method>), so that work that depends on the game
/// stops with an error instead of going on as though there were no game.
ClassMethod Current() As OcuRush.Store.Game
{
    Return ..Row(..#CURRENTSQL)
}

/// The row of this class whose id the SQL <var>sql</var> (a <b>SELECT ID ...</b>) returns first, "" when it returns none. Throws a status that
/// names the <b>SQLCODE</b> when the statement fails, in place of returning "".
ClassMethod Row(sql As %String) As OcuRush.Store.Game
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, sql)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the game row failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    If 'tRS.%Next() Return ""
    Return ..%OpenId(tRS.%GetData(1))
}

Storage Default
{
<Data name="GameDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Season</Value>
</Value>
<Value name="3">
<Value>Day</Value>
</Value>
<Value name="4">
<Value>Date</Value>
</Value>
<Value name="5">
<Value>Status</Value>
</Value>
</Data>
<DataLocation>^OcuRush.Store.GameD</DataLocation>
<DefaultData>GameDefaultData</DefaultData>
<IdLocation>^OcuRush.Store.GameD</IdLocation>
<IndexLocation>^OcuRush.Store.GameI</IndexLocation>
<StreamLocation>^OcuRush.Store.GameS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
