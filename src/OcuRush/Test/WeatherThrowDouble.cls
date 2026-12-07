/// A double of <class>OcuRush.Engine.Weather</class> whose <method>Resolve</method> throws, so that <method>OcuRush.Engine.Weather.Check</method> stops with an error after the
/// product's warehouse list was read. It makes no request to the forecast service.
Class OcuRush.Test.WeatherThrowDouble Extends OcuRush.Engine.Weather
{

/// Throws instead of asking the forecast service.
ClassMethod Resolve(pointsUrl As %String, point As %String, seconds As %Integer, agent As %String) As %String [ Language = objectscript ]
{
    $$$ThrowStatus($$$ERROR($$$GeneralError, "the double stopped the check"))
}

}
