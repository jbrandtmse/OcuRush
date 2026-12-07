/// The one decision of a scene (AD-3): the option the player chose, recorded by <class>OcuRush.Engine.Choice</class> under the world
/// lock as the last write of its transaction. <b>Status</b> is the game's (<b>pending</b>, then <b>applied</b> or <b>failed</b>) and
/// <b>ProductStatus</b> the product's (<b>awaiting</b>, then <b>confirmed</b>, or <b>actionError</b> and <b>repaired</b>): <b>awaiting</b> when the
/// decision is recorded, then changed only by <b>OcuRush Choice</b> and the advance's repair, through <method>MarkProduct</method>. <b>Sent</b>
/// is 0 until the polling job of <b>OcuRush Entry</b> (<class>OcuRush.Production.DecisionAdapter</class>) claims the row with
/// <method>Claim</method> to send it to <b>OcuRush Choice</b>. There is one decision per scene: a new choice of a scene whose decision reads
/// <b>failed</b> replaces that row in place, with every value recorded anew (<b>awaiting</b>, <b>Sent</b> 0, <b>Completing</b> 0 and a new
/// <b>ChosenAt</b> among them). <b>ChosenAt</b> tells <b>OcuRush Choice</b> which decision a request works for: the request carries it
/// (<method>Claim</method>), and <method>StatusOf</method> and <method>MarkCompleting</method> hold only for the decision of that
/// <b>ChosenAt</b>. <b>Completing</b> is 1 while <b>OcuRush Choice</b> completes the workflow for the decision: it is set just before the
/// completion, set back to 0 when the product answers that the task was completed before and the issue is analyzed again, set again just before the
/// completion that follows, and stays 1 until the decision is replaced. Only while it is 1 is a completion with the decision's letter, read against
/// its <b>ChosenAt</b>, the decision's own (<class>OcuRush.Engine.Choice</class>).
/// <b>Repairs</b> counts the advance's tries to repair the decision (<method>CountRepair</method>). A reset clears the table.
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

/// <b>pending</b>, <b>applied</b> or <b>failed</b>; <b>failed</b> is stored only by <b>Carry</b> of <class>OcuRush.Engine.Choice</class>, for a
/// completion that reaches a decision still <b>pending</b> 15 seconds or more after it was recorded.
Property Status As %String(MAXLEN = 16);

/// <b>awaiting</b>, <b>confirmed</b>, <b>actionError</b> or <b>repaired</b>; <b>awaiting</b> when the decision is recorded or replaced, then changed only by
/// <b>OcuRush Choice</b> and the advance's repair (<method>MarkProduct</method>).
Property ProductStatus As %String(MAXLEN = 16);

/// The elapsed-time counter (<method>OcuRush.Engine.Advance.Now</method>) when the decision was recorded.
Property ChosenAt As %Numeric(SCALE = 6);

/// 1 once the decision was claimed for sending, else 0.
Property Sent As %Boolean [ InitialExpression = 0 ];

/// 1 while the decision's own completion may be under way: set by <b>OcuRush Choice</b> (<method>MarkCompleting</method>) before it completes
/// the workflow, and 0 when the decision is recorded or replaced and while the issue is analyzed again before a second completion. A completion that
/// arrives while it is 0 is not the decision's own.
Property Completing As %Boolean [ InitialExpression = 0 ];

/// The number of the advance's tries to repair the decision that did not end <b>repaired</b> (<method>CountRepair</method>).
Property Repairs As %Integer [ InitialExpression = 0 ];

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
/// holds <b>{run, day, sceneId, issueId, letter, chosenAt}</b>, <b>chosenAt</b> a number. The statement waits for a decision whose transaction has not committed and finds
/// no row after a rollback. Throws a status when the statement fails.
ClassMethod Claim(id As %Integer, Output row As %DynamicObject) As %Boolean
{
    Set row = ""
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET Sent = 1 WHERE ID = ? AND Sent = 0", id)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Claiming the decision " _ id _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    If +tRS.%ROWCOUNT = 0 Return 0
    Set tRead = ##class(%SQL.Statement).%ExecDirect(, "SELECT Run, Day, SceneId, IssueId, Letter, ChosenAt FROM OcuRush_Store.Decision WHERE ID = ?", id)
    If tRead.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the decision " _ id _ " failed: SQLCODE " _ tRead.%SQLCODE _ " " _ tRead.%Message))
    }
    If 'tRead.%Next() Return 0
    Set row = {"run": (+tRead.%GetData(1)), "day": (+tRead.%GetData(2)), "sceneId": (tRead.%GetData(3)), "issueId": (tRead.%GetData(4)), "letter": (tRead.%GetData(5)), "chosenAt": (+tRead.%GetData(6))}
    Return 1
}

/// The elapsed-time counter (<b>ChosenAt</b>) of the decision of the scene <var>sceneId</var> in run <var>run</var>, as a number, "" when
/// there is no such row. One SQL <b>SELECT</b> with no lock and no transaction. Throws a status when the statement fails.
ClassMethod ChosenAtOf(sceneId As %String, run As %Integer) As %String
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ChosenAt FROM OcuRush_Store.Decision WHERE SceneId = ? AND Run = ?", sceneId, run)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading when the decision of the scene " _ sceneId _ " was chosen failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    If 'tRS.%Next() Return ""
    Return +tRS.%GetData(1)
}

/// The <b>Status</b> of the decision of the scene <var>sceneId</var> in run <var>run</var> whose <b>ChosenAt</b> is <var>chosenAt</var>
/// (the one the request carries, from <method>Claim</method>), "" when there is no such row or <var>chosenAt</var> is "": the decision was replaced or is gone. One SQL <b>SELECT</b> with no lock
/// and no transaction. Throws a status when the statement fails.
ClassMethod StatusOf(sceneId As %String, run As %Integer, chosenAt As %String) As %String
{
    If chosenAt = "" Return ""
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Status FROM OcuRush_Store.Decision WHERE SceneId = ? AND Run = ? AND ChosenAt = ?", sceneId, run, +chosenAt)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the status of the decision of the scene " _ sceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    If 'tRS.%Next() Return ""
    Return tRS.%GetData(1)
}

/// Changes <b>ProductStatus</b> of the decision of the scene <var>sceneId</var> in run <var>run</var> from <var>from</var> to <var>to</var>,
/// in one SQL <b>UPDATE</b> that holds only while the row still has <var>from</var> and, when <var>chosenAt</var> is not "", only while its
/// <b>ChosenAt</b> is <var>chosenAt</var> (the decision was not replaced), with no transaction around it. Returns the number of rows
/// changed: 0 is not an error (the row is gone, belongs to another run, has another product status already or was replaced). Throws a status
/// when the statement fails.
ClassMethod MarkProduct(sceneId As %String, run As %Integer, from As %String, to As %String, chosenAt As %String = "") As %Integer
{
    Set tSQL = "UPDATE OcuRush_Store.Decision SET ProductStatus = ? WHERE SceneId = ? AND Run = ? AND ProductStatus = ?"
    Set tArgs = 4, tArgs(1) = to, tArgs(2) = sceneId, tArgs(3) = run, tArgs(4) = from
    If chosenAt '= "" Set tSQL = tSQL _ " AND ChosenAt = ?", tArgs = 5, tArgs(5) = +chosenAt
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, tSQL, tArgs...)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Marking the product status of the scene " _ sceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    Return +tRS.%ROWCOUNT
}

/// Sets <b>Completing</b> of the decision of the scene <var>sceneId</var> in run <var>run</var> whose <b>ChosenAt</b> is <var>chosenAt</var> to
/// <var>to</var> (1 by default), in one SQL <b>UPDATE</b> with no lock and no transaction around it. Returns the number of rows changed: 0 when
/// the decision was replaced, is gone or belongs to another run, and for a <var>chosenAt</var> of "". Throws a status when the statement fails.
ClassMethod MarkCompleting(sceneId As %String, run As %Integer, chosenAt As %String, to As %Boolean = 1) As %Integer
{
    If chosenAt = "" Return 0
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET Completing = ? WHERE SceneId = ? AND Run = ? AND ChosenAt = ?", +to, sceneId, run, +chosenAt)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Marking the completion of the scene " _ sceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    Return +tRS.%ROWCOUNT
}

/// Adds 1 to <b>Repairs</b> of the decision of the scene <var>sceneId</var> in run <var>run</var>, in one SQL <b>UPDATE</b> with no
/// transaction around it. Returns the number of rows changed (0 when the row is gone or belongs to another run). Throws a status when the
/// statement fails.
ClassMethod CountRepair(sceneId As %String, run As %Integer) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Decision SET Repairs = COALESCE(Repairs, 0) + 1 WHERE SceneId = ? AND Run = ?", sceneId, run)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Counting the repair of the scene " _ sceneId _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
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
<Value name="12">
<Value>Completing</Value>
</Value>
<Value name="13">
<Value>Repairs</Value>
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
