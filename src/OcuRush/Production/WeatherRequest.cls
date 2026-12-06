/// The request <b>OcuRush Entry</b> sends to <b>OcuRush Weather</b> for one claimed weather call (AD-14): the call's id
/// (<class>OcuRush.Store.WeatherCall</class>), the run, the game day and date, the weather mode the advance asked for and the day's recorded
/// sample. The run lets <b>OcuRush Weather</b> refuse a request of an earlier game (AD-5).
Class OcuRush.Production.WeatherRequest Extends Ens.Request
{

/// The id of the call's row in <class>OcuRush.Store.WeatherCall</class>, where the item records its outcome.
Property CallId As %Integer;

/// The run the call belongs to.
Property Run As %Integer;

/// The game day of the reading.
Property Day As %Integer;

/// The game date of the day, ISO.
Property GameDate As %String(MAXLEN = 10);

/// The weather mode the advance asked for, <b>live</b> or <b>recorded</b>.
Property Mode As %String(MAXLEN = 16);

/// The name of the day's recorded sample.
Property Sample As %String(MAXLEN = 64);

Storage Default
{
<Data name="WeatherRequestDefaultData">
<Subscript>"WeatherRequest"</Subscript>
<Value name="1">
<Value>CallId</Value>
</Value>
<Value name="2">
<Value>Run</Value>
</Value>
<Value name="3">
<Value>Day</Value>
</Value>
<Value name="4">
<Value>GameDate</Value>
</Value>
<Value name="5">
<Value>Mode</Value>
</Value>
<Value name="6">
<Value>Sample</Value>
</Value>
</Data>
<DefaultData>WeatherRequestDefaultData</DefaultData>
<Type>%Storage.Persistent</Type>
}

}
