/// <class>OcuRush.Product.Gateway</class> that can also call the echo route of the test probe application
/// (<method>OcuRush.Test.PlayerProbe.Echo</method>), whose answers carry the request's credentials back in a message: its routes are the
/// gateway's and <b>GET &lt;probe application&gt;/echo/{name}</b>, and it sends any path that starts with a slash. It signs in with the real
/// service credential, so an echo holds the real password; <method>Scrub</method> is the gateway's (<parameter>SCRUB</parameter> 1), so a test
/// sees what a caller of <method>Rest</method> gets, in an error and in the message of a 2xx answer. <class>OcuRush.Test.GatewayProbeRawDouble</class> (no scrub) and
/// <class>OcuRush.Test.GatewayProbeWrongDouble</class> (a password that is not the service user's) change one parameter. This class has no
/// tests of its own.
Class OcuRush.Test.GatewayProbeDouble Extends OcuRush.Product.Gateway
{

/// Any path that starts with a slash; the routes still limit what is sent.
Parameter RESTPREFIX = "/";

/// 1 to scrub as the gateway does; 0 to return the text as it is.
Parameter SCRUB = 1;

/// 1 to sign in with <parameter>WRONGPASSWORD</parameter> in place of the service user's password.
Parameter WRONG = 0;

/// A password that is no account's.
Parameter WRONGPASSWORD = "ocrWrongPassword4d2";

/// The gateway's routes and the echo route of the probe application.
ClassMethod Routes() As %String [ Private ]
{
    Return ##super() _ ",GET " _ ##class(OcuRush.Test.ApiCase).#PROBEAPP _ "/echo/{name}"
}

/// The real credential, with the password swapped for <parameter>WRONGPASSWORD</parameter> when <parameter>WRONG</parameter> is 1.
ClassMethod ServiceCredential(Output user As %String, Output password As %String) As %Status [ Private ]
{
    Set tSC = ##super(.user, .password)
    If ..#WRONG && $$$ISOK(tSC) Set password = ..#WRONGPASSWORD
    Return tSC
}

/// The gateway's scrub, or the text unchanged when <parameter>SCRUB</parameter> is 0.
ClassMethod Scrub(text As %String, password As %String = "", user As %String = "") As %String
{
    If '..#SCRUB Return $Get(text)
    Return ##super(text, password, user)
}

}
