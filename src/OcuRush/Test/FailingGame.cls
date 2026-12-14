/// The dispatch class of a test web application set up exactly like <b>/ocurush/api</b> whose routes run the real code of
/// <class>OcuRush.Api.Game</class> but whose answer fails: it extends the game's routes and overrides <method>Answer</method> to throw,
/// so the <b>Catch</b> block of each route runs, and adds <b>GET /boom</b>, a route that returns an error status, so that the framework
/// reports a 500 through <method>OcuRush.Api.Game.ReportHttpStatusCode</method>. <class>OcuRush.Test.Routes</class> uses it; this class has no
/// tests of its own.
Class OcuRush.Test.FailingGame Extends OcuRush.Api.Game
{

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
  <Route Url="/seat" Method="POST" Call="Join"/>
  <Route Url="/seat" Method="DELETE" Call="Leave"/>
  <Route Url="/game" Method="POST" Call="NewGame"/>
  <Route Url="/day/advance" Method="POST" Call="AdvanceDay"/>
  <Route Url="/state" Method="GET" Call="State"/>
  <Route Url="/scenes/:sceneId/choice" Method="POST" Call="Choose"/>
  <Route Url="/lots/next/:itemId" Method="GET" Call="NextLot"/>
  <Route Url="/boom" Method="GET" Call="Boom"/>
</Routes>
}

/// Throws, so the route that called it answers from its <b>Catch</b> block.
ClassMethod Answer(status As %Status, reply As %DynamicObject, body As %DynamicObject, okStatus As %String = "") As %Status [ Private ]
{
    Throw ##class(%Exception.General).%New("Answer", 5001, , "The answer failed on purpose.")
}

/// GET /boom: returns an error status, which the framework reports as a 500.
ClassMethod Boom() As %Status
{
    Return $$$ERROR($$$GeneralError, "The boom route failed on purpose.")
}

}
