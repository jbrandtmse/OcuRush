/// <class>OcuRush.Test.GatewayProbeDouble</class> that does not scrub, so a test has an error text that holds the real password, an
/// <b>Authorization</b> header and a URL login, as the product might echo them, to record in the engine log. This class has no tests of its own.
Class OcuRush.Test.GatewayProbeRawDouble Extends OcuRush.Test.GatewayProbeDouble
{

Parameter SCRUB = 0;

}
