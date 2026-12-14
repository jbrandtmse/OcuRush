/// A double of <class>OcuRush.Test.PlayThroughGameDouble</class> (its faults, and its one-second wait for a game that stopped early) that counts the weather readings of
/// each game as <class>OcuRush.Test.PlayThroughWeatherDouble</class> does, so that a test sees the readings of a run that ended on a fault. This class has no tests of its own.
Class OcuRush.Test.PlayThroughWeatherFaultDouble Extends OcuRush.Test.PlayThroughGameDouble
{

/// Counts the readings of the game's run, then the game double's wait.
ClassMethod Quiet(record As %DynamicObject) As %String [ Private ]
{
    Do ##class(OcuRush.Test.PlayThroughWeatherDouble).Note(record.run)
    Return ##super(record)
}

}
