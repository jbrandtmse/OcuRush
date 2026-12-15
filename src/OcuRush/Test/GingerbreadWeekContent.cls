/// Pins the content of Gingerbread Week (Story 11.1c, AD-4, AD-16) as <class>OcuRush.Test.RushWeekContent</class> pins Rush Week's, with no instance state: the four tests it inherits read the
/// season <b>gingerbread-week</b> of four days, whose designed week raises damp air and an expiring lot on Monday, a late truck and an expiring lot on Tuesday and Wednesday, and a late truck and damp
/// air on Thursday; the season's id prefix belongs to it alone among the season folders of the installed <b>content/</b> folder; and its calendar, its weather samples and the order of its
/// scenes are the designed ones, each gated scene before the catch-all of its kind.
Class OcuRush.Test.GingerbreadWeekContent Extends OcuRush.Test.RushWeekContent
{

Parameter SEASON = "gingerbread-week";

Parameter DAYS = 4;

Parameter LEASTMINUTES = 5;

Parameter MOSTMINUTES = 11;

/// The kinds that the designed week raises on game day <var>day</var>, as the recorded weather plays it: damp air and expiry on day 1, supplier and expiry on days 2 and 3, supplier and damp air on day 4.
/// A damp-air scene may also be allowed on days 2 and 3, because live weather can be damp on any day, but the designed week does not raise it there.
ClassMethod WeekKinds(day As %Integer) As %String
{
    Return $Select(day = 1: "expiry,humidity", day <= 3: "expiry,supplier", 1: "humidity,supplier")
}

/// The folders of the installed content folder that hold recorded weather and no season.
Parameter SHARED = "weather";

/// The ids of the season folders of the installed content folder, other than <parameter>SEASON</parameter>: its folders except <parameter>SHARED</parameter>, in name order.
ClassMethod OtherSeasons() As %List
{
    Set tDir = ##class(OcuRush.Engine.Config).Root() _ "content/", tIds = ""
    Set tRS = ##class(%ResultSet).%New("%File:FileSet")
    Do tRS.Execute(tDir, "*", "Name", 1)
    While tRS.Next() {
        If tRS.Get("Type") '= "D" Continue
        Set tPath = tRS.Get("Name")
        If $Extract(tPath, *) = "/" Set tPath = $Extract(tPath, 1, *-1)
        Set tId = $Piece(tPath, "/", *)
        If (tId = ..#SEASON) || (tId = ..#SHARED) Continue
        Set tIds = tIds _ $ListBuild(tId)
    }
    Return tIds
}

/// Row 5: the season's id and prefix are <b>gingerbread-week</b> and <b>GW</b>, its day 0 is the supplied data's (2026-12-11), its slip range is 0 to 2 a day, and its id prefix differs from the prefix of every
/// other season folder of the installed content folder, each loaded by the loader, and there are other seasons to differ from. A clash names the season. The ids cannot clash: the loader
/// requires a season's id to be its folder's name.
Method TestTheIdAndPrefixAreTheSeasonsOwn()
{
    Set tSeason = ..Season()
    If tSeason = "" Return
    Set tOthers = ..OtherSeasons()
    Do $$$AssertTrue($ListLength(tOthers) >= 2, "the content folder holds the other seasons: " _ $ListLength(tOthers))
    Set tOwn = tSeason.id _ "|" _ tSeason.design.idPrefix
    Do $$$AssertEquals(tOwn, "gingerbread-week|GW", "the season's own id and prefix")
    Do $$$AssertEquals(tSeason.dayZero _ "|" _ tSeason.design.slipsPerDayMin _ "|" _ tSeason.design.slipsPerDayMax, "2026-12-11|0|2", "the season's day 0 and its range of slips a day")
    For i = 1:1:$ListLength(tOthers) {
        Set tFolder = $List(tOthers, i)
        Set tSC = ##class(OcuRush.Content.Loader).Load(##class(OcuRush.Engine.Config).Root() _ "content/", tFolder, .tOther, .tFaults)
        Do $$$AssertStatusOK(tSC, "the season " _ tFolder _ " loads")
        If $$$ISERR(tSC) Continue
        Do $$$AssertNotEquals(tOther.design.idPrefix, tSeason.design.idPrefix, "the id prefix differs from that of " _ tFolder)
    }
}

/// Row 4, the season's calendar and its scene list: the four days are Monday 2026-12-14 to Thursday 2026-12-17 and each day's recorded weather is dated that day; the ten scenes are listed in the season's order; and in that order a
/// scene with a condition besides the day (a gated scene) comes before the catch-all of its kind on every day both are allowed, since the first scene that matches is the one that plays (AD-16). A gated scene behind a
/// catch-all is named.
Method TestTheCalendarAndTheSceneOrder()
{
    Set tSeason = ..Season()
    If tSeason = "" Return
    Set tDays = "", tWeather = ""
    For i = 1:1:tSeason.days.Count() {
        Set tDays = tDays _ $Select(tDays = "": "", 1: ",") _ tSeason.days.GetAt(i).date _ " " _ tSeason.days.GetAt(i).label
    }
    For i = 1:1:tSeason.design.weather.Count() {
        Set tWeather = tWeather _ $Select(tWeather = "": "", 1: ",") _ tSeason.design.weather.GetAt(i).date _ " " _ tSeason.design.weather.GetAt(i).sample
    }
    Do $$$AssertEquals(tDays, "2026-12-14 Monday,2026-12-15 Tuesday,2026-12-16 Wednesday,2026-12-17 Thursday", "the days run from Monday, December 14 to Thursday, December 17")
    Do $$$AssertEquals(tWeather, "2026-12-14 nws-2026-12-07,2026-12-15 nws-2026-12-08,2026-12-16 nws-2026-12-08,2026-12-17 nws-2026-12-07", "each day has its recorded weather: damp on Monday and Thursday, dry between")
    Set tWant = "supplier-tuesday,supplier-wednesday-rushed-again,supplier-wednesday,supplier-thursday,expiry-monday,expiry-tuesday,expiry-wednesday,humidity-monday,humidity-thursday-dried,humidity-later"
    Set tIds = ""
    For i = 1:1:tSeason.sceneObjects.Count() {
        Set tIds = tIds _ $Select(tIds = "": "", 1: ",") _ tSeason.sceneObjects.GetAt(i).id
    }
    Do $$$AssertEquals(tIds, tWant, "the season's ten scenes, in the season's order")
    Set tBehind = ""
    For j = 1:1:tSeason.sceneObjects.Count() {
        Set tGated = tSeason.sceneObjects.GetAt(j)
        If ..OnlyDayConditions(tGated) Continue
        For i = 1:1:j - 1 {
            Set tCatchAll = tSeason.sceneObjects.GetAt(i)
            If '..OnlyDayConditions(tCatchAll) || (tCatchAll.trigger.kind '= tGated.trigger.kind) Continue
            For tDay = 1:1:tSeason.days.Count() {
                If ..Allowed(tCatchAll, tDay) && ..Allowed(tGated, tDay) {
                    Set tBehind = tBehind _ " " _ tGated.id _ " (behind " _ tCatchAll.id _ " on day " _ tDay _ ")"
                    Quit
                }
            }
        }
    }
    Do $$$AssertEquals(tBehind, "", "each gated scene comes before the catch-all of its kind")
}

}
