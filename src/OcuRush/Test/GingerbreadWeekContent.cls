/// Pins the content of Gingerbread Week (Story 11.1c, AD-4, AD-16) as <class>OcuRush.Test.RushWeekContent</class> pins Rush Week's, with no instance state: the four tests it inherits read the
/// season <b>gingerbread-week</b> of four days, whose designed week raises damp air and an expiring lot on Monday, a late truck and an expiring lot on Tuesday and Wednesday, and a late truck and damp
/// air on Thursday; and the season's id and id prefix belong to it alone among the season folders of the installed <b>content/</b> folder.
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

/// Row 5: the season's day 0 is the supplied data's (2026-12-11), its slip range is 0 to 2 a day, and its id and id prefix differ from the id and the prefix of every other season folder of the installed content folder, each loaded by the loader, and there are other seasons to differ from. A clash names the
/// season.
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
        Do $$$AssertNotEquals(tOther.id, tSeason.id, "the id differs from that of " _ tFolder)
        Do $$$AssertNotEquals(tOther.design.idPrefix, tSeason.design.idPrefix, "the id prefix differs from that of " _ tFolder)
    }
}

}
