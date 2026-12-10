/// A double of <class>OcuRush.Test.PlayThroughTreeDouble</class> whose clock is a counter of this process that moves <parameter>STEP</parameter> seconds at each read, so that a test sees the
/// seconds a search counts, and the game on which the time limit ends it, with no dependence on the speed of the host. <method>KillClock</method> puts the counter back to 0. This class has no tests of its own.
Class OcuRush.Test.PlayThroughTreeStepClockDouble Extends OcuRush.Test.PlayThroughTreeDouble
{

/// The seconds that each read of the clock adds.
Parameter STEP = 12;

/// The counter after it moved <parameter>STEP</parameter> seconds.
ClassMethod Tick() As %Numeric [ Private ]
{
    Set ^||OcuRush.Test.Clock = $Get(^||OcuRush.Test.Clock) + ..#STEP
    Return ^||OcuRush.Test.Clock
}

/// Puts the counter of this process back to 0.
ClassMethod KillClock()
{
    Kill ^||OcuRush.Test.Clock
}

}
