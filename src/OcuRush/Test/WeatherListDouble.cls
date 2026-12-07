/// A double of <class>OcuRush.Engine.Weather</class> whose locations read names a data API the product does not have, so that
/// <method>OcuRush.Engine.Weather.Warehouse</method> and <method>OcuRush.Engine.Weather.Check</method> find the read failing. It makes no request to the forecast service.
Class OcuRush.Test.WeatherListDouble Extends OcuRush.Engine.Weather
{

/// A data API name the product does not have.
Parameter LOCATIONS = "nosuchrecords";

}
