/// The one decision of a scene (AD-3): the option the player chose, recorded by <class>OcuRush.Engine.Choice</class> under the world
/// lock as the last write of its transaction. <b>Status</b> is the game's (<b>pending</b>, then <b>applied</b> or <b>failed</b>) and
/// <b>ProductStatus</b> the product's (<b>awaiting</b>, then <b>confirmed</b>, or <b>actionError</b> and <b>repaired</b>): <b>awaiting</b> when the
/// decision is recorded, then changed only by <b>OcuRush Choice</b> and the advance's repair, through <method>MarkProduct</method>. <b>Sent</b>
/// is 0 until the polling job of <b>OcuRush Entry</b> (<class>OcuRush.Production.DecisionAdapter</class>) claims the row with
/// <method>Claim</method> to send it to <b>OcuRush Choice</b>. There is one decision per scene. A reset clears the table.
Class OcuRush.Store.Decision Extends %Persistent
{

/// The id of the scene the decision belongs to (<class>OcuRush.Store.Scene</class>); one decision per scene.
Property SceneId As %String(MAXLEN = 50) [ Required ];

/// The run the decision belongs to.
Property Run As %Integer;

/// The game day of the scene.
Property Day As %Integer;

/// The id of the chosen option, as the scene's view lists it.
Property OptionId As %String(MAXLEN = 64);

/// The letter of the chosen option, the product's <b>selectedOption</b>.
Property Letter As %String(MAXLEN = 8);

/// The uid of the product's issue of the scene.
Property IssueId As %String(MAXLEN = 64);

/// <b>pending</b>, <b>applied</b> or <b>failed</b>.
Property Status As %String(MAXLEN = 16);

/// <b>awaiting</b>, <b>confirmed</b>, <b>actionError</b> or <b>repaired</b>; <b>awaiting</b> when the decision is recorded, then changed only by
/// <b>OcuRush Choice</b> and the advance's repair (<method>MarkProduct</method>).
Property ProductStatus As %String(MAXLEN = 16);

/// The elapsed-time counter (<method>OcuRush.Engine.Advance.Now</method>) when the decision was recorded.
Property ChosenAt As %Numeric(SCALE = 6);

/// 1 once the decision was claimed for sending, else 0.
Property Sent As %Boolean [ InitialExpression = 0 ];

Index SceneIdIdx On SceneId [ Unique ];

/// The ids of the rows whose <b>Sent</b> is 0, in id order, as a <b>$List</b>, read by one SQL <b>SELECT</b> that takes no lock. Throws a
/// status when the statement fails.
ClassMethod Unsent() As %List
{
    Set tIds = ""
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID FROM OcuRush_Store.Decision WHERE Sent = 0 ORDER BY ID")
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Listing the unsent decisions failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    While tRS.%Next() {
        Set tIds = tIds _ $ListBuild(tRS.%GetData(1))
    }
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Listing the unsent decisions failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Return tIds
}

/// Claims the row <var>id</var> for sending, in one SQL <b>UPDATE</b> that sets <b>Sent</b> to 1 where it is 0, with no transaction
/// around it. Returns 0 when no row was updated (the row is gone, or was claimed already); otherwise returns 1 and <var>row</var>
/// holds <b>{run, day, sceneId, issueId, letter}</b>. The statement waits for a decision whose transaction has not committed and finds
/// no row after a rollback. Throws a status when the statement fails.
ClassMethod Claim(id As %Integer, Output row As %DynamicObject) As %Boolean
{
    Set row = ""
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET Sent = 1 WHERE ID = ? AND Sent = 0", id)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Claiming the decision " _ id _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    If +tRS.%ROWCOUNT = 0 Return 0
    Set tRead = ##class(%SQL.Statement).%ExecDirect(, "SELECT Run, Day, SceneId, IssueId, Letter FROM OcuRush_Store.Decision WHERE ID = ?", id)
    If tRead.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the decision " _ id _ " failed: SQLCODE " _ tRead.%SQLCODE _ " " _ tRead.%Message))
    }
    If 'tRead.%Next() Return 0
    Set row = {"run": (+tRead.%GetData(1)), "day": (+tRead.%GetData(2)), "sceneId": (tRead.%GetData(3)), "issueId": (tRead.%GetData(4)), "letter": (tRead.%GetData(5))}
    Return 1
}

/// Changes <b>ProductStatus</b> of the decision of the scene <var>sceneId</var> in run <var>run</var> from <var>from</var> to <var>to</var>,
/// in one SQL <b>UPDATE</b> that holds only while the row still has <var>from</var>, with no transaction around it. Returns the number of rows
/// changed: 0 is not an error (the row is gone, belongs to another run or has another product status already). Throws a status when the
/// statement fails.
ClassMethod MarkProduct(sceneId As %String, run As %Integer, from As %String, to As %String) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET ProductStatus = ? WHERE SceneId = ? AND Run = ? AND ProductStatus = ?", to, sceneId, run, from)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Marking the product status of the scene " _ sceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    Return +tRS.%ROWCOUNT
}

Storage Default
{
<Data name="DecisionDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>SceneId</Value>
</Value>
<Value name="3">
<Value>Run</Value>
</Value>
<Value name="4">
<Value>Day</Value>
</Value>
<Value name="5">
<Value>OptionId</Value>
</Value>
<Value name="6">
<Value>Letter</Value>
</Value>
<Value name="7">
<Value>IssueId</Value>
</Value>
<Value name="8">
<Value>Status</Value>
</Value>
<Value name="9">
<Value>ProductStatus</Value>
</Value>
<Value name="10">
<Value>ChosenAt</Value>
</Value>
<Value name="11">
<Value>Sent</Value>
</Value>
</Data>
<DataLocation>^OcuRush.Store.DecisionD</DataLocation>
<DefaultData>DecisionDefaultData</DefaultData>
<IdLocation>^OcuRush.Store.DecisionD</IdLocation>
<IndexLocation>^OcuRush.Store.DecisionI</IndexLocation>
<StreamLocation>^OcuRush.Store.DecisionS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
