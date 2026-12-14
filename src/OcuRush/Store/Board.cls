/// The board of a game day and, on the season's last day, the season's result (Story 3.4b): the row that <method>OcuRush.Engine.Board.Close</method> keeps
/// when the first read of the state finds the day settled, one row for each run and game day. <b>View</b> is the board as JSON text,
/// <b>{day, date, figures}</b>, and <b>Result</b> the result as JSON text, <b>{season, lines, figures}</b>, "" before the season's last day. The rows carry their run
/// (AD-5) and a reset clears the table with the rest of the store (<method>OcuRush.Engine.Reset.ClearStore</method>).
Class OcuRush.Store.Board Extends %Persistent
{

/// The run the board belongs to.
Property Run As %Integer [ Required ];

/// The game day of the board.
Property Day As %Integer [ Required ];

/// The board as JSON text.
Property View As %String(MAXLEN = 32000) [ Required ];

/// The result as JSON text, "" before the season's last day.
Property Result As %String(MAXLEN = 32000);

Index RunDayIdx On (Run, Day) [ Unique ];

/// Keeps the board <var>board</var> and the result <var>result</var> (dynamic objects; "" for no result) of day <var>day</var> of run <var>run</var>, by SQL
/// <b>INSERT</b>. Throws a status when the statement fails (a second board of the same run and day included) or does not insert exactly one row.
ClassMethod Keep(run As %Integer, day As %Integer, board As %DynamicObject, result)
{
    Set tView = board.%ToJSON()
    Set tResult = $Select($IsObject(result): result.%ToJSON(), 1: "")
    If ($Length(tView) > 32000) || ($Length(tResult) > 32000) {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "The board of day " _ day _ " is " _ $Length(tView) _ " characters and its result " _ $Length(tResult) _ ", over the 32,000 the store keeps."))
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO OcuRush_Store.Board (Run, Day, ""View"", Result) VALUES (?, ?, ?, ?)", run, day, tView, tResult)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Keeping the board of day " _ day _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    If tRS.%ROWCOUNT '= 1 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Keeping the board of day " _ day _ " changed " _ tRS.%ROWCOUNT _ " rows, not 1."))
    }
}

/// 1 when the store holds the board of day <var>day</var> of run <var>run</var>, else 0. Throws a status when the statement fails.
ClassMethod Has(run As %Integer, day As %Integer) As %Boolean
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.Board WHERE Run = ? AND Day = ?", run, day)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the board of day " _ day _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    Return $Select(tRS.%Next(): +tRS.%GetData(1) > 0, 1: 0)
}

/// The board of day <var>day</var> of run <var>run</var> in <var>board</var> and its result in <var>result</var>, as dynamic objects; "" when the store holds
/// no board for the day, and "" for the result of a day that is not the season's last. Throws a status when the statement fails.
ClassMethod Read(run As %Integer, day As %Integer, Output board, Output result)
{
    Set board = "", result = ""
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ""View"", Result FROM OcuRush_Store.Board WHERE Run = ? AND Day = ?", run, day)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the board of day " _ day _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    If 'tRS.%Next() Return
    Set board = {}.%FromJSON(tRS.%GetData(1))
    Set tResult = tRS.%GetData(2)
    If tResult '= "" Set result = {}.%FromJSON(tResult)
}

Storage Default
{
<Data name="BoardDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Run</Value>
</Value>
<Value name="3">
<Value>Day</Value>
</Value>
<Value name="4">
<Value>View</Value>
</Value>
<Value name="5">
<Value>Result</Value>
</Value>
</Data>
<DataLocation>^OcuRush.Store.BoardD</DataLocation>
<DefaultData>BoardDefaultData</DefaultData>
<IdLocation>^OcuRush.Store.BoardD</IdLocation>
<IndexLocation>^OcuRush.Store.BoardI</IndexLocation>
<StreamLocation>^OcuRush.Store.BoardS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
