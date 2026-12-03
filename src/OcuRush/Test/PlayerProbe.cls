/// The dispatch class of the test web application that is set up exactly like OcuRush's own
/// (unauthenticated, MatchRoles the player role), so a test can run the gateway's credential read as an
/// unauthenticated request does. Its routes answer as JSON, which never holds the password:
/// GET /credential answers <method>OcuRush.Product.Gateway.CredentialReadProbe</method>, and
/// GET /credential/datamodel answers the same probe called through <class>OcuRush.Product.DataModel</class>, a
/// concern class that extends the gateway, and GET /rest/datamodel the roles around a <b>Rest</b> call made through it.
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
  <Route Url="/credential/datamodel" Method="GET" Call="CredentialViaDataModel"/>
  <Route Url="/rest/datamodel" Method="GET" Call="RestViaDataModel"/>
</Routes>
}

/// GET /credential: the gateway's credential-read probe as JSON.
ClassMethod Credential() As %Status
{
    Set %response.Status = ..#HTTP200OK
    Write ##class(OcuRush.Product.Gateway).CredentialReadProbe().%ToJSON()
    Return $$$OK
}

/// GET /credential/datamodel: the credential-read probe reached through a concern class that extends the gateway.
ClassMethod CredentialViaDataModel() As %Status
{
    Set %response.Status = ..#HTTP200OK
    Write ##class(OcuRush.Product.DataModel).CredentialReadProbe().%ToJSON()
    Return $$$OK
}

/// GET /rest/datamodel: a <b>Rest</b> call to the product's list of objects made through a concern class that
/// extends the gateway, as JSON with <b>ok</b>, <b>status</b> (the status text, "" when OK), <b>rolesBefore</b> and
/// <b>rolesAfter</b>.
ClassMethod RestViaDataModel() As %Status
{
    Set %response.Status = ..#HTTP200OK
    Set tBefore = $ROLES
    Set tSC = ##class(OcuRush.Product.DataModel).Rest("GET", ##class(OcuRush.Product.DataModel).#MODELPATH _ "objects", , .tReply)
    Write {"ok": ($$$ISOK(tSC)), "status": ($Select($$$ISOK(tSC): "", 1: $System.Status.GetOneStatusText(tSC))), "rolesBefore": (tBefore), "rolesAfter": ($ROLES)}.%ToJSON()
    Return $$$OK
}

}
