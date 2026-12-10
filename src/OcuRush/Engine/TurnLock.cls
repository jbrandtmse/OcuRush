/// The lock of the engine's turn (Conventions, Concurrency): <b>^OcuRush.Lock("turn")</b>, which
/// <method>OcuRush.Engine.Turn.Serve</method> takes for one new game or one advance of a player request, so that these
/// run one at a time, and <method>OcuRush.Engine.Turn.Hold</method> takes for the installer's reload and reset. It differs from <class>OcuRush.Engine.WorldLock</class> in its parameters only. A holder of it may
/// call the product's REST API. The order is always the turn first and the world lock second: no holder of the world
/// lock takes the turn.
Class OcuRush.Engine.TurnLock Extends OcuRush.Engine.WorldLock
{

/// The seconds <method>Take</method> waits for the lock: longer than an advance (2 seconds) and a reset (1 second) take.
Parameter SECONDS = 5;

Parameter NAME = "^OcuRush.Lock(""turn"")";

Parameter LABEL = "engine turn";

}
