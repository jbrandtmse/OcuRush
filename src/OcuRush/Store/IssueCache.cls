/// The copy of a product issue's status that the game keeps while the issue must not be read from the product (AD-3): written by
/// <class>OcuRush.Engine.Choice</class> from the one read it makes before it records a decision, and read by
/// <class>OcuRush.Engine.State</class> while the decision's product status is not final. One row per issue. A reset clears the table.
Class OcuRush.Store.IssueCache Extends %Persistent
{

/// The uid of the product's issue.
Property IssueId As %String(MAXLEN = 64) [ Required ];

/// The run the row belongs to.
Property Run As %Integer;

/// The issue's status as the product held it when the row was written.
Property Status As %String(MAXLEN = 64);

/// The name of the issue's raising KPI (its <b>triggerObjectId</b>) when the row was written.
Property Kpi As %String(MAXLEN = 128);

Index IssueIdIdx On IssueId [ Unique ];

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
