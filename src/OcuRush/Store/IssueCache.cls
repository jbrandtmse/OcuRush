/// The copy of a product issue's status that the game keeps while the issue must not be read from the product (AD-3): written by
/// <class>OcuRush.Engine.Choice</class> from the one read it makes before it records a decision, kept up to date by
/// <b>OcuRush Choice</b> (<class>OcuRush.Production.ChoiceOperation</class>, with each status it reads while it waits for the product to close
/// the issue) and by the scene process (<class>OcuRush.Production.SceneProcess</class>, which notes <b>closed</b> once its own report closed
/// the issue), read by <class>OcuRush.Engine.State</class> while the decision's product status is not final, and kept up to date by the advance's
/// repair (<class>OcuRush.Engine.Advance</class>), which notes the status it read from the product and <b>closed</b> once its own report
/// closed the issue; the repair no longer decides by this copy. One row per issue. A reset clears the table.
Class OcuRush.Store.IssueCache Extends %Persistent
{

/// The product's issue status <b>closed</b>.
Parameter CLOSED = "closed";

/// The product's issue status <b>workflow action triggered</b>: the workflow was completed and the action status is not reported yet.
Parameter TRIGGERED = "workflow action triggered";

/// The product's issue status <b>workflow action error</b>.
Parameter ACTIONERROR = "workflow action error";

/// The uid of the product's issue.
Property IssueId As %String(MAXLEN = 64) [ Required ];

/// The run the row belongs to.
Property Run As %Integer;

/// The issue's status as the product held it when the row was written.
Property Status As %String(MAXLEN = 64);

/// The name of the issue's raising KPI (its <b>triggerObjectId</b>) when the row was written.
Property Kpi As %String(MAXLEN = 128);

Index IssueIdIdx On IssueId [ Unique ];

/// The <b>Status</b> of the row of the issue <var>issueId</var> in run <var>run</var>, "" when there is no such row (a reset or a new game cleared it, or the run is another). One SQL
/// <b>SELECT</b> with no lock and no transaction. Throws a status when the statement fails.
ClassMethod StatusOf(issueId As %String, run As %Integer) As %String
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Status FROM OcuRush_Store.IssueCache WHERE IssueId = ? AND Run = ?", issueId, run)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the status of the issue " _ issueId _ " in the cache failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    If 'tRS.%Next() Return ""
    Return tRS.%GetData(1)
}

/// Sets <b>Status</b> of the row of the issue <var>issueId</var> in run <var>run</var> to <var>status</var>, in one SQL <b>UPDATE</b> with
/// no transaction around it. Never inserts: an issue with no row in that run (a reset or a new game cleared it) changes nothing. Returns the
/// number of rows changed (0 or 1). Throws a status when the statement fails.
ClassMethod Note(issueId As %String, run As %Integer, status As %String) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.IssueCache SET Status = ? WHERE IssueId = ? AND Run = ?", status, issueId, run)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Noting the status of the issue " _ issueId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    Return +tRS.%ROWCOUNT
}

Storage Default
{
<Data name="IssueCacheDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>IssueId</Value>
</Value>
<Value name="3">
<Value>Run</Value>
</Value>
<Value name="4">
<Value>Status</Value>
</Value>
<Value name="5">
<Value>Kpi</Value>
</Value>
</Data>
<DataLocation>^OcuRush.Store.IssueCacheD</DataLocation>
<DefaultData>IssueCacheDefaultData</DefaultData>
<IdLocation>^OcuRush.Store.IssueCacheD</IdLocation>
<IndexLocation>^OcuRush.Store.IssueCacheI</IndexLocation>
<StreamLocation>^OcuRush.Store.IssueCacheS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
