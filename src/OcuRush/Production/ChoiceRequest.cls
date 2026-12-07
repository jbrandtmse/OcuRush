/// The request <b>OcuRush Entry</b> sends to <b>OcuRush Choice</b> for one claimed decision (AD-3): the run, the game day, the scene,
/// the product's issue of the scene, the letter of the chosen option, the product's <b>selectedOption</b>, and when the decision was
/// chosen (<b>ChosenAt</b>). The run lets <b>OcuRush Choice</b> refuse a request of an earlier game (AD-5); <b>ChosenAt</b> names the
/// decision the request works for, so that a request still queued when its decision was replaced completes nothing.
Class OcuRush.Production.ChoiceRequest Extends Ens.Request
{

/// The run the decision belongs to.
Property Run As %Integer;

/// The game day of the scene.
Property Day As %Integer;

/// The id of the scene, the issue's impacted object.
Property SceneId As %String(MAXLEN = 64);

/// The uid of the product's issue whose workflow is completed.
Property IssueId As %String(MAXLEN = 64);

/// The letter of the chosen option.
Property Letter As %String(MAXLEN = 8);

/// The elapsed-time counter when the decision was chosen (<property>OcuRush.Store.Decision.ChosenAt</property>): the decision this
/// request works for.
Property ChosenAt As %Numeric(SCALE = 6);

Storage Default
{
<Data name="ChoiceRequestDefaultData">
<Subscript>"ChoiceRequest"</Subscript>
<Value name="1">
<Value>Run</Value>
</Value>
<Value name="2">
<Value>Day</Value>
</Value>
<Value name="3">
<Value>SceneId</Value>
</Value>
<Value name="4">
<Value>IssueId</Value>
</Value>
<Value name="5">
<Value>Letter</Value>
</Value>
<Value name="6">
<Value>ChosenAt</Value>
</Value>
</Data>
<DefaultData>ChoiceRequestDefaultData</DefaultData>
<Type>%Storage.Persistent</Type>
}

}
