/// <class>OcuRush.Test.GatewayProbeDouble</class> that signs in as the service user with a password that is not the user's, so the product
/// answers a real failed sign-in. A test sends one such request at most: the product counts failed sign-ins. This class has no tests of its own.
Class OcuRush.Test.GatewayProbeWrongDouble Extends OcuRush.Test.GatewayProbeDouble
{

Parameter WRONG = 1;

}
