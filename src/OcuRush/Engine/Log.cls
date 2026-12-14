/// The engine log (AD-5, AD-18, Conventions Output): one row for each refusal the engine decides on stale or reset work, for each failure
/// that a route turns into a 500, for each error of phase 2 of a day, for each scene that moves to <b>failed</b> and for each reset whose wait for the
/// product's issue analyses ran out (<b>settle-wait-expired</b>, <method>OcuRush.Engine.Reset.SettleAnalyses</method>) and for each rebuild of a cube only the dashboard reads
/// that failed (<b>dashboard-cube-not-built</b>, <method>OcuRush.Engine.Reset.BuildDashboardCubes</method>) and for each new stored config value that the engine read as its default
/// (a <b>notice</b> with the code <b>config-default-used</b>, <method>OcuRush.Engine.Config.Whole</method>), so that a refusal or a failure
/// the player only sees as a plain answer, or a setting that has no effect, can still be found. A row is a
/// <b>refusal</b> (work that was refused and changed nothing) or a <b>failure</b> (an error of a route or of a choice, an error of the product or a
/// missing KPI definition in phase 2 of a day, a scene that moved to <b>failed</b>, or a reset's wait for the product's analyses that ran out), has a short kebab-case <b>Code</b>, the
/// <b>Source</b> that decided it (<b>&lt;class&gt;:&lt;method&gt;</b>; a <b>notice</b> is something the engine did on its own, as the start duty does), the run, the game day and the <b>Subject</b> it concerns (a scene id, event
/// uid, event kind, issue id or route) when there is one, and its words in <b>Text</b>. The log is not part of <class>OcuRush.Store</class>, so a
/// reset and a new game keep its rows. <method>Purge</method> removes the rows older than the configured kept days, oldest first (a reset's finish and every production start call it, with
/// <method>OcuRush.Engine.Config.LogKeptDays</method>); the installer's warm-up game removes the rows written while it ran, and the tests their own, through
/// <method>RemoveAfter</method>. <method>Save</method>, the one place a row is written, keeps the log bounded: it writes
/// no row once the log holds <parameter>ROWMAX</parameter> rows, apart from one marker row (code <b>log-full</b>), and writes nothing past it until older rows
/// are removed; <method>Purge</method> removes the marker once the log is below the cap, and <method>Full</method> says whether a marker exists. A row holds no player data, no seat token, no password, no credential and no
/// request body. <method>Record</method> cuts every field at its property bound, so a long route or scene id never loses the row.
/// <p>Before it saves or holds a row, <method>Record</method> redacts <b>Text</b> and <b>Subject</b> by their shape alone
/// (<method>Redact</method>): the writer looks up no credential and calls no class of the product, because a public request reaches it through
/// <method>OcuRush.Engine.Turn.Failed</method> (U-8, U-9, the lead's ruling U-42).</p>
/// <p><method>Record</method> saves a row at once, or, while a transaction is open (<b>$TLevel</b> above 0), holds it in the process-private
/// global <b>^||OcuRush.Engine.Log</b>, which a rollback does not undo, so that a refusal decided inside a transaction that rolls back is
/// still written; <method>Flush</method> writes what is held once the transaction has ended. Neither method throws, writes to the current
/// device, takes a lock, opens a transaction or calls the product.</p>
Class OcuRush.Engine.Log Extends %Persistent
{

/// The most rows the log keeps: at <parameter>ROWMAX</parameter> rows <method>Save</method> writes one marker row in place of the entry, and past it
/// nothing, until rows are removed.
Parameter ROWMAX = 10000;

/// The <b>Source</b> of the marker row of the cap.
Parameter CAPSOURCE = "OcuRush.Engine.Log:Save";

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

/// The kind of a row that records something the engine did on its own, such as a start duty (<class>OcuRush.Engine.Restart</class>).
Parameter NOTICE = "notice";

/// When the row was made: UTC, ISO 8601 with milliseconds and a Z. A provenance time, never a game clock.
Property LoggedAt As %String(MAXLEN = 30);

/// <b>refusal</b>, <b>failure</b> or <b>notice</b>.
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
/// <var>text</var> its words (every <b>ERROR #n:</b> that starts a line removed, <method>Redact</method>ed, then cut at
/// <parameter>TEXTMAX</parameter> characters; <var>subject</var> is <method>Redact</method>ed and cut the same way). <var>kind</var>,
/// <var>code</var>, <var>source</var> and <var>subject</var> are cut at their property bounds (16, 64, 200 and 200 characters), as
/// <var>text</var> is, so that a long route or scene id never makes the save fail. <var>run</var>,
/// <var>day</var> and <var>subject</var> may be "". The time is stamped now. At <b>$TLevel</b> 0 the entries held are written first
/// (<method>Flush</method>), then this one. Returns the status of the first save that failed, else OK.
ClassMethod Record(kind As %String, source As %String, code As %String, text As %String, run As %Integer = "", day As %Integer = "", subject As %String = "") As %Status
{
    Set tSC = $$$OK
    Try {
        Set tEntry = $ListBuild(##class(OcuRush.Store.CallLog).Stamp(), $Extract(kind, 1, ..#KINDMAX), $Extract(code, 1, ..#CODEMAX), $Extract(source, 1, ..#SOURCEMAX), run, day, ..Redact(subject, ..#SUBJECTMAX), ..Redact(..Plain(text), ..#TEXTMAX))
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

/// <method>Record</method> of a <b>notice</b>: what the engine did on its own.
ClassMethod Notice(source As %String, code As %String, text As %String, run As %Integer = "", day As %Integer = "", subject As %String = "") As %Status
{
    Return ..Record(..#NOTICE, source, code, text, run, day, subject)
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

/// <var>text</var> with what looks like a secret taken out, by its shape alone, then cut at <var>max</var> characters (all of it when
/// <var>max</var> is 0 or not given). It reads no credential and calls no class of the product, so a row written for an unauthenticated request
/// holds no more than the caller gave it. In order: a line that starts with an <b>Authorization</b>, <b>Proxy-Authorization</b>, <b>Cookie</b> or
/// <b>Set-Cookie</b> header name and a colon is dropped; the value of an <b>Authorization</b> header anywhere else (mid-line, a JSON member, an
/// <b>authorization=</b> field: the text from the colon or equals sign to the end of its line) becomes <b>(withheld)</b>; the
/// <b>user:password@</b> of a URL (<b>scheme://user:password@host</b>) is removed; the value of a JSON field whose name is <b>password</b>,
/// <b>secret</b>, <b>token</b> or <b>key</b>, or ends in one of them after a non-letter (<b>"password":"x"</b>, <b>"access_token":"x"</b>), is
/// emptied; and the value of a form field of one of those names (<b>password=x</b> or <b>password="x y"</b>, after a non-letter such as
/// <b>?</b>, <b>&amp;</b> or <b>_</b>) is emptied. Names are matched whatever their case. The scheme of a URL is matched from the start of
/// its run of scheme characters only, so a long text is read in linear time. A text that cannot be checked is replaced by
/// <b>(withheld, the text could not be checked)</b>. Pure.
ClassMethod Redact(text As %String, max As %Integer = 0) As %String
{
    Set tText = $Get(text)
    Try {
        If tText '= "" {
            Set tText = ##class(%Regex.Matcher).%New("(?im)^[ \t]*(?:authorization|proxy-authorization|cookie|set-cookie)[ \t]*:[^\r\n]*(?:\r\n|\r|\n|$)", tText).ReplaceAll("")
            Set tText = ##class(%Regex.Matcher).%New("(?i)(authorization[""']?[ \t]*[:=][ \t]*)[^\r\n]*", tText).ReplaceAll("$1(withheld)")
            Set tText = ##class(%Regex.Matcher).%New("(?i)(?<![a-z0-9+.\-])([a-z0-9+.\-]++://)[^\s/@:]*:[^\s/]*@", tText).ReplaceAll("$1")
            Set tText = ##class(%Regex.Matcher).%New("(?i)(""(?:[^""\\]*[^a-z""\\])?(?:password|secret|token|key)""[ \t]*:[ \t]*)(?:""(?:[^""\\]|\\.)*""|[^,}\]\s]+)", tText).ReplaceAll("$1" _ $Char(34, 34))
            Set tText = ##class(%Regex.Matcher).%New("(?i)(?<![a-z])((?:password|secret|token|key)[ \t]*=[ \t]*)(?:""(?:[^""\\]|\\.)*""|'[^']*'|[^&\s""']*)", tText).ReplaceAll("$1")
        }
    } Catch ex {
        Set tText = "(withheld, the text could not be checked)"
    }
    Return $Select(max > 0: $Extract(tText, 1, max), 1: tText)
}

/// Saves one held entry (<method>Record</method>'s list) as a row: the one place a row is written, for <method>Record</method> and
/// <method>Flush</method> alike and for every writer. The log's rows are counted first (<method>Rows</method>, which reads the ids and not the table). Below <parameter>ROWMAX</parameter> the
/// entry is saved. At <parameter>ROWMAX</parameter> one marker row is saved in its place: a <b>failure</b> with the code <b>log-full</b>, the source
/// <parameter>CAPSOURCE</parameter>, the entry's run and day, no subject, and text that names <parameter>ROWMAX</parameter>, the code and source of the
/// entry that was kept out, and that no more rows are written until older ones are removed. Past <parameter>ROWMAX</parameter> nothing is written.
/// A dropped entry returns OK. An error reading the count is returned and nothing is written. Deletes no row. Returns the status of the save.
ClassMethod Save(entry As %List) As %Status [ Private ]
{
    Try {
        Set tRows = ..Rows()
    } Catch ex {
        Return ex.AsStatus()
    }
    If tRows > ..#ROWMAX Return $$$OK
    If tRows = ..#ROWMAX {
        Set entry = $ListBuild($List(entry, 1), ..#FAILURE, "log-full", ..#CAPSOURCE, $List(entry, 5), $List(entry, 6), "", "The log holds " _ ..#ROWMAX _ " rows, so no more rows are written until older ones are removed. The first entry kept out has the code " _ $List(entry, 3) _ " and the source " _ $List(entry, 4) _ ".")
    }
    Set tRow = ..%New()
    Set tRow.LoggedAt = $List(entry, 1), tRow.Kind = $List(entry, 2), tRow.Code = $List(entry, 3), tRow.Source = $List(entry, 4)
    Set tRow.Run = $List(entry, 5), tRow.Day = $List(entry, 6), tRow.Subject = $List(entry, 7), tRow.Text = $List(entry, 8)
    Return tRow.%Save()
}

/// The number of rows the log holds, counted as the span of the ids: the greatest id minus the least plus 1, 0 when the log is empty, read with
/// two <b>$Order</b> steps over the ids of the class's data global (<b>^OcuRush.Engine.LogD</b>, the <b>IdLocation</b> of its storage) in constant time.
/// It reads the global and not the table by SQL, because a public request writes the log under the engine role, which holds no SQL privilege on
/// <b>OcuRush_Engine.Log</b>. It is an upper bound of the count when rows were deleted in the middle, so the cap is reached sooner, never later.
ClassMethod Rows() As %Integer [ Private ]
{
    Set tFirst = $Order(^OcuRush.Engine.LogD(""))
    If tFirst = "" Return 0
    Return $Order(^OcuRush.Engine.LogD(""), -1) - tFirst + 1
}

/// Deletes the rows whose <b>LoggedAt</b> is older than now less <var>keptDays</var> days, in id order from the first id, and stops at the first row that is not older (ids grow with time, so the
/// rows after it are newer). It then deletes every row of the code <b>log-full</b> when <method>Rows</method> is below <parameter>ROWMAX</parameter>, so that rows are written again. The rows are
/// deleted as objects: the engine role holds no SQL <b>DELETE</b> on the table. Returns the first error of a delete, else OK; the delete of the other rows goes on. A log still at the cap keeps its marker.
ClassMethod Purge(keptDays As %Integer) As %Status
{
    Set tSC = $$$OK
    Try {
        Set tNow = $ZTimeStamp
        Set tCutoff = $Translate($ZDateTime(($Piece(tNow, ",", 1) - keptDays) _ "," _ $Piece(tNow, ",", 2), 3, 1, 3), " ", "T") _ "Z"
        Set tId = $Order(^OcuRush.Engine.LogD(""))
        While tId '= "" {
            If '(tCutoff ] $ListGet($Get(^OcuRush.Engine.LogD(tId)), 2)) Quit
            Set tNext = $Order(^OcuRush.Engine.LogD(tId))
            Set tDeleted = ..%DeleteId(tId)
            If $$$ISERR(tDeleted) && $$$ISOK(tSC) Set tSC = tDeleted
            Set tId = tNext
        }
        If ..Rows() < ..#ROWMAX {
            Set tId = $Order(^OcuRush.Engine.LogD(""), -1)
            While tId '= "" {
                Set tPrior = $Order(^OcuRush.Engine.LogD(tId), -1)
                If $ListGet($Get(^OcuRush.Engine.LogD(tId)), 4) = "log-full" {
                    Set tDeleted = ..%DeleteId(tId)
                    If $$$ISERR(tDeleted) && $$$ISOK(tSC) Set tSC = tDeleted
                }
                Set tId = tPrior
            }
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

/// 1 while the log holds a row of the code <b>log-full</b>, that is, while <method>Save</method> has stopped writing rows at the cap; 0 otherwise.
ClassMethod Full() As %Boolean
{
    Set tId = ""
    For {
        Set tId = $Order(^OcuRush.Engine.LogD(tId), -1)
        Quit:tId=""
        If $ListGet($Get(^OcuRush.Engine.LogD(tId)), 4) = "log-full" Return 1
    }
    Return 0
}

/// The greatest id a row has, 0 when the log is empty. A mark for <method>RemoveAfter</method>.
ClassMethod LastId() As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT MAX(ID) FROM OcuRush_Engine.Log")
    Return $Select(tRS.%Next(): +tRS.%GetData(1), 1: 0)
}

/// Deletes every row whose id is above <var>mark</var> (a <method>LastId</method>). The log does not reuse the id of a deleted row, and it counts
/// its rows as the span of its ids (<method>Rows</method>), so the log's id counter goes back to the greatest id the log still holds. Needs SQL
/// <b>DELETE</b> on the table, which the engine role does not hold: the installer and the tests call it. Returns an error with the SQLCODE when
/// the delete failed.
ClassMethod RemoveAfter(mark As %Integer) As %Status
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Engine.Log WHERE ID > ?", +mark)
    If tRS.%SQLCODE < 0 Return $$$ERROR($$$GeneralError, "The engine log rows after id " _ +mark _ " were not removed: SQLCODE " _ tRS.%SQLCODE)
    Set tMax = ..LastId()
    If +$Get(^OcuRush.Engine.LogD) > tMax Set ^OcuRush.Engine.LogD = tMax
    Return $$$OK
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
