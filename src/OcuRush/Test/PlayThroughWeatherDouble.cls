/// A double of <class>OcuRush.Engine.PlayThrough</class> that, at the end of each game and before the next new game removes them, counts the game's weather
/// readings (<method>Note</method>): how many there are, how many are <b>recorded</b>, how many were asked for <b>recorded</b> and how many hold a
/// <b>fallback</b>. <method>Seen</method> returns the counts of this process since <method>Clear</method>. Everything else is the engine's own, so a test uses it only
/// on a throwaway stack; <class>OcuRush.Test.PlayThroughWeatherFaultDouble</class> does the same for the fault doubles. This class has no tests of its own.
Class OcuRush.Test.PlayThroughWeatherDouble Extends OcuRush.Engine.PlayThrough
{

/// Counts the readings of the game's run, then the engine's own wait.
ClassMethod Quiet(record As %DynamicObject) As %String [ Private ]
{
    Do ..Note(record.run)
    Return ##super(record)
}

/// Adds the readings of the run <var>run</var> to the counts.
ClassMethod Note(run As %Integer)
{
    Set tSC = ##class(OcuRush.Product.Dataset).ListRecords("humidityreadings", .tRows, 1000, "", {"run": (run)})
    If $$$ISERR(tSC) || '$IsObject(tRows) Return
    Set tIter = tRows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tPayload = {}.%FromJSON(tRow.payload)
        Set ^||OcuRush.PlayThroughWeather("readings") = $Get(^||OcuRush.PlayThroughWeather("readings")) + 1
        If tRow.mode = "recorded" Set ^||OcuRush.PlayThroughWeather("recorded") = $Get(^||OcuRush.PlayThroughWeather("recorded")) + 1
        If tPayload.requested = "recorded" Set ^||OcuRush.PlayThroughWeather("requested") = $Get(^||OcuRush.PlayThroughWeather("requested")) + 1
        If tPayload.%IsDefined("fallback") Set ^||OcuRush.PlayThroughWeather("fallbacks") = $Get(^||OcuRush.PlayThroughWeather("fallbacks")) + 1
    }
}

/// The counts since <method>Clear</method>, as <b>{readings, recorded, requested, fallbacks}</b>.
ClassMethod Seen() As %DynamicObject
{
    Return {"readings": (+$Get(^||OcuRush.PlayThroughWeather("readings"))), "recorded": (+$Get(^||OcuRush.PlayThroughWeather("recorded"))), "requested": (+$Get(^||OcuRush.PlayThroughWeather("requested"))), "fallbacks": (+$Get(^||OcuRush.PlayThroughWeather("fallbacks")))}
}

/// Forgets the counts.
ClassMethod Clear()
{
    Kill ^||OcuRush.PlayThroughWeather
}

}
