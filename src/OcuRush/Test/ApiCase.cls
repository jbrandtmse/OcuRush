/// The base of the test classes that send real HTTP requests to the game's routes (<class>OcuRush.Api.Game</class>, under
/// <b>/ocurush/api</b>) on an installed instance whose active season is <b>fixture-3day</b>: <method>Request</method> sends a request to
/// the instance's web server with no credentials, as a player's page does, and <method>Post</method> and <method>Get</method> send one
/// to a route of the game and time it. After each test it stops the holder job the test may have started, deletes the probe web
/// application it may have made and puts the production's items back as the list gives them for the active season (a test may have
/// disabled the scene item), then the base class's clean-up. Abstract, with no test of its own, so the test manager does not run it.
Class OcuRush.Test.ApiCase Extends OcuRush.Test.GameCase [ Abstract ]
{

/// The name of the probe web application, set up exactly like <b>/ocurush/api</b>.
Parameter PROBEAPP = "/ocurush-test-probe";

/// The path of the game's routes on the instance's web server.
Parameter API = "/ocurush/api";

/// Stops the holder job a test may have started, deletes the probe application and puts the production's items back as the list gives
/// them for the active season (a test may have disabled the scene item), then the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Set tSC = ##class(OcuRush.Product.Security).DeleteTestApplication(..#PROBEAPP)
    Set tSC = $$$ADDSC(tSC, ##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), .tChanges))
    Return $$$ADDSC(tSC, ##super(testname))
}

/// Sends the request <var>verb</var> <var>location</var> to the instance's web server with no credentials, with the text
/// <var>entity</var> as its JSON body when that is not ""; <var>body</var> returns the parsed JSON answer ("" when it is not JSON)
/// and <var>cookie</var> the answer's <b>Set-Cookie</b> header ("" when it has none). Returns the HTTP status, 0 when no answer came.
Method Request(verb As %String, location As %String, Output body, entity As %String = "", Output cookie As %String) As %Integer
{
    Set body = "", cookie = ""
    Set tRequest = ##class(%Net.HttpRequest).%New()
    Set tRequest.Server = ##class(OcuRush.Product.Gateway).#HOST
    Set tRequest.Port = ##class(OcuRush.Product.Gateway).#PORT
    Set tRequest.Timeout = 30
    If entity '= "" {
        Do tRequest.EntityBody.Write(entity)
        Set tRequest.ContentType = "application/json"
    }
    Set tSC = tRequest.Send(verb, location)
    Do $$$AssertStatusOK(tSC, verb _ " " _ location _ " is answered")
    If $$$ISERR(tSC) Return 0
    Set cookie = tRequest.HttpResponse.GetHeader("SET-COOKIE")
    Try {
        Set body = {}.%FromJSON(tRequest.HttpResponse.Data)
    } Catch ex {
        Set body = ""
    }
    Return tRequest.HttpResponse.StatusCode
}

/// Sends <var>verb</var> <var>path</var> under <b>/ocurush/api</b> with no body and no credentials; <var>body</var> returns the parsed
/// answer and <var>ms</var> the milliseconds the request took (a call timing). Returns the HTTP status. The only clock read of the
/// route tests.
Method Send(verb As %String, path As %String, Output body, Output ms As %Numeric) As %Integer
{
    Set tStart = $ZHorolog
    Set tStatus = ..Request(verb, ..#API _ path, .body)
    Set ms = ($ZHorolog - tStart) * 1000
    Return tStatus
}

/// <b>POST</b> <var>path</var> under <b>/ocurush/api</b>; see <method>Send</method>.
Method Post(path As %String, Output body, Output ms As %Numeric) As %Integer
{
    Return ..Send("POST", path, .body, .ms)
}

/// <b>GET</b> <var>path</var> under <b>/ocurush/api</b>; see <method>Send</method>.
Method Get(path As %String, Output body, Output ms As %Numeric) As %Integer
{
    Return ..Send("GET", path, .body, .ms)
}

/// The game's state as one string: the run, the game row and the number of scene rows.
ClassMethod State() As %String
{
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.Scene")
    Do tRS.%Next()
    Return ##class(OcuRush.Engine.Reset).Run() _ "|" _ $Select($IsObject(tGame): tGame.Season _ "|" _ tGame.Day _ "|" _ tGame.Date _ "|" _ tGame.Status, 1: "none") _ "|" _ tRS.%GetData(1)
}

}
