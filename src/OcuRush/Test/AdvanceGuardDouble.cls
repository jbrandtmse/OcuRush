/// A double of <class>OcuRush.Engine.Advance</class> whose weather step is <class>OcuRush.Test.WeatherGuardDouble</class>, so that a test can make the forecast arm
/// after the day's commit fail. Every other step is the engine's own. This class has no tests of its own.
Class OcuRush.Test.AdvanceGuardDouble Extends OcuRush.Engine.Advance
{

Parameter WEATHER = "OcuRush.Test.WeatherGuardDouble";

}
