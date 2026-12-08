/// The failures to make the board of a game day (Story 4.0, AD-5): the row that <method>OcuRush.Engine.Board.Close</method> counts when it could not make and keep the board
/// of a settled day, one row for each run and game day. <b>Failures</b> is the number of reads of the state that tried and failed; at the bound
/// (<parameter>OcuRush.Engine.Board.ATTEMPTS</parameter>) the engine tries no more, and the state shows no board for the day. The rows carry their run and a reset
/// clears the table with the rest of the store (<method>OcuRush.Engine.Reset.ClearStore</method>). It is a table of its own so that a <class>OcuRush.Store.Board</class>
/// row stays a board that was made. The class takes no engine lock.
Class OcuRush.Store.BoardFailure Extends %Persistent
{

/// The run the failures belong to.
Property Run As %Integer [ Required ];

/// The game day whose board could not be made.
Property Day As %Integer [ Required ];

/// The number of failures counted for the run and day.
Property Failures As %Integer [ Required ];

Index RunDayIdx On (Run, Day) [ Unique ];

/// The failures counted for day <var>day</var> of run <var>run</var>, 0 when there are none. Throws a status when the statement fails.
ClassMethod Count(run As %Integer, day As %Integer) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Failures FROM OcuRush_Store.BoardFailure WHERE Run = ? AND Day = ?", run, day)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the board failures of day " _ day _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    Return $Select(tRS.%Next(): +tRS.%GetData(1), 1: 0)
}

/// Counts one more failure for day <var>day</var> of run <var>run</var>, by SQL, and returns the new count: the first failure makes the row with 1.
/// Throws a status when a statement fails or does not change exactly one row.
ClassMethod Add(run As %Integer, day As %Integer) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.BoardFailure SET Failures = Failures + 1 WHERE Run = ? AND Day = ?", run, day)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Counting the board failure of day " _ day _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    If +tRS.%ROWCOUNT = 0 {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO OcuRush_Store.BoardFailure (Run, Day, Failures) VALUES (?, ?, 1)", run, day)
        If tRS.%SQLCODE < 0 {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "Counting the board failure of day " _ day _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        }
    }
    If tRS.%ROWCOUNT '= 1 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Counting the board failure of day " _ day _ " changed " _ tRS.%ROWCOUNT _ " rows, not 1."))
    }
    Return ..Count(run, day)
}

Storage Default
{
<Data name="BoardFailureDefaultData">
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
<Value>Failures</Value>
</Value>
</Data>
<DataLocation>^OcuRush.Store.BoardFailureD</DataLocation>
<DefaultData>BoardFailureDefaultData</DefaultData>
<IdLocation>^OcuRush.Store.BoardFailureD</IdLocation>
<IndexLocation>^OcuRush.Store.BoardFailureI</IndexLocation>
<StreamLocation>^OcuRush.Store.BoardFailureS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
