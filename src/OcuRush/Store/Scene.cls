/// One scene of a game day (AD-16): the row the advance writes in phase 1 for each event of the day, with the event's uid
/// as its <b>SceneId</b> (the product's issue names the event as its impacted object, so the scene process finds its scene by
/// that id). <class>OcuRush.Engine.Advance</class> writes it: <b>raising</b> from phase 1, <b>raised</b> with the product's
/// issue once phase 2 found it, <b>ready</b> once the issue reached the workflow, and <b>failed</b> when the product did not raise the
/// issue or did not take it into the workflow in time, or no longer holds it. <class>OcuRush.Engine.Choice</class> sets <b>applied</b>, once the
/// choice made for the scene has been carried out, and <b>failed</b> once carrying it out has returned an error
/// <parameter>OcuRush.Engine.Choice.APPLYATTEMPTS</parameter> times, as counted in <b>ApplyErrors</b> (the scene process
/// calls it). The scene process (<class>OcuRush.Production.SceneProcess</class>) keeps the composed view in <b>View</b>.
/// A reset clears the table.
Class OcuRush.Store.Scene Extends %Persistent
{

/// The event's uid, <b>OCR-&lt;run&gt;-D&lt;day&gt;-&lt;kind&gt;-&lt;n&gt;</b>; one scene per event.
Property SceneId As %String(MAXLEN = 50) [ Required ];

/// The id of the content scene the event became.
Property ContentId As %String(MAXLEN = 64);

/// The event kind.
Property Kind As %String(MAXLEN = 16);

/// The run the scene belongs to.
Property Run As %Integer;

/// The game day.
Property Day As %Integer;

/// The uid of the product's issue for the event; "" until phase 2 found it.
Property IssueId As %String(MAXLEN = 64);

/// <b>raising</b>, <b>raised</b>, <b>ready</b>, <b>applied</b> or <b>failed</b>.
Property Status As %String(MAXLEN = 16);

/// The plain words that say why a scene failed.
Property Message As %String(MAXLEN = 500);

/// The elapsed-time counter (<method>OcuRush.Engine.Advance.Now</method>) when phase 1 wrote the scene, then when phase 2 found the issue.
Property RaisedAt As %Numeric(SCALE = 6);

/// The number of times carrying out the choice made for the scene returned an error, counted by <class>OcuRush.Engine.Choice</class>.
Property ApplyErrors As %Integer [ InitialExpression = 0 ];

/// The composed view of the scene (<method>OcuRush.Engine.Composer.Compose</method>) as JSON text; "" until the scene process wrote it.
Property View As %String(MAXLEN = 32000);

/// The event's facts as JSON text, as the day step wrote them with the scene; the humidity event, which has no event row (the day's reading is the event), is read from here by
/// <class>OcuRush.Engine.Composer</class> and <class>OcuRush.Engine.Choice</class>. A reset clears the table.
Property Facts As %String(MAXLEN = 32000);

Index SceneIdIdx On SceneId [ Unique ];

/// Keeps <var>view</var> (the dynamic object the composer made) as the view of the scene <var>sceneId</var> of run <var>run</var>,
/// in one SQL <b>UPDATE</b> that holds both and holds only while the scene's status is neither <b>applied</b> nor <b>failed</b>. Returns the number
/// of rows updated: 0 when the scene is gone, belongs to another run or is settled. Throws a status when the statement fails or the view is longer than the property holds.
ClassMethod KeepView(sceneId As %String, run As %Integer, view As %DynamicObject) As %Integer
{
    Set tText = view.%ToJSON()
    If $Length(tText) > 32000 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "The view of the scene " _ sceneId _ " is " _ $Length(tText) _ " characters, over the 32,000 the store keeps."))
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET ""View"" = ? WHERE SceneId = ? AND Run = ? AND Status NOT IN ('applied', 'failed')", tText, sceneId, run)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Keeping the view of the scene " _ sceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    Return +tRS.%ROWCOUNT
}

/// The ids of the scenes of day <var>day</var> of run <var>run</var>, in <b>SceneId</b> order, as a dynamic array.
ClassMethod ForDay(run As %Integer, day As %Integer) As %DynamicArray
{
    Set tIds = []
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID FROM OcuRush_Store.Scene WHERE Run = ? AND Day = ? ORDER BY SceneId", run, day)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Listing the scenes of day " _ day _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    While tRS.%Next() {
        Do tIds.%Push(tRS.%GetData(1))
    }
    Return tIds
}

Storage Default
{
<Data name="SceneDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>SceneId</Value>
</Value>
<Value name="3">
<Value>ContentId</Value>
</Value>
<Value name="4">
<Value>Kind</Value>
</Value>
<Value name="5">
<Value>Run</Value>
</Value>
<Value name="6">
<Value>Day</Value>
</Value>
<Value name="7">
<Value>IssueId</Value>
</Value>
<Value name="8">
<Value>Status</Value>
</Value>
<Value name="9">
<Value>Message</Value>
</Value>
<Value name="10">
<Value>RaisedAt</Value>
</Value>
<Value name="11">
<Value>View</Value>
</Value>
<Value name="12">
<Value>ApplyErrors</Value>
</Value>
<Value name="13">
<Value>Facts</Value>
</Value>
</Data>
<DataLocation>^OcuRush.Store.SceneD</DataLocation>
<DefaultData>SceneDefaultData</DefaultData>
<IdLocation>^OcuRush.Store.SceneD</IdLocation>
<IndexLocation>^OcuRush.Store.SceneI</IndexLocation>
<StreamLocation>^OcuRush.Store.SceneS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
