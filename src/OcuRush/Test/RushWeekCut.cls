/// Pins that Rush Week can be cut to three days by a content edit alone (Story 6.2, AD-4): a scratch copy of the installed <b>rush-week</b> folder with days 4 and 5 cut
/// (<method>Cut</method>) loads with no fault, reloads through <method>OcuRush.Install.Installer.ReloadSeason</method> on an installed instance and passes its play-through for three days
/// with no unreachable scene. The class makes the cut season active, so it runs alone, on a throwaway stack that starts with the fixture, and it puts the fixture back after each test and after
/// the last, whatever the test found.
Class OcuRush.Test.RushWeekCut Extends OcuRush.Test.GameCase
{

/// The season the test cuts.
Parameter CUT = "rush-week";

/// The scenes of the days that the cut removes, from the season's list and the scene folder.
Parameter REMOVED = "supplier-thursday,supplier-friday,humidity-thursday,humidity-friday-dried,humidity-friday";

/// The number of days the cut season keeps.
Parameter KEPT = 3;

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// Puts the fixture back after the last test, then the base class's end.
Method OnAfterAllTests() As %Status
{
    Set tSC = ..RestoreFixture()
    Return $$$ADDSC(tSC, ##super())
}

/// Puts the fixture back before the base class puts the snapshot and the season record of the start of the test back, and returns the restore's error after the base class's steps.
Method OnAfterOneTest(testname As %String) As %Status
{
    Set tRestored = ..RestoreFixture()
    Set tSC = ##super(testname)
    If $$$ISERR(tRestored) Return tRestored
    Return tSC
}

/// The cut edit on the season folder of <var>dir</var>: the season keeps its first <parameter>KEPT</parameter> days and weather entries, loses the scenes of <parameter>REMOVED</parameter> from its
/// list and from the scene folder, and loses <b>rules.humidity</b>, because the loader requires the damp-air rule and the scenes of the kind humidity each with the other. Nothing else changes.
Method Cut(dir As %String)
{
    Set tRel = ..#CUT _ "/" _ ..ContentNames().season
    Set tSeason = {}.%FromJSON(..Bytes(dir _ tRel))
    Set tDays = [], tWeather = [], tScenes = []
    For i = 0:1:..#KEPT - 1 {
        Do tDays.%Push(tSeason.days.%Get(i))
        Do tWeather.%Push(tSeason.design.weather.%Get(i))
    }
    Set tIter = tSeason.scenes.%GetIterator()
    While tIter.%GetNext(, .tId) {
        If ("," _ ..#REMOVED _ ",") '[ ("," _ tId _ ",") {
            Do tScenes.%Push(tId)
        } Else {
            Do $$$AssertTrue(##class(%File).Delete(dir _ ..#CUT _ "/" _ ##class(OcuRush.Content.Loader).#SCENEDIR _ "/" _ tId _ ".json"), "the scene file " _ tId _ " is removed from the copy")
        }
    }
    Set tSeason.days = tDays, tSeason.design.weather = tWeather, tSeason.scenes = tScenes
    Do tSeason.rules.%Remove("humidity")
    Set tFiles = {}
    Do tFiles.%Set(tRel, tSeason)
    Do ..WriteFiles(dir, tFiles)
}

/// AC3: the cut copy loads with no fault, with three days and none of the removed scenes; <method>OcuRush.Install.Installer.ReloadSeason</method> from the copy passes its play-through, covered,
/// with every game's advances counted as three days, no unreachable scene and none of the removed scenes in the report.
Method TestThreeDaysLoadAndPlay()
{
    Set tDir = ..ContentCopy(..#CUT)
    Set tScenes = {}.%FromJSON(..Bytes(tDir _ ..#CUT _ "/" _ ..ContentNames().season)).scenes.%Size()
    Do ..Cut(tDir)
    Set tSC = ##class(OcuRush.Content.Loader).Load(tDir, ..#CUT, .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "the cut copy loads: " _ $Select($IsObject($Get(tFaults)): tFaults.%ToJSON(), 1: ""))
    If $$$ISERR(tSC) Return
    Do $$$AssertEquals(tSeason.days.Count() _ "|" _ tSeason.scenes.Count(), ..#KEPT _ "|" _ (tScenes - $Length(..#REMOVED, ",")), "the cut copy has three days and the scenes that are left")
    Kill ^||OcuRush.Test.SeasonReload
    Set tSC = ..CallText("OcuRush.Test.SeasonReload", "ReloadSeasonReport", .tOut, ..#CUT, tDir)
    Set tReport = {}.%FromJSON($Get(^||OcuRush.Test.SeasonReload("report"), "{}"))
    Do $$$AssertStatusOK(tSC, "the reload and the play-through succeed")
    Do $$$AssertEquals(tReport.result _ "|" _ tReport.stopped _ "|" _ tReport.unreachable.%Size() _ "|" _ tReport.faults.%Size(), "pass|covered|0|0", "the report passes, covered, with no unreachable scene and no fault")
    Do $$$AssertEquals(tReport.timings.advanceToReady.samples, tReport.games * ..#KEPT, "every game advanced through three days")
    Set tRemoved = ""
    Set tIter = tReport.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        If ("," _ ..#REMOVED _ ",") [ ("," _ tScene.id _ ",") Set tRemoved = tRemoved _ " " _ tScene.id
    }
    Do $$$AssertEquals(tRemoved, "", "no removed scene is in the report")
}

}
