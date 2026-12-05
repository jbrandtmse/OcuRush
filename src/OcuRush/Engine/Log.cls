/// The engine log (AD-5, AD-18, Conventions Output): one row for each refusal the engine decides on stale or reset work and for each failure
/// that a route turns into a 500, so that a refusal or a failure the player only sees as a plain answer can still be found. A row is a
/// <b>refusal</b> (work that was refused and changed nothing) or a <b>failure</b> (an error), has a short kebab-case <b>Code</b>, the
/// <b>Source</b> that decided it (<b>&lt;class&gt;:&lt;method&gt;</b>), the run, the game day and the <b>Subject</b> it concerns (a scene id, event
/// uid, issue id or route) when they are known, and its words in <b>Text</b>. The log is not part of <class>OcuRush.Store</class>, so a
/// reset and a new game keep it; nothing purges it yet. A row holds no player data, no seat token, no password, no credential and no
/// request body. <method>Record</method> cuts every field at its property bound, so a long route or scene id never loses the row.
/// <p><method>Record</method> saves a row at once, or, while a transaction is open (<b>$TLevel</b> above 0), holds it in the process-private
/// global <b>^||OcuRush.Engine.Log</b>, which a rollback does not undo, so that a refusal decided inside a transaction that rolls back is
/// still written; <method>Flush</method> writes what is held once the transaction has ended. Neither method throws, writes to the current
/// device, takes a lock, opens a transaction or calls the product.</p>
Class OcuRush.Engine.Log Extends %Persistent
{

/// The most characters of <b>Text</b> a row keeps.
Parameter TEXTMAX = 4000;

/// The most characters of <b>Kind</b> a row keeps.
Parameter KINDMAX = 16;

/// The most characters of <b>Code</b> a row keeps.
Parameter CODEMAX = 64;

/// The most characters of <b>Source</b> a row keeps.
Parameter SOURCEMAX = 200;

/// The most characters of <b>Subject</b> a row keeps.
Parameter SUBJECTMAX = 200;

/// The kind of a row that records refused work.
Parameter REFUSAL = "refusal";

/// The kind of a row that records an error.
Parameter FAILURE = "failure";

/// When the row was made: UTC, ISO 8601 with milliseconds and a Z. A provenance time, never a game clock.
Property LoggedAt As %String(MAXLEN = 30);

/// <b>refusal</b> or <b>failure</b>.
Property Kind As %String(MAXLEN = 16);

/// What happened, kebab-case, for example <b>stale-run</b> or <b>server-error</b>.
Property Code As %String(MAXLEN = 64);

/// The code that decided it, <b>&lt;class&gt;:&lt;method&gt;</b>.
Property Source As %String(MAXLEN = 200);

/// The run the entry belongs to: the run of the refused work (a plan's, a request's or a decision's) when it has one, else the current
/// run; "" when it is not known.
Property Run As %Integer;

/// The game day the entry belongs to, "" when it is not known.
Property Day As %Integer;

/// The scene id, event uid, issue id or route the entry concerns, "" when none.
Property Subject As %String(MAXLEN = 200);

/// The entry in plain words, at most <parameter>TEXTMAX</parameter> characters, with no <b>ERROR #n:</b> prefix.
Property Text As %String(MAXLEN = 4000);

Index LoggedAtIdx On LoggedAt;

/// Writes the entry, or holds it while a transaction is open (see the class description). <var>kind</var> is <b>refusal</b> or
/// <b>failure</b>, <var>source</var> the <b>&lt;class&gt;:&lt;method&gt;</b> that decided it, <var>code</var> its kebab-case code and
/// <var>text</var> its words (cut at <parameter>TEXTMAX</parameter> characters, every <b>ERROR #n:</b> that starts a line removed). <var>kind</var>,
/// <var>code</var>, <var>source</var> and <var>subject</var> are cut at their property bounds (16, 64, 200 and 200 characters), as
/// <var>text</var> is, so that a long route or scene id never makes the save fail. <var>run</var>,
/// <var>day</var> and <var>subject</var> may be "". The time is stamped now. At <b>$TLevel</b> 0 the entries held are written first
/// (<method>Flush</method>), then this one. Returns the status of the first save that failed, else OK.
ClassMethod Record(kind As %String, source As %String, code As %String, text As %String, run As %Integer = "", day As %Integer = "", subject As %String = "") As %Status
{
    Set tSC = $$$OK
    Try {
        Set tEntry = $ListBuild(##class(OcuRush.Store.CallLog).Stamp(), $Extract(kind, 1, ..#KINDMAX), $Extract(code, 1, ..#CODEMAX), $Extract(source, 1, ..#SOURCEMAX), run, day, $Extract(subject, 1, ..#SUBJECTMAX), $Extract(..Plain(text), 1, ..#TEXTMAX))
        If $TLevel > 0 {
            Set tN = $Increment(^||OcuRush.Engine.Log)
            Set ^||OcuRush.Engine.Log(tN) = tEntry
        } Else {
            Set tSC = ..Flush()
            Set tSaved = ..Save(tEntry)
            If $$$ISOK(tSC) Set tSC = tSaved
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

/// <method>Record</method> of a <b>refusal</b>: work that was refused and changed nothing.
ClassMethod Refusal(source As %String, code As %String, text As %String, run As %Integer = "", day As %Integer = "", subject As %String = "") As %Status
{
    Return ..Record(..#REFUSAL, source, code, text, run, day, subject)
}

/// <method>Record</method> of a <b>failure</b>: an error, with the status text <var>text</var>.
ClassMethod Failure(source As %String, code As %String, text As %String, run As %Integer = "", day As %Integer = "", subject As %String = "") As %Status
{
    Return ..Record(..#FAILURE, source, code, text, run, day, subject)
}

/// Writes the entries <method>Record</method> held, in order, and forgets them. Does nothing while a transaction is open
/// (<b>$TLevel</b> above 0) and when nothing is held. Returns the status of the first save that failed, else OK; the other entries are
/// still written.
ClassMethod Flush() As %Status
{
    Set tSC = $$$OK
    Try {
        If ($TLevel > 0) || ('$Data(^||OcuRush.Engine.Log)) Return $$$OK
        Merge tHeld = ^||OcuRush.Engine.Log
        Kill ^||OcuRush.Engine.Log
        Set tN = ""
        For {
            Set tN = $Order(tHeld(tN), 1, tEntry)
            Quit:tN=""
            Set tSaved = ..Save(tEntry)
            If $$$ISOK(tSC) Set tSC = tSaved
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

/// The text of the status <var>status</var> for an entry: its error text with no <b>ERROR #n:</b> at the start of a line
/// (<method>Plain</method>), "" when it is OK.
ClassMethod StatusText(status As %Status) As %String
{
    If $$$ISOK(status) Return ""
    Return ..Plain($System.Status.GetErrorText(status))
}

/// <var>text</var> without the <b>ERROR #n: </b> that starts it or starts any of its lines (the text of a status of several errors has one
/// line for each, each with its own). Pure.
ClassMethod Plain(text As %String) As %String
{
    Set tText = $Get(text), tOut = ""
    For i = 1:1:$Length(tText, $Char(13, 10)) {
        Set tLine = $Piece(tText, $Char(13, 10), i)
        If ($Extract(tLine, 1, 7) = "ERROR #") && ($Piece(tLine, ": ", 1) ? 1"ERROR #"1.N) Set tLine = $Piece(tLine, ": ", 2, *)
        Set tOut = tOut _ $Select(i = 1: "", 1: $Char(13, 10)) _ tLine
    }
    Return tOut
}

/// Saves one held entry (<method>Record</method>'s list) as a row. Returns the status of the save.
ClassMethod Save(entry As %List) As %Status [ Private ]
{
    Set tRow = ..%New()
    Set tRow.LoggedAt = $List(entry, 1), tRow.Kind = $List(entry, 2), tRow.Code = $List(entry, 3), tRow.Source = $List(entry, 4)
    Set tRow.Run = $List(entry, 5), tRow.Day = $List(entry, 6), tRow.Subject = $List(entry, 7), tRow.Text = $List(entry, 8)
    Return tRow.%Save()
}

Storage Default
{
<Data name="LogDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>LoggedAt</Value>
</Value>
<Value name="3">
<Value>Kind</Value>
</Value>
<Value name="4">
<Value>Code</Value>
</Value>
<Value name="5">
<Value>Source</Value>
</Value>
<Value name="6">
<Value>Run</Value>
</Value>
<Value name="7">
<Value>Day</Value>
</Value>
<Value name="8">
<Value>Subject</Value>
</Value>
<Value name="9">
<Value>Text</Value>
</Value>
</Data>
<DataLocation>^OcuRush.Engine.LogD</DataLocation>
<DefaultData>LogDefaultData</DefaultData>
<IdLocation>^OcuRush.Engine.LogD</IdLocation>
<IndexLocation>^OcuRush.Engine.LogI</IndexLocation>
<StreamLocation>^OcuRush.Engine.LogS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
