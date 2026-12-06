/// One call to <b>OcuRush Weather</b> (AD-14, AD-5), of one of two kinds. A <b>reading</b> call is one day's call for the weather reading:
/// the advance records it with <method>Arm</method> and waits for its <b>Outcome</b>; the polling job of <b>OcuRush Entry</b>
/// (<class>OcuRush.Production.DecisionAdapter</class>) claims the row with <method>Claim</method> to send it to <b>OcuRush Weather</b>, which
/// ends it with <method>Finish</method>. There is one reading row for each run and day. A <b>forecast</b> call is a fetch of the hourly
/// forecast ahead of the advance: <method>Ahead</method> records it, the adapter sends it the same way, and the item ends it with
/// <method>Keep</method>, which also keeps the fetched <b>Series</b> on the row; at most one forecast row exists for each run and game day
/// (<b>Day</b> is the game day it was armed on). <method>Carry</method> gives a new game a recent series of the run before it as its own day-0 row. <b>Sent</b> is 0 until the row is claimed (<method>Unclaim</method> puts it back).
/// <b>Outcome</b> is "" until the item finishes, then for a reading <b>written</b> (the day's reading is in the product), <b>refused</b> (a
/// stale run or a reset in progress) or <b>failed</b>, and for a forecast <b>kept</b>, <b>failed</b> or <b>refused</b>. <b>Mode</b> is the
/// weather mode the call was made in and <b>Sample</b> the day's recorded sample. A reset clears the table.
/// <method>Unsent</method> and <method>Claim</method> follow <class>OcuRush.Store.Decision</class>'s: the columns and the row shape differ,
/// and one helper for both would change the choice path's statements.
Class OcuRush.Store.WeatherCall Extends %Persistent
{

/// The run the call belongs to.
Property Run As %Integer [ Required ];

/// The game day the call is for.
Property Day As %Integer [ Required ];

/// The game date of the day, ISO.
Property GameDate As %String(MAXLEN = 10);

/// The weather mode the advance asked for, <b>live</b> or <b>recorded</b>.
Property Mode As %String(MAXLEN = 16);

/// The name of the day's recorded sample.
Property Sample As %String(MAXLEN = 64);

/// 1 once the call was claimed for sending, else 0.
Property Sent As %Boolean [ InitialExpression = 0 ];

/// "" until the item finishes the call, then <b>written</b>, <b>refused</b> or <b>failed</b> (a reading) or <b>kept</b>, <b>failed</b> or
/// <b>refused</b> (a forecast).
Property Outcome As %String(MAXLEN = 16);

/// What the call is for: <b>reading</b> (the day's reading) or <b>forecast</b> (a fetch ahead of the advance).
Property Kind As %String(MAXLEN = 16) [ InitialExpression = "reading" ];

/// The forecast call's result as JSON: <b>{source, fetchedAt, fetchMs, coordinates, hours}</b> when kept, <b>{error, fetchMs}</b> when it
/// failed; "" for a reading and while a forecast has no outcome.
Property Series As %String(MAXLEN = 32000);

Index RunDayIdx On (Run, Day, Kind) [ Unique ];

/// Records the call of run <var>run</var> for game day <var>day</var> and returns its id. A day that has a row whose <b>Outcome</b> is not
/// <b>written</b> has that row armed again (<b>Sent</b> 0, <b>Outcome</b> "", and the mode, sample and game date as given); a row whose
/// <b>Outcome</b> is <b>written</b> is left as it is, so a retried day sends no second request. Throws a status when a statement fails.
ClassMethod Arm(run As %Integer, day As %Integer, gameDate As %String, mode As %String, sample As %String) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID FROM OcuRush_Store.WeatherCall WHERE Run = ? AND Day = ? AND Kind = 'reading'", run, day)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the weather call of run " _ run _ " day " _ day _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    If tRS.%Next() {
        Set tId = tRS.%GetData(1)
        Set tUpdate = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.WeatherCall SET Sent = 0, Outcome = NULL, Mode = ?, Sample = ?, GameDate = ? WHERE ID = ? AND (Outcome IS NULL OR Outcome <> 'written')", mode, sample, gameDate, tId)
        If tUpdate.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Arming the weather call " _ tId _ " failed: SQLCODE " _ tUpdate.%SQLCODE _ " " _ tUpdate.%Message))
        Return tId
    }
    Set tCall = ..%New()
    Set tCall.Run = run, tCall.Day = day, tCall.GameDate = gameDate, tCall.Mode = mode, tCall.Sample = sample, tCall.Outcome = ""
    $$$ThrowOnError(tCall.%Save())
    Return tCall.%Id()
}

/// The <b>Outcome</b> of the call <var>id</var>: "" while it has none and when the row is gone. One SQL <b>SELECT</b> with no lock and no
/// transaction. Throws a status when the statement fails.
ClassMethod OutcomeOf(id As %Integer) As %String
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Outcome FROM OcuRush_Store.WeatherCall WHERE ID = ?", id)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the outcome of the weather call " _ id _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    If 'tRS.%Next() Return ""
    Return tRS.%GetData(1)
}

/// The ids of the rows whose <b>Sent</b> is 0, in id order, as a <b>$List</b>, read by one SQL <b>SELECT</b> that takes no lock. Throws a
/// status when the statement fails.
ClassMethod Unsent() As %List
{
    Set tIds = ""
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID FROM OcuRush_Store.WeatherCall WHERE Sent = 0 ORDER BY ID")
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Listing the unsent weather calls failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    While tRS.%Next() {
        Set tIds = tIds _ $ListBuild(tRS.%GetData(1))
    }
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Listing the unsent weather calls failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Return tIds
}

/// Claims the row <var>id</var> for sending, in one SQL <b>UPDATE</b> that sets <b>Sent</b> to 1 where it is 0, with no transaction
/// around it. Returns 0 when no row was updated (the row is gone, or was claimed already); otherwise returns 1 and <var>row</var>
/// holds <b>{id, run, day, gameDate, mode, sample, kind}</b>. Throws a status when the statement fails.
ClassMethod Claim(id As %Integer, Output row As %DynamicObject) As %Boolean
{
    Set row = ""
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.WeatherCall SET Sent = 1 WHERE ID = ? AND Sent = 0", id)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Claiming the weather call " _ id _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    If +tRS.%ROWCOUNT = 0 Return 0
    Set tRead = ##class(%SQL.Statement).%ExecDirect(, "SELECT Run, Day, GameDate, Mode, Sample, Kind FROM OcuRush_Store.WeatherCall WHERE ID = ?", id)
    If tRead.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the weather call " _ id _ " failed: SQLCODE " _ tRead.%SQLCODE _ " " _ tRead.%Message))
    }
    If 'tRead.%Next() Return 0
    Set row = {"id": (+id), "run": (+tRead.%GetData(1)), "day": (+tRead.%GetData(2)), "gameDate": (tRead.%GetData(3)), "mode": (tRead.%GetData(4)), "sample": (tRead.%GetData(5)), "kind": (tRead.%GetData(6))}
    Return 1
}

/// Sets <b>Outcome</b> of the call <var>id</var> to <var>outcome</var> (<b>written</b>, <b>refused</b> or <b>failed</b>), in one SQL
/// <b>UPDATE</b> with no transaction around it. Returns the number of rows changed: 0 when the row is gone. Throws a status when the
/// statement fails.
ClassMethod Finish(id As %Integer, outcome As %String) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.WeatherCall SET Outcome = ? WHERE ID = ?", outcome, id)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Finishing the weather call " _ id _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    Return +tRS.%ROWCOUNT
}

/// Records a <b>forecast</b> call of run <var>run</var> armed on game day <var>day</var>, with <b>Mode</b> <b>live</b>, unless the run already
/// has one for that day. Returns 1 when a row was made, 0 when one was there. Throws a status when a statement fails.
ClassMethod Ahead(run As %Integer, day As %Integer) As %Boolean
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID FROM OcuRush_Store.WeatherCall WHERE Run = ? AND Day = ? AND Kind = 'forecast'", run, day)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the forecast call of run " _ run _ " day " _ day _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    If tRS.%Next() Return 0
    Set tCall = ..%New()
    Set tCall.Run = run, tCall.Day = day, tCall.Mode = "live", tCall.Kind = "forecast", tCall.Outcome = ""
    $$$ThrowOnError(tCall.%Save())
    Return 1
}

/// Gives run <var>run</var> the forecast series <var>series</var> (a dynamic object, as <method>Forecasts</method> parses it) as its own kept forecast: one row with <b>Day</b> 0,
/// <b>Kind</b> <b>forecast</b>, <b>Mode</b> <b>live</b>, <b>Sent</b> 1 (so the adapter sends nothing), <b>Outcome</b> <b>kept</b> and <b>Series</b> the series as it is, unless the run already has a
/// forecast row for day 0. Returns 1 when a row was made, 0 when one was there. Throws a status when a statement fails.
ClassMethod Carry(run As %Integer, series As %DynamicObject) As %Boolean
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID FROM OcuRush_Store.WeatherCall WHERE Run = ? AND Day = 0 AND Kind = 'forecast'", run)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the forecast call of run " _ run _ " day 0 failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    If tRS.%Next() Return 0
    Set tCall = ..%New()
    Set tCall.Run = run, tCall.Day = 0, tCall.Mode = "live", tCall.Kind = "forecast", tCall.Sent = 1, tCall.Outcome = "kept", tCall.Series = series.%ToJSON()
    $$$ThrowOnError(tCall.%Save())
    Return 1
}

/// The series of the newest kept forecast call of any run (the highest id whose <b>Kind</b> is <b>forecast</b> and <b>Outcome</b> <b>kept</b>) as a dynamic object, "" when there is none.
/// One SQL <b>SELECT</b> with no lock and no transaction. Throws a status when the statement fails.
ClassMethod Newest() As %DynamicObject
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT TOP 1 Series FROM OcuRush_Store.WeatherCall WHERE Kind = 'forecast' AND Outcome = 'kept' AND Series IS NOT NULL ORDER BY ID DESC")
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the newest kept forecast failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    If 'tRS.%Next() Return ""
    Set tSeries = tRS.%GetData(1)
    Return $Select(tSeries = "": "", 1: {}.%FromJSON(tSeries))
}

/// Puts the claimed row <var>id</var> back to unsent (<b>Sent</b> 0) when it has no outcome, in one SQL <b>UPDATE</b> with no transaction
/// around it, so that the adapter sends it again. Returns the number of rows changed. Throws a status when the statement fails.
ClassMethod Unclaim(id As %Integer) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.WeatherCall SET Sent = 0 WHERE ID = ? AND (Outcome IS NULL OR Outcome = '')", id)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Putting the weather call " _ id _ " back failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    Return +tRS.%ROWCOUNT
}

/// Ends the forecast call <var>id</var> of run <var>run</var>: sets <b>Outcome</b> to <var>outcome</var> (<b>kept</b>, <b>failed</b> or
/// <b>refused</b>) and <b>Series</b> to <var>series</var> (JSON text), in one SQL <b>UPDATE</b> with no transaction around it. Returns the
/// number of rows changed: 0 when the row is gone (a reset cleared it). Throws a status when the statement fails.
ClassMethod Keep(id As %Integer, run As %Integer, outcome As %String, series As %String) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.WeatherCall SET Outcome = ?, Series = ? WHERE ID = ? AND Run = ?", outcome, series, id, run)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Keeping the forecast call " _ id _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    Return +tRS.%ROWCOUNT
}

/// The forecast calls of run <var>run</var> as a dynamic array of <b>{id, day, outcome, series}</b>, newest first (<b>Day</b> descending,
/// then the id), with <b>series</b> the parsed <b>Series</b> or "" when the row has none. Only the run's rows: a series of another run is never
/// returned. One SQL <b>SELECT</b> with no lock and no transaction. Throws a status when the statement fails.
ClassMethod Forecasts(run As %Integer) As %DynamicArray
{
    Set tRows = []
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID, Day, Outcome, Series FROM OcuRush_Store.WeatherCall WHERE Run = ? AND Kind = 'forecast' ORDER BY Day DESC, ID DESC", run)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Listing the forecast calls of run " _ run _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    While tRS.%Next() {
        Set tSeries = tRS.%GetData(4)
        Do tRows.%Push({"id": (+tRS.%GetData(1)), "day": (+tRS.%GetData(2)), "outcome": (tRS.%GetData(3)), "series": ($Select(tSeries = "": "", 1: {}.%FromJSON(tSeries)))})
    }
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Listing the forecast calls of run " _ run _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Return tRows
}

Storage Default
{
<Data name="WeatherCallDefaultData">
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
<Value>GameDate</Value>
</Value>
<Value name="5">
<Value>Mode</Value>
</Value>
<Value name="6">
<Value>Sample</Value>
</Value>
<Value name="7">
<Value>Sent</Value>
</Value>
<Value name="8">
<Value>Outcome</Value>
</Value>
<Value name="9">
<Value>Kind</Value>
</Value>
<Value name="10">
<Value>Series</Value>
</Value>
</Data>
<DataLocation>^OcuRush.Store.WeatherCallD</DataLocation>
<DefaultData>WeatherCallDefaultData</DefaultData>
<IdLocation>^OcuRush.Store.WeatherCallD</IdLocation>
<IndexLocation>^OcuRush.Store.WeatherCallI</IndexLocation>
<StreamLocation>^OcuRush.Store.WeatherCallS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
