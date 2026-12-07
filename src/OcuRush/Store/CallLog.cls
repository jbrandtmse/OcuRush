/// One row per request <method>OcuRush.Product.Gateway.Rest</method> sends to the product's REST API:
/// what was asked, what the product answered and how long it took, with the run, day and event the
/// caller named (empty when it named none). The gateway is the only writer. The rows are provenance
/// (AD-8): they show which parts of the game are real product calls.
Class OcuRush.Store.CallLog Extends %Persistent
{

/// The HTTP method, upper case.
Property Method As %String(MAXLEN = 16);

/// The request path, without a host.
Property Path As %String(MAXLEN = 2000);

/// The HTTP status the product answered; 0 when no answer came (the request failed in transport).
Property Status As %Integer;

/// The milliseconds the call took, one decimal.
Property Ms As %Numeric(SCALE = 1);

/// The run the caller named, "" when none.
Property Run As %Integer;

/// The game day the caller named, "" when none.
Property Day As %Integer;

/// The unique id of the event the call belongs to, "" when none.
Property EventUid As %String(MAXLEN = 200);

/// When the row was written: UTC, ISO 8601 with a Z, for example 2026-12-03T10:11:12.123Z. A
/// provenance time, never a game clock.
Property At As %String(MAXLEN = 30);

/// The provenance time of a row now: UTC, ISO 8601 with milliseconds and a Z, for example 2026-12-03T10:11:12.123Z. The one
/// real-clock read of the store's and the engine log's rows, never a game clock.
ClassMethod Stamp() As %String
{
    Return $Translate($ZDateTime($ZTimeStamp, 3, 1, 3), " ", "T") _ "Z"
}

/// Writes one row. <var>run</var>, <var>day</var> and <var>eventUid</var> may be "".
ClassMethod Record(method As %String, path As %String, status As %Integer, ms As %Numeric, run As %Integer = "", day As %Integer = "", eventUid As %String = "") As %Status
{
    Set tRow = ..%New()
    Set tRow.Method = method
    Set tRow.Path = path
    Set tRow.Status = status
    Set tRow.Ms = ms
    Set tRow.Run = run
    Set tRow.Day = day
    Set tRow.EventUid = eventUid
    Set tRow.At = ..Stamp()
    Return tRow.%Save()
}

/// The greatest id a row has, 0 when the log is empty. A mark for <method>RemoveAfter</method>.
ClassMethod LastId() As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT MAX(ID) FROM OcuRush_Store.CallLog")
    Return $Select(tRS.%Next(): +tRS.%GetData(1), 1: 0)
}

/// Deletes every row whose id is above <var>mark</var> (a <method>LastId</method>), the rows that carry no run included. Returns an error
/// with the SQLCODE when the delete failed.
ClassMethod RemoveAfter(mark As %Integer) As %Status
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.CallLog WHERE ID > ?", +mark)
    If tRS.%SQLCODE < 0 Return $$$ERROR($$$GeneralError, "The call log rows after id " _ +mark _ " were not removed: SQLCODE " _ tRS.%SQLCODE)
    Return $$$OK
}

Storage Default
{
<Data name="CallLogDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Method</Value>
</Value>
<Value name="3">
<Value>Path</Value>
</Value>
<Value name="4">
<Value>Status</Value>
</Value>
<Value name="5">
<Value>Ms</Value>
</Value>
<Value name="6">
<Value>Run</Value>
</Value>
<Value name="7">
<Value>Day</Value>
</Value>
<Value name="8">
<Value>EventUid</Value>
</Value>
<Value name="9">
<Value>At</Value>
</Value>
</Data>
<DataLocation>^OcuRush.Store.CallLogD</DataLocation>
<DefaultData>CallLogDefaultData</DefaultData>
<IdLocation>^OcuRush.Store.CallLogD</IdLocation>
<IndexLocation>^OcuRush.Store.CallLogI</IndexLocation>
<StreamLocation>^OcuRush.Store.CallLogS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
