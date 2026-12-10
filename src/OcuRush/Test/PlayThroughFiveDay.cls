/// Proves the play-through's search on a real instance (Story 5.2): a five-day season whose scenes depend on earlier choices is loaded and played through the
/// product, and every scene and option of it is taken. The season, <b>five-day-test</b>, is the XData block <b>Season</b>: the design, rules and late trucks of the fixture over the
/// days December 14 to 18, recorded weather samples of the fixture, and five scenes, each with two options: <b>expiry-any</b> and <b>humidity-damp-air</b> (no condition),
/// <b>supplier-late-truck</b> (no condition), <b>supplier-after-rush</b> (needs the option <b>late-truck-rush</b> chosen on an earlier day) and <b>humidity-after-hold</b> (from day 4, and needs the option
/// <b>after-rush-hold</b>, which belongs to a gated scene, chosen on an earlier day). The test writes it to a scratch folder with the installed art ids and weather samples, never under <b>content/</b>.
/// A greedy search alone does not cover it. The class replaces the active season and plays a game of five days several times, so it runs only on a throwaway stack and may pass the
/// 140 seconds of a class (the default unit run includes it; a story's checks run it in a call of its own); its end puts the fixture back
/// (<method>OcuRush.Test.GameCase.RestoreFixture</method>) whatever happened.
Class OcuRush.Test.PlayThroughFiveDay Extends OcuRush.Test.GameCase
{

/// The id of the test season.
Parameter TESTSEASON = "five-day-test";

/// The most seconds the run may take (the play-through's own bound).
Parameter BOUND = 300;

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

XData Season [ MimeType = application/json ]
{
{
  "season": {
    "id": "five-day-test",
    "title": "A test season of five days",
    "dayZero": "2026-12-11",
    "days": [
      {"date": "2026-12-14", "label": "Monday"},
      {"date": "2026-12-15", "label": "Tuesday"},
      {"date": "2026-12-16", "label": "Wednesday"},
      {"date": "2026-12-17", "label": "Thursday"},
      {"date": "2026-12-18", "label": "Friday"}
    ],
    "design": {
      "seed": 1214,
      "idPrefix": "FV",
      "forecasts": [{"product": "PROD001", "location": "LOC-WARE-001", "start": "2027-02-01", "days": 7, "quantity": 60}],
      "lateTrucks": [{"shipment": "f4d42743-8302-4e8e-b8ee-ae50ae402518"}, {"shipment": "822ba292-11dc-4e01-a12c-ea9845c23082"}, {"shipment": "70a70c59-a128-498b-b322-008e583038dc"}, {"shipment": "deb80f67-33ec-4ed7-ad3d-f3abb1e9ebde"}],
      "weather": [
        {"date": "2026-12-14", "sample": "nws-2026-12-07"},
        {"date": "2026-12-15", "sample": "nws-2026-12-08"},
        {"date": "2026-12-16", "sample": "nws-2026-12-08"},
        {"date": "2026-12-17", "sample": "nws-2026-12-07"},
        {"date": "2026-12-18", "sample": "nws-2026-12-08"}
      ]
    },
    "rules": {"maxScenesPerDay": 3, "slip": {"threshold": 89, "days": 1}, "humidity": {"threshold": 88, "items": ["PART001", "PART002"]}, "score": {"start": 100000}},
    "scenes": ["expiry-any", "supplier-after-rush", "supplier-late-truck", "humidity-after-hold", "humidity-damp-air"]
  },
  "scenes": [
    {
      "id": "expiry-any",
      "on": {"kind": "expiry"},
      "art": "short-dated-shelf",
      "mood": "tense",
      "situation": "{units} units of {item} in lot {lot} have {daysLeft} days left, too few to ship to customers.",
      "stakes": "That is {value} at cost if they are not sold.",
      "recommendation": "Clear the lot before it expires.",
      "options": [
        {"id": "any-write-off", "label": "Write the lot off", "outcome": "The whole lot is removed from stock.", "effects": [{"verb": "write-off-lot", "share": 100}]},
        {"id": "any-keep", "label": "Keep it on the shelf", "outcome": "The lot stays in stock.", "effects": []}
      ]
    },
    {
      "id": "supplier-after-rush",
      "on": {"kind": "supplier", "when": [{"condition": "option-chosen", "option": "late-truck-rush"}]},
      "art": "late-truck-bay",
      "mood": "tense",
      "situation": "A truck from {supplier} carrying {units} units of parts was due on {due}. It is now expected on {arrives}, though an earlier truck was rushed in.",
      "stakes": "Its parts are worth {worth} at cost. {supplier} has delivered {delivered} trucks, {onTime} of them on time, and its on-time score stands at {share}.",
      "recommendation": "Hold the truck unless the parts cannot wait.",
      "options": [
        {"id": "after-rush-hold", "label": "Hold the truck", "outcome": "The truck stays on the road and is expected on {arrives}.", "effects": []},
        {"id": "after-rush-cancel", "label": "Cancel the truck", "outcome": "The truck is canceled, and canceling costs a fee.", "effects": [{"verb": "cancel-truck", "fee": 5}]}
      ]
    },
    {
      "id": "supplier-late-truck",
      "on": {"kind": "supplier"},
      "art": "late-truck-bay",
      "mood": "tense",
      "situation": "A truck from {supplier} carrying {units} units of parts was due on {due}. It is now expected on {arrives}.",
      "stakes": "Its parts are worth {worth} at cost. {supplier} has delivered {delivered} trucks, {onTime} of them on time, and its on-time score stands at {share}.",
      "recommendation": "Rush the truck only if the parts cannot wait.",
      "options": [
        {"id": "late-truck-wait", "label": "Wait for the truck", "outcome": "The truck stays on the road and is expected on {arrives}.", "effects": []},
        {"id": "late-truck-rush", "label": "Pay to rush it in today", "outcome": "The truck arrives today, {date}, and its parts go into stock. The rush costs a fee.", "effects": [{"verb": "expedite-truck", "fee": 10}]}
      ]
    },
    {
      "id": "humidity-after-hold",
      "on": {"kind": "humidity", "when": [{"condition": "day-at-least", "value": 4}, {"condition": "option-chosen", "option": "after-rush-hold"}]},
      "art": "damp-dock-door",
      "mood": "tense",
      "situation": "Damp air is on the way again. This reading comes from {forecast}, fetched on {fetchedAt} from {source}: humidity peaks at {peak}, at or above the {threshold} line this season treats as damp.",
      "stakes": "{units} units of {item} in lot {lot} are in stock, worth {value} at cost.",
      "recommendation": "Protect the {item} before the damp gets in.",
      "options": [
        {"id": "after-hold-wait", "label": "Leave the lot where it is", "outcome": "Lot {lot} stays where it is, and nothing is spent today.", "effects": []},
        {"id": "after-hold-dry", "label": "Run the dehumidifiers", "outcome": "The dehumidifiers run all day to keep lot {lot} dry. Running them costs a fee.", "effects": [{"verb": "dry-lot", "fee": 2}]}
      ]
    },
    {
      "id": "humidity-damp-air",
      "on": {"kind": "humidity"},
      "art": "damp-dock-door",
      "mood": "tense",
      "situation": "Damp air is on the way. This reading comes from {forecast}, fetched on {fetchedAt} from {source}: humidity peaks at {peak}, at or above the {threshold} line this season treats as damp.",
      "stakes": "{units} units of {item} in lot {lot} are in stock, worth {value} at cost. Damp air makes soft goods sticky or stale.",
      "recommendation": "Protect the {item} before the damp gets in.",
      "options": [
        {"id": "damp-air-wait", "label": "Leave the lot where it is", "outcome": "Lot {lot} stays where it is, and nothing is spent today.", "effects": []},
        {"id": "damp-air-dry", "label": "Run the dehumidifiers", "outcome": "The dehumidifiers run all day to keep lot {lot} dry. Running them costs a fee.", "effects": [{"verb": "dry-lot", "fee": 2}]}
      ]
    }
  ]
}
}

/// Writes the test season to a new scratch folder, with the installed <b>art-ids.json</b> and the weather samples its design names copied beside it, and returns the folder.
Method WriteSeason() As %String
{
    Set tSpec = {}.%FromJSON(##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||Season").Data)
    Set tDir = ..NewDir()
    Set tFiles = {}
    Do tFiles.%Set(..#TESTSEASON _ "/" _ ##class(OcuRush.Content.Loader).#SEASONFILE, tSpec.season)
    Set tIter = tSpec.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        Do tFiles.%Set(..#TESTSEASON _ "/" _ ##class(OcuRush.Content.Loader).#SCENEDIR _ "/" _ tScene.id _ ".json", tScene)
    }
    Do ..WriteFiles(tDir, tFiles)
    Set tInstalled = ##class(OcuRush.Engine.Config).Root() _ "content/"
    Do ##class(%File).CopyFile(tInstalled _ ##class(OcuRush.Content.Loader).#ARTFILE, tDir _ ##class(OcuRush.Content.Loader).#ARTFILE)
    Set tWeather = ##class(OcuRush.Content.Loader).#WEATHERDIR _ "/"
    Do ##class(%File).CreateDirectoryChain(tDir _ tWeather)
    Set tIter = tSpec.season.design.weather.%GetIterator()
    While tIter.%GetNext(, .tDay) {
        Set tName = tWeather _ tDay.sample _ ".json"
        Do ##class(%File).CopyFile(tInstalled _ tName, tDir _ tName)
    }
    Return tDir
}

/// Puts the installed fixture back, whatever the test did, then the base class's end.
Method OnAfterOneTest(testname As %String) As %Status
{
    Set tRestored = ..RestoreFixture()
    Set tSC = ##super(testname)
    If $$$ISERR(tRestored) Return tRestored
    Return tSC
}

/// The test season is loaded and played through. The report passes; each of the 5 scenes took each of its 2 options at least once (10 pairs); no scene is unreachable; the search ended
/// <b>covered</b>; and the run took at most <parameter>BOUND</parameter> seconds. The games and the seconds are logged.
Method TestAFiveDaySeasonWithChoiceDependentScenesIsCovered()
{
    Set tDir = ..WriteSeason()
    Set tSC = ..CallText("OcuRush.Install.Installer", "ReloadContent", .tText, ..#TESTSEASON, tDir)
    Do $$$AssertStatusOK(tSC, "the test season is loaded")
    Do $$$AssertEquals(##class(OcuRush.Season.Active).Id(), ..#TESTSEASON, "the test season is the active season")
    Set tSC = ##class(OcuRush.Engine.PlayThrough).Run(..#TESTSEASON, .tReport, tDir)
    Do $$$AssertStatusOK(tSC, "the play-through of the test season passes")
    Do $$$AssertEquals(tReport.result, "pass", "the report passes")
    Set tPairs = 0, tScenes = 0
    Set tIter = tReport.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        Set tScenes = tScenes + 1
        Set tOptions = tScene.options.%GetIterator()
        While tOptions.%GetNext(, .tOption) {
            If tOption.taken > 0 Set tPairs = tPairs + 1
        }
    }
    Do $$$AssertEquals(tScenes, 5, "the report has the five scenes")
    Do $$$AssertEquals(tPairs, 10, "every one of the ten (scene, option) pairs was taken")
    Do $$$AssertEquals(tReport.unreachable.%Size(), 0, "no scene is unreachable")
    Do $$$AssertEquals(tReport.stopped, "covered", "the search ended covered")
    Do $$$AssertTrue(tReport.%IsDefined("seconds") && (tReport.seconds > 0) && (tReport.seconds <= ..#BOUND), "the run took at most " _ ..#BOUND _ " seconds")
    Do $$$LogMessage("games " _ tReport.games _ ", seconds " _ tReport.seconds)
}

}
