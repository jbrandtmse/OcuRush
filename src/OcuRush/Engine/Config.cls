/// OcuRush's install-time settings, kept in <b>^OcuRush.Config</b>: the folder that holds
/// the installed source and content (<b>root</b>), the install profile (<b>profile</b>) and the weather settings
/// (<b>weatherMode</b>, <b>weatherUrl</b>, <b>weatherPoint</b>, set by the installer's weather step, AD-18).
/// Every path the engine builds starts from <method>Root</method>. The seat's limits (<method>QueueCap</method>,
/// <method>SeatIdleWaiting</method>, <method>SeatIdleAlone</method>, <method>QueueIdle</method>) are stored under
/// <b>queueCap</b>, <b>seatIdleWaitingSeconds</b>, <b>seatIdleSeconds</b> and <b>queueIdleSeconds</b> (AD-10, AD-18). The dashboard's link (<method>DashboardLink</method>) is
/// stored under <b>dashboardLink</b> (AD-18). The instance's web port (<method>WebPort</method>, <b>webPort</b>) and whether the install was made by the IPM package (<method>Package</method>, <b>package</b>) are stored by the install.
Class OcuRush.Engine.Config Extends %RegisteredObject
{

/// The install profiles, in the order they are named in messages.
Parameter PROFILES = "local,demo,test";

/// The weather modes (AD-14): <b>live</b> asks the forecast service, <b>recorded</b> uses the day's recorded sample.
Parameter WEATHERMODES = "live,recorded";

/// The version of this OcuRush release; the health route reports it. The IPM module's version
/// carries the same value.
Parameter VERSION = "0.1.0";

/// The most visitors that may wait in the queue; one more is refused (AD-10).
Parameter QUEUECAP = 20;

/// The seconds without activity after which the seat ends while someone waits in the queue.
Parameter SEATIDLEWAITING = 180;

/// The seconds without activity after which the seat ends when nobody waits.
Parameter SEATIDLEALONE = 1800;

/// The seconds without a request that carries its token after which a place in the queue ends.
Parameter QUEUEIDLE = 120;

/// The value stored under <var>key</var>, or <var>default</var> when there is none.
ClassMethod Get(key As %String, default As %String = "") As %String
{
    Return $Get(^OcuRush.Config(key), default)
}

/// Stores <var>value</var> under <var>key</var>.
ClassMethod Put(key As %String, value As %String)
{
    Set ^OcuRush.Config(key) = value
}

/// The version of this OcuRush release (<parameter>VERSION</parameter>).
ClassMethod Version() As %String
{
    Return ..#VERSION
}

/// The queue's cap: <b>queueCap</b>, <parameter>QUEUECAP</parameter> when none is stored.
ClassMethod QueueCap() As %Integer
{
    Return +..Get("queueCap", ..#QUEUECAP)
}

/// The seconds of idleness that end the seat while someone waits: <b>seatIdleWaitingSeconds</b>, <parameter>SEATIDLEWAITING</parameter> when none is stored.
ClassMethod SeatIdleWaiting() As %Integer
{
    Return +..Get("seatIdleWaitingSeconds", ..#SEATIDLEWAITING)
}

/// The seconds of idleness that end the seat when nobody waits: <b>seatIdleSeconds</b>, <parameter>SEATIDLEALONE</parameter> when none is stored.
ClassMethod SeatIdleAlone() As %Integer
{
    Return +..Get("seatIdleSeconds", ..#SEATIDLEALONE)
}

/// The seconds without a request that end a place in the queue: <b>queueIdleSeconds</b>, <parameter>QUEUEIDLE</parameter> when none is stored.
ClassMethod QueueIdle() As %Integer
{
    Return +..Get("queueIdleSeconds", ..#QUEUEIDLE)
}

/// Stores the seat's four limits for the install profile <var>profile</var>. Every profile stores the defaults today (AD-18).
ClassMethod StoreSeat(profile As %String)
{
    Do ..Put("queueCap", ..#QUEUECAP)
    Do ..Put("seatIdleWaitingSeconds", ..#SEATIDLEWAITING)
    Do ..Put("seatIdleSeconds", ..#SEATIDLEALONE)
    Do ..Put("queueIdleSeconds", ..#QUEUEIDLE)
}

/// Stores the dashboard link for the install profile <var>profile</var> under <b>dashboardLink</b> (AD-18): <var>link</var>, the dashboard's address, which the installer
/// gives (the engine does not read the BI layer), for the <b>local</b> profile, the one that makes the dashboard's viewer, and "" for every other profile.
ClassMethod StoreDashboard(profile As %String, link As %String)
{
    Do ..Put("dashboardLink", $Select(profile = "local": link, 1: ""))
}

/// The stored dashboard link (<method>StoreDashboard</method>): a path on this instance's web port, or "" when the profile has no dashboard
/// link or none is stored.
ClassMethod DashboardLink() As %String
{
    Return ..Get("dashboardLink")
}

/// The port of this instance's web server, which the gateway calls the product on: <b>webPort</b>, <method>OcuRush.Product.Gateway</method>'s <parameter>PORT</parameter> when none is stored.
ClassMethod WebPort() As %Integer
{
    Return +..Get("webPort", ##class(OcuRush.Product.Gateway).#PORT)
}

/// 1 when the install was made by the IPM package (<b>package</b>), 0 when it was not or none is stored.
ClassMethod Package() As %Boolean
{
    Return +..Get("package", 0)
}

/// Stores the instance's web port <var>webPort</var> and <var>package</var> (1 for an install by the IPM package).
ClassMethod StoreInstance(webPort As %Integer, package As %Boolean)
{
    Do ..Put("webPort", +webPort)
    Do ..Put("package", ''package)
}

/// The installed root folder, with its trailing separator; empty before the first install.
ClassMethod Root() As %String
{
    Return ..Get("root")
}

/// The install profile; empty before the first install.
ClassMethod Profile() As %String
{
    Return ..Get("profile")
}

/// Stores the root folder and the profile.
ClassMethod Store(root As %String, profile As %String)
{
    Do ..Put("root", root)
    Do ..Put("profile", profile)
}

/// 1 when an install has rebuilt the product's cubes over the loaded kit and over the rows of the active season
/// loaded on it; 0 before that, and from the moment a season load begins until its cubes are rebuilt.
ClassMethod ProductCubesBuilt() As %Boolean
{
    Return +..Get("productCubesBuilt", 0)
}

/// Records whether the product's cubes are built over the loaded kit (1) or not (0).
ClassMethod SetProductCubesBuilt(built As %Boolean)
{
    Do ..Put("productCubesBuilt", ''built)
}

/// The weather mode, <b>live</b> or <b>recorded</b>; <b>recorded</b> when none is stored.
ClassMethod WeatherMode() As %String
{
    Return ..Get("weatherMode", "recorded")
}

/// The stored hourly-forecast address of the warehouse, or "" when none is stored.
ClassMethod WeatherUrl() As %String
{
    Return ..Get("weatherUrl")
}

/// The stored coordinates the forecast is for, rounded to 4 places and written lat,lon, or "" when none is stored.
ClassMethod WeatherPoint() As %String
{
    Return ..Get("weatherPoint")
}

/// Stores the weather settings: <var>mode</var> (one of <parameter>WEATHERMODES</parameter>), the hourly-forecast address <var>url</var> and
/// the coordinates <var>point</var>. Returns an error, and stores nothing, for another mode.
ClassMethod SetWeather(mode As %String, url As %String = "", point As %String = "") As %Status
{
    If $ListFind($ListFromString(..#WEATHERMODES), mode) = 0 {
        Return $$$ERROR($$$GeneralError, "The weather mode '" _ mode _ "' is not one of: " _ $Replace(..#WEATHERMODES, ",", ", ") _ ".")
    }
    Do ..Put("weatherMode", mode)
    Do ..Put("weatherUrl", url)
    Do ..Put("weatherPoint", point)
    Return $$$OK
}

/// 1 when <var>profile</var> is one of <parameter>PROFILES</parameter>.
ClassMethod IsProfile(profile As %String) As %Boolean
{
    Return $ListFind($ListFromString(..#PROFILES), profile) > 0
}

}
