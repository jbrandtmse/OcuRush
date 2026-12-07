/// A double of <class>OcuRush.Engine.Advance</class> whose weather step is <class>OcuRush.Test.WeatherProbeDouble</class>, so that a test
/// can show where in the advance the weather call is made. Every other step is the engine's own. This class has no tests of its own.
Class OcuRush.Test.AdvanceWeatherDouble Extends OcuRush.Engine.Advance
{

Parameter WEATHER = "OcuRush.Test.WeatherProbeDouble";

}
