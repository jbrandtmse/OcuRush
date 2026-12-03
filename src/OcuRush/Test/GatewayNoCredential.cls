/// <class>OcuRush.Product.Gateway</class> with its credential name set to one that does not exist, so a test
/// can see what the gateway's search and sign-in say when the credential cannot be read, without touching
/// the real credential. This class has no tests of its own.
Class OcuRush.Test.GatewayNoCredential Extends OcuRush.Product.Gateway
{

Parameter CREDENTIAL = "OcuRushNoSuchCredential";

}
