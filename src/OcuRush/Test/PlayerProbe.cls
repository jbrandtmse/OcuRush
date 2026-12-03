/// The dispatch class of the test web application that is set up exactly like OcuRush's own
/// (unauthenticated, MatchRoles the player role), so a test can run the gateway's credential read as an
/// unauthenticated request does. Its one route, GET /credential, answers
/// <method>OcuRush.Product.Gateway.CredentialReadProbe</method> as JSON, which never holds the password.
/// This class has no tests of its own.
Class OcuRush.Test.PlayerProbe Extends %CSP.REST
{

/// No CSP session: the route sets no cookie.
Parameter UseSession = 0;

Parameter CONTENTTYPE = "application/json";

Parameter CHARSET = "utf-8";

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
  <Route Url="/credential" Method="GET" Call="Credential"/>
</Routes>
}

/// GET /credential: the gateway's credential-read probe as JSON.
ClassMethod Credential() As %Status
{
    Set %response.Status = ..#HTTP200OK
    Write ##class(OcuRush.Product.Gateway).CredentialReadProbe().%ToJSON()
    Return $$$OK
}

}
