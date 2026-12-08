/// One later effect of a carried-out choice (Story 3.4, U-61): the row <class>OcuRush.Engine.Choice</class> writes in the transaction that marks
/// the decision <b>applied</b>, for each effect of the chosen option that carries <b>after</b> and <b>overnight</b>, and that the advance of the
/// <b>DueDay</b> applies in its phase 1 (<class>OcuRush.Engine.Later</class>). The row is <b>scheduled</b> until then and <b>applied</b> after, with
/// the overnight entry in <b>View</b> (""
/// for a consequence that came to nothing). <b>Errors</b> counts the advances whose work on the row failed; a row whose count reaches the engine's bound
/// (<parameter>OcuRush.Engine.Later.LATERATTEMPTS</parameter>) is <b>failed</b> (Story 4.0), and the next advance goes on without it.
/// Only rows of the current run are applied or counted (AD-5). A row due after the season's last day stays
/// <b>scheduled</b>. A reset clears the table with the rest of the store (<method>OcuRush.Engine.Reset.ClearStore</method>).
Class OcuRush.Store.Consequence Extends %Persistent
{

/// The uid of the scene whose choice caused the consequence, <b>OCR-&lt;run&gt;-D&lt;day&gt;-&lt;kind&gt;-&lt;n&gt;</b>.
Property SceneId As %String(MAXLEN = 50) [ Required ];

/// The later effect's place among the option's later effects, counting from 1.
Property Seq As %Integer [ Required ];

/// The id of the option that was chosen.
Property OptionId As %String(MAXLEN = 64);

/// The kind of the scene that was played.
Property Kind As %String(MAXLEN = 16);

/// The run the consequence belongs to.
Property Run As %Integer;

/// The game day of the decision.
Property Day As %Integer;

/// The game day on which the consequence is applied: <b>Day</b> plus the effect's <b>after</b>.
Property DueDay As %Integer;

/// The effect as JSON text, <b>{verb[, share][, price][, fee], after, overnight}</b>, as the season's option gave it.
Property Effect As %String(MAXLEN = 4000);

/// <b>scheduled</b>, then <b>applied</b>, or <b>failed</b> once <b>Errors</b> reaches the bound the engine counts to
/// (<parameter>OcuRush.Engine.Later.LATERATTEMPTS</parameter>).
Property Status As %String(MAXLEN = 16);

/// The number of advances whose work on this row failed while it was <b>scheduled</b> (<method>CountError</method>).
Property Errors As %Integer [ InitialExpression = 0 ];

/// The overnight entry as JSON text (<method>OcuRush.Engine.Later.Work</method>); "" until the consequence is applied, and "" when it came to nothing.
Property View As %String(MAXLEN = 32000);

Index SceneSeqIdx On (SceneId, Seq) [ Unique ];

/// Schedules the later effect number <var>seq</var> (counting from 1) of the option <var>optionId</var> chosen for the scene <var>sceneId</var> of kind
/// <var>kind</var> on day <var>day</var> of run <var>run</var>, by SQL <b>INSERT</b>: status <b>scheduled</b>, due on <var>day</var> plus the effect's
/// <b>after</b>. <var>effect</var> is the effect as a dynamic object <b>{verb[, share][, price][, fee], after, overnight}</b>. Throws a status when the statement
/// fails or does not insert exactly one row.
ClassMethod Schedule(sceneId As %String, seq As %Integer, run As %Integer, day As %Integer, kind As %String, optionId As %String, effect As %DynamicObject)
{
    Set tText = effect.%ToJSON()
    If $Length(tText) > 4000 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "The later effect " _ seq _ " of the scene " _ sceneId _ " is " _ $Length(tText) _ " characters, over the 4,000 the store keeps."))
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO OcuRush_Store.Consequence (SceneId, Seq, OptionId, Kind, Run, Day, DueDay, Effect, Status, Errors, ""View"") VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'scheduled', 0, '')", sceneId, seq, optionId, kind, run, day, day + effect.after, tText)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Scheduling the later effect " _ seq _ " of the scene " _ sceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    If tRS.%ROWCOUNT '= 1 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Scheduling the later effect " _ seq _ " of the scene " _ sceneId _ " changed " _ tRS.%ROWCOUNT _ " rows, not 1."))
    }
}

/// The <b>scheduled</b> consequences of run <var>run</var> due on day <var>day</var>, as a dynamic array of <b>{id, sceneId, seq, run, day, dueDay, kind,
/// optionId, effect}</b> (<b>effect</b> the dynamic object), in <b>SceneId</b> and <b>Seq</b> order. A row of another run is not listed. Throws a status
/// when the statement fails.
ClassMethod Due(run As %Integer, day As %Integer) As %DynamicArray
{
    Set tList = []
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID, SceneId, Seq, Run, Day, DueDay, Kind, OptionId, Effect FROM OcuRush_Store.Consequence WHERE Run = ? AND DueDay = ? AND Status = 'scheduled' ORDER BY SceneId, Seq", run, day)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Listing the consequences due on day " _ day _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    While tRS.%Next() {
        Do tList.%Push({"id": (tRS.%GetData(1)), "sceneId": (tRS.%GetData(2)), "seq": (+tRS.%GetData(3)), "run": (+tRS.%GetData(4)), "day": (+tRS.%GetData(5)), "dueDay": (+tRS.%GetData(6)), "kind": (tRS.%GetData(7)), "optionId": (tRS.%GetData(8)), "effect": ({}.%FromJSON(tRS.%GetData(9)))})
    }
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Listing the consequences due on day " _ day _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    Return tList
}

/// Marks the consequence <var>id</var> of run <var>run</var> <b>applied</b> and keeps <var>view</var> (the overnight entry as JSON text, "" when it
/// came to nothing) with it, in one SQL <b>UPDATE</b> that holds only while the row is <b>scheduled</b>. An error unless exactly 1 row changed.
ClassMethod MarkApplied(id As %String, run As %Integer, view As %String) As %Status
{
    If $Length(view) > 32000 {
        Return $$$ERROR($$$GeneralError, "The overnight entry of the consequence " _ id _ " is " _ $Length(view) _ " characters, over the 32,000 the store keeps.")
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Consequence SET Status = 'applied', ""View"" = ? WHERE ID = ? AND Run = ? AND Status = 'scheduled'", view, id, run)
    If tRS.%SQLCODE < 0 Return $$$ERROR($$$GeneralError, "The consequence " _ id _ " was not marked applied: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    If tRS.%ROWCOUNT '= 1 Return $$$ERROR($$$GeneralError, "The consequence " _ id _ " was not marked applied: the statement changed " _ tRS.%ROWCOUNT _ " rows, not 1.")
    Return $$$OK
}

/// Counts one error of the work on the consequence <var>id</var> of run <var>run</var>, by SQL, only while the row is <b>scheduled</b> and of the run: it adds 1 to <b>Errors</b>, and when
/// <b>Errors</b> is then <var>max</var> or more it sets <b>Status</b> to <b>failed</b>, in which case <var>failed</var> holds <b>{sceneId, dueDay}</b> of the row and is "" otherwise. A row that
/// is not <b>scheduled</b>, is gone or belongs to another run changes nothing and leaves <var>failed</var> "". Returns an error when a statement fails.
ClassMethod CountError(id As %String, run As %Integer, max As %Integer, Output failed) As %Status
{
    Set failed = ""
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Consequence SET Errors = COALESCE(Errors, 0) + 1 WHERE ID = ? AND Run = ? AND Status = 'scheduled'", id, run)
    If tRS.%SQLCODE < 0 Return $$$ERROR($$$GeneralError, "The error of the consequence " _ id _ " was not counted: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    If +tRS.%ROWCOUNT = 0 Return $$$OK
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Consequence SET Status = 'failed' WHERE ID = ? AND Run = ? AND Status = 'scheduled' AND Errors >= ?", id, run, max)
    If tRS.%SQLCODE < 0 Return $$$ERROR($$$GeneralError, "The consequence " _ id _ " was not marked failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    If +tRS.%ROWCOUNT = 0 Return $$$OK
    Set tRead = ##class(%SQL.Statement).%ExecDirect(, "SELECT SceneId, DueDay FROM OcuRush_Store.Consequence WHERE ID = ?", id)
    If tRead.%SQLCODE < 0 Return $$$ERROR($$$GeneralError, "Reading the consequence " _ id _ " failed: SQLCODE " _ tRead.%SQLCODE _ " " _ tRead.%Message)
    If tRead.%Next() Set failed = {"sceneId": (tRead.%GetData(1)), "dueDay": (+tRead.%GetData(2))}
    Return $$$OK
}

/// The overnight entries of day <var>day</var> of run <var>run</var>: the <b>View</b> of each <b>applied</b> consequence due that day whose view is not "",
/// as a dynamic array of the entries (dynamic objects), in <b>SceneId</b> and <b>Seq</b> order. Throws a status when the statement fails.
ClassMethod Overnight(run As %Integer, day As %Integer) As %DynamicArray
{
    Set tList = []
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ""View"" FROM OcuRush_Store.Consequence WHERE Run = ? AND DueDay = ? AND Status = 'applied' AND LENGTH(""View"") > 0 ORDER BY SceneId, Seq", run, day)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the overnight entries of day " _ day _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    While tRS.%Next() {
        Do tList.%Push({}.%FromJSON(tRS.%GetData(1)))
    }
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the overnight entries of day " _ day _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    Return tList
}

Storage Default
{
<Data name="ConsequenceDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>SceneId</Value>
</Value>
<Value name="3">
<Value>Seq</Value>
</Value>
<Value name="4">
<Value>OptionId</Value>
</Value>
<Value name="5">
<Value>Kind</Value>
</Value>
<Value name="6">
<Value>Run</Value>
</Value>
<Value name="7">
<Value>Day</Value>
</Value>
<Value name="8">
<Value>DueDay</Value>
</Value>
<Value name="9">
<Value>Effect</Value>
</Value>
<Value name="10">
<Value>Status</Value>
</Value>
<Value name="11">
<Value>View</Value>
</Value>
<Value name="12">
<Value>Errors</Value>
</Value>
</Data>
<DataLocation>^OcuRush.Store.ConsequenceD</DataLocation>
<DefaultData>ConsequenceDefaultData</DefaultData>
<IdLocation>^OcuRush.Store.ConsequenceD</IdLocation>
<IndexLocation>^OcuRush.Store.ConsequenceI</IndexLocation>
<StreamLocation>^OcuRush.Store.ConsequenceS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
