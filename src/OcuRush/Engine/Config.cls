/// OcuRush's install-time settings, kept in <b>^OcuRush.Config</b>: the folder that holds
/// the installed source and content (<b>root</b>), the install profile (<b>profile</b>) and the weather settings
/// (<b>weatherMode</b>, <b>weatherUrl</b>, <b>weatherPoint</b>, set by the installer's weather step, AD-18).
/// Every path the engine builds starts from <method>Root</method>. The seat's limits (<method>QueueCap</method>,
/// <method>SeatIdleWaiting</method>, <method>SeatIdleAlone</method>, <method>QueueIdle</method>) are stored under
/// <b>queueCap</b>, <b>seatIdleWaitingSeconds</b>, <b>seatIdleSeconds</b> and <b>queueIdleSeconds</b> (AD-10, AD-18); the idle rule's two numbers
/// (<method>SeatActionIdle</method>, <method>SeatNotice</method>) are <b>seatActionIdleSeconds</b> and <b>seatNoticeSeconds</b>. The engine log's kept days
/// (<method>LogKeptDays</method>, <b>logKeptDays</b>) and the public call-log cap (<method>PublicCallCap</method>, <b>publicCallCap</b>) are stored the same way. The dashboard's link (<method>DashboardLink</method>) is
/// stored under <b>dashboardLink</b> and the teaser link (<method>TeaserLink</method>) under <b>teaserLink</b> (AD-18). The instance's web port (<method>WebPort</method>, <b>webPort</b>) and whether the install was made by the IPM package (<method>Package</method>, <b>package</b>) are stored by the install. A numeric value that is stored out of range, that is not a whole number or that is empty is read as its default, and the engine log gets one row for each new value of that kind (<method>Whole</method>). The idle limits keep a floor that the page's polls can meet: <b>queueIdleSeconds</b> 15 (a queued page reads every 5 seconds), <b>seatIdleWaitingSeconds</b> and <b>seatIdleSeconds</b> 40 (a seated page's heartbeat is sent at most every 30 seconds), each with up to 10 seconds of waiting for the world lock.
Class OcuRush.Engine.Config Extends %RegisteredObject
{

/// The install profiles, in the order they are named in messages.
Parameter PROFILES = "local,demo,test";

/// The weather modes (AD-14): <b>live</b> asks the forecast service, <b>recorded</b> uses the day's recorded sample.
Parameter WEATHERMODES = "live,recorded";

/// The version of this OcuRush release; the health route reports it. The IPM module's version
/// carries the same value.
Parameter VERSION = "1.0.2";

/// The most visitors that may wait in the queue; one more is refused (AD-10).
Parameter QUEUECAP = 20;

/// The seconds without activity after which the seat ends while someone waits in the queue.
Parameter SEATIDLEWAITING = 180;

/// The seconds without activity after which the seat ends when nobody waits.
Parameter SEATIDLEALONE = 1800;

/// The seconds without a request that carries its token after which a place in the queue ends.
Parameter QUEUEIDLE = 120;

/// The seconds without a game action after which, while someone waits, the seat's holder is given a notice (AD-10, DW-180).
Parameter SEATACTIONIDLE = 300;

/// The seconds between the notice and the end of the seat when the holder makes no game action.
Parameter SEATNOTICE = 60;

/// The days the engine log keeps its rows when it is purged.
Parameter LOGKEPTDAYS = 3;

/// The most call-log rows the public <b>lots/next</b> reads may write in one run.
Parameter PUBLICCALLCAP = 1000;

/// The demo profile's days of journal before the instance purges one (AD-18).
Parameter DEMOJOURNALDAYS = 1;

/// The teaser video's address, stored for the demo profile only (AD-18).
Parameter DEMOTEASER = "https://www.youtube.com/watch?v=Ejkxns9Mv6c";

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

/// The stored whole number under <var>key</var>: its value when it is a string of digits from <var>low</var> to <var>high</var>, else <var>default</var>.
/// A key with no stored value reads <var>default</var> and logs nothing. A stored value that is out of range, not a whole number or empty also reads
/// <var>default</var>, and the engine log gets one <b>notice</b> row for it (<method>OcuRush.Engine.Log.Notice</method>: source <b>OcuRush.Engine.Config:Whole</b>,
/// code <b>config-default-used</b>, the key as its subject, and text that names the value given, the range and the default used). The value that was logged is kept in
/// <b>^OcuRush.Config(key, "logged")</b>, so a read of the same value adds no row, a new bad value adds one, and a read in range clears the marker, so the earlier bad value
/// logs again after it. A <b>Kill</b> of the key clears its marker. The row is for the people who run the instance: no route sends it to a player. This method never throws:
/// a row that the log cannot take (a failed save, or a log that is full) leaves the marker unset, so a later read tries again, and the read still answers.
ClassMethod Whole(key As %String, default As %Integer, low As %Integer, high As %Integer) As %Integer [ Private ]
{
    If '($Data(^OcuRush.Config(key)) # 2) Return default
    Set tValue = ^OcuRush.Config(key)
    If tValue ? 1.N {
        If (+tValue >= low) && (+tValue <= high) {
            If $Data(^OcuRush.Config(key, "logged")) Try { Kill ^OcuRush.Config(key, "logged") } Catch ex { }
            Return +tValue
        }
    }
    Try {
        If '($Data(^OcuRush.Config(key, "logged")) # 2) || (^OcuRush.Config(key, "logged") '= tValue) {
            Set tSC = ##class(OcuRush.Engine.Log).Notice("OcuRush.Engine.Config:Whole", "config-default-used", "The stored value " _ $Char(34) _ tValue _ $Char(34) _ " of the setting " _ key _ " is not a whole number from " _ low _ " to " _ high _ ", so the default " _ default _ " is used.", , , key)
            If $$$ISOK(tSC) && '##class(OcuRush.Engine.Log).Full() Set ^OcuRush.Config(key, "logged") = tValue
        }
    } Catch ex {
    }
    Return default
}

/// The queue's cap: <b>queueCap</b>, <parameter>QUEUECAP</parameter> when none is stored.
ClassMethod QueueCap() As %Integer
{
    Return ..Whole("queueCap", ..#QUEUECAP, 1, 100)
}

/// The seconds of idleness that end the seat while someone waits: <b>seatIdleWaitingSeconds</b>, <parameter>SEATIDLEWAITING</parameter> when none is stored.
ClassMethod SeatIdleWaiting() As %Integer
{
    Return ..Whole("seatIdleWaitingSeconds", ..#SEATIDLEWAITING, 40, 3600)
}

/// The seconds of idleness that end the seat when nobody waits: <b>seatIdleSeconds</b>, <parameter>SEATIDLEALONE</parameter> when none is stored.
ClassMethod SeatIdleAlone() As %Integer
{
    Return ..Whole("seatIdleSeconds", ..#SEATIDLEALONE, 40, 86400)
}

/// The seconds without a request that end a place in the queue: <b>queueIdleSeconds</b>, <parameter>QUEUEIDLE</parameter> when none is stored.
ClassMethod QueueIdle() As %Integer
{
    Return ..Whole("queueIdleSeconds", ..#QUEUEIDLE, 15, 3600)
}

/// The seconds without a game action after which a seated holder, with someone waiting, gets the idle notice: <b>seatActionIdleSeconds</b>, <parameter>SEATACTIONIDLE</parameter> when none is stored.
ClassMethod SeatActionIdle() As %Integer
{
    Return ..Whole("seatActionIdleSeconds", ..#SEATACTIONIDLE, 1, 3600)
}

/// The seconds from the idle notice to the end of the seat: <b>seatNoticeSeconds</b>, <parameter>SEATNOTICE</parameter> when none is stored.
ClassMethod SeatNotice() As %Integer
{
    Return ..Whole("seatNoticeSeconds", ..#SEATNOTICE, 1, 600)
}

/// The days the engine log keeps its rows: <b>logKeptDays</b>, <parameter>LOGKEPTDAYS</parameter> when none is stored.
ClassMethod LogKeptDays() As %Integer
{
    Return ..Whole("logKeptDays", ..#LOGKEPTDAYS, 1, 30)
}

/// The cap of public call-log rows in one run: <b>publicCallCap</b>, <parameter>PUBLICCALLCAP</parameter> when none is stored.
ClassMethod PublicCallCap() As %Integer
{
    Return ..Whole("publicCallCap", ..#PUBLICCALLCAP, 1, 100000)
}

/// The demo profile's journal days (<parameter>DEMOJOURNALDAYS</parameter>).
ClassMethod DemoJournalDays() As %Integer
{
    Return ..#DEMOJOURNALDAYS
}

/// Stores the seat's limits, the idle rule's numbers, the log's kept days and the public call cap for the install profile <var>profile</var>, and the teaser link
/// (<b>teaserLink</b>: the demo profile's, "" for every other profile). Every profile stores the same defaults for the numbers (AD-18).
ClassMethod StoreSeat(profile As %String)
{
    Do ..Put("queueCap", ..#QUEUECAP)
    Do ..Put("seatIdleWaitingSeconds", ..#SEATIDLEWAITING)
    Do ..Put("seatIdleSeconds", ..#SEATIDLEALONE)
    Do ..Put("queueIdleSeconds", ..#QUEUEIDLE)
    Do ..Put("seatActionIdleSeconds", ..#SEATACTIONIDLE)
    Do ..Put("seatNoticeSeconds", ..#SEATNOTICE)
    Do ..Put("logKeptDays", ..#LOGKEPTDAYS)
    Do ..Put("publicCallCap", ..#PUBLICCALLCAP)
    Do ..Put("teaserLink", $Select(profile = "demo": ..#DEMOTEASER, 1: ""))
}

/// The stored teaser link (<b>teaserLink</b>), or "" when the profile has none.
ClassMethod TeaserLink() As %String
{
    Return ..Get("teaserLink")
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
    Return ..Whole("webPort", ##class(OcuRush.Product.Gateway).#PORT, 1, 65535)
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
