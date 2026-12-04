/// <class>OcuRush.Product.Gateway</class> with two more routes on its allowlist, for tests only: <b>POST
/// /api/SC/scdata/v1/{api}</b>, with which a test seeds rows that the game itself never posts, and <b>GET
/// /api/SC/scmodel/v1/{name}</b>, a route the product does not have, for a test that needs the product's 404. Every other
/// route, and every other rule of <method>OcuRush.Product.Gateway.Refusal</method>, is the gateway's own. This class has no
/// tests of its own.
Class OcuRush.Test.GatewayOpenDouble Extends OcuRush.Product.Gateway
{

/// The gateway's routes and the two routes of the class description.
ClassMethod Routes() As %String [ Private ]
{
    Return ##super() _ ",POST /api/SC/scdata/v1/{api},GET /api/SC/scmodel/v1/{name}"
}

}
