/// OcuRush's install-time settings, kept in <b>^OcuRush.Config</b>: the folder that holds
/// the installed source and content (<b>root</b>), the install profile (<b>profile</b>) and the weather settings
/// (<b>weatherMode</b>, <b>weatherUrl</b>, <b>weatherPoint</b>, set by the installer's weather step, AD-18).
/// Every path the engine builds starts from <method>Root</method>.
Class OcuRush.Engine.Config Extends %RegisteredObject
{

/// The install profiles, in the order they are named in messages.
Parameter PROFILES = "local,demo,test";

/// The weather modes (AD-14): <b>live</b> asks the forecast service, <b>recorded</b> uses the day's recorded sample.
Parameter WEATHERMODES = "live,recorded";

/// The version of this OcuRush release; the health route reports it. The IPM module's version
/// carries the same value.
Parameter VERSION = "0.1.0";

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
