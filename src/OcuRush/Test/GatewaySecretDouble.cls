/// <class>OcuRush.Product.Gateway</class> with a stand-in for its credential read and its REST port set to 1, where nothing listens:
/// <method>ServiceCredential</method> returns the fixed user name <parameter>USER</parameter> and password <parameter>PASSWORD</parameter>,
/// reads no credential and adds no role, and <method>Rest</method> fails in transport with an error that names the path it was given. A
/// test that puts the stand-in password in that path sees whether <method>Rest</method> returns the password it signed in with in its
/// error. <parameter>PASSWORD</parameter> is not a credential: no account holds it. This class has no tests of its own.
Class OcuRush.Test.GatewaySecretDouble Extends OcuRush.Product.Gateway
{

/// The user name the stand-in read returns.
Parameter USER = "ocrstandinuser";

/// The password the stand-in read returns.
Parameter PASSWORD = "ocrStandInSecret7f3a9";

Parameter PORT = 1;

/// Returns <parameter>USER</parameter> and <parameter>PASSWORD</parameter>; reads no credential and adds no role.
ClassMethod ServiceCredential(Output user As %String, Output password As %String) As %Status [ Private ]
{
    Set user = ..#USER, password = ..#PASSWORD
    Return $$$OK
}

}
