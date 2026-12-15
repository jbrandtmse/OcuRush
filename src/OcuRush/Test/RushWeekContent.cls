/// Pins the content of Rush Week (Story 6.2, AD-4, AD-16; another season's subclass sets <b>SEASON</b>, <b>DAYS</b>, <b>WeekKinds</b> and the reading window <b>LEASTMINUTES</b> to <b>MOSTMINUTES</b>) through <method>OcuRush.Content.Loader.Load</method> on the installed <b>content/</b> folder, with no instance state: each of
/// the season's days has exactly one catch-all scene for each kind it can raise (supplier, expiry and damp air on days 1 to 3, supplier and damp air on days 4 and 5), each kind that the season's
/// rules can raise (a slip rule raises supplier, a damp-air rule raises damp air, which live weather can bring on any day) has a catch-all scene on every day, no catch-all of a kind serves
/// two of the days that raise that kind, and every scene is allowed on some day; no text
/// names a lot by its uid (<b>{lot}</b> or <b>{nextLot}</b>); every scene has options with different effects, and the season holds a later effect and two <b>option-chosen</b> gates; and
/// one game, read at 200 words a minute with a quarter of a minute a choice and a third of a minute a day, takes about ten minutes.
Class OcuRush.Test.RushWeekContent Extends %UnitTest.TestCase
{

/// The season the tests read.
Parameter SEASON = "rush-week";

/// The number of days the season has.
Parameter DAYS = 5;

/// The words a minute of the reading speed of the estimate.
Parameter WORDSPERMINUTE = 200;

/// The seconds a choice takes in the estimate, as a fraction of a minute.
Parameter CHOICEMINUTES = 0.25;

/// The shortest and the longest game, in minutes, that the estimate accepts.
Parameter LEASTMINUTES = 7;

Parameter MOSTMINUTES = 13;

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The accepted copy of the season <parameter>SEASON</parameter> in the installed content folder, or "" with the loader's faults as the test's failure.
Method Season() As %RegisteredObject
{
    Set tSC = ##class(OcuRush.Content.Loader).Load(##class(OcuRush.Engine.Config).Root() _ "content/", ..#SEASON, .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "the season " _ ..#SEASON _ " loads: " _ $Select($IsObject($Get(tFaults)): tFaults.%ToJSON(), 1: ""))
    If $$$ISERR(tSC) Return ""
    Return tSeason
}

/// 1 when each day condition of <var>scene</var> allows the game day <var>day</var>; a condition that is not a day condition (<method>DayBound</method>) does not bound the scene.
ClassMethod Allowed(scene As OcuRush.Content.Scene, day As %Integer) As %Boolean
{
    For i = 1:1:scene.trigger.when.Count() {
        Set tCondition = scene.trigger.when.GetAt(i), tBound = ..DayBound(tCondition.condition)
        If (tBound = "from") && (day < tCondition.value) Return 0
        If (tBound = "to") && (day > tCondition.value) Return 0
    }
    Return 1
}

/// 1 when every condition of <var>scene</var> is a day condition (the scene is a catch-all of its days).
ClassMethod OnlyDayConditions(scene As OcuRush.Content.Scene) As %Boolean
{
    For i = 1:1:scene.trigger.when.Count() {
        If ..DayBound(scene.trigger.when.GetAt(i).condition) = "" Return 0
    }
    Return 1
}

/// The day bound that the vocabulary (<class>OcuRush.Content.Vocabulary</class>) gives the condition <var>name</var>: <b>from</b> or <b>to</b>, or "" for a condition that is not a day condition.
ClassMethod DayBound(name As %String) As %String
{
    Set tEntry = ##class(OcuRush.Content.Vocabulary).Get().conditions.%Get(name)
    Return $Select($IsObject(tEntry): tEntry.%Get("day"), 1: "")
}

/// The kinds that the designed week raises on game day <var>day</var>, as the recorded weather plays it: supplier and expiry on days 1 to 3, supplier and damp air on days 4 and 5. A damp-air
/// scene may also be allowed on days 1 to 3, because live weather can be damp on any day, but the designed week does not raise it there.
ClassMethod WeekKinds(day As %Integer) As %String
{
    Return $Select(day <= 3: "expiry,supplier", 1: "humidity,supplier")
}

/// The words of the text <var>text</var>, a slot counted as one word.
ClassMethod Words(text As %String) As %Integer
{
    Set tPlain = text, tCount = 0
    While $Find(tPlain, "{") {
        Set tStart = $Find(tPlain, "{") - 1, tEnd = $Find(tPlain, "}", tStart)
        If 'tEnd Quit
        Set tPlain = $Extract(tPlain, 1, tStart - 1) _ "X" _ $Extract(tPlain, tEnd, *)
    }
    For i = 1:1:$Length(tPlain, " ") {
        If $Piece(tPlain, " ", i) '= "" Set tCount = tCount + 1
    }
    Return tCount
}

/// The words a player reads in <var>scene</var>: its situation, stakes and recommendation and the label and outcome of each option.
ClassMethod SceneWords(scene As OcuRush.Content.Scene) As %Integer
{
    Set tWords = ..Words(scene.situation) + ..Words(scene.stakes) + ..Words(scene.recommendation)
    For i = 1:1:scene.options.Count() {
        Set tWords = tWords + ..Words(scene.options.GetAt(i).label) + ..Words(scene.options.GetAt(i).outcome)
    }
    Return tWords
}

/// AC1: on each of the season's days, each kind that has a scene allowed has exactly one allowed scene whose only conditions are day conditions, so a gated scene is never a catch-all;
/// the kinds allowed on a day are exactly the kinds of the day's part of the week (<method>WeekKinds</method>) and the kinds the season's rules can raise (<b>rules.slip</b>: supplier;
/// <b>rules.humidity</b>: damp air, which live weather can bring on any day), so days 1 to 3 allow supplier, expiry and damp-air scenes, days 4 and 5 allow supplier and damp-air scenes and no
/// expiry scene, and no day stalls in live weather on a kind the season's rules can raise (AD-16); no
/// catch-all of a kind is the catch-all of two days whose part of the week raises that kind, so each day shows its own scene; every scene is allowed on at least one day.
Method TestEachDayHasItsScenes()
{
    Set tSeason = ..Season()
    If tSeason = "" Return
    Do $$$AssertEquals(tSeason.days.Count(), ..#DAYS, "the season has " _ ..#DAYS _ " days")
    Set tShared = ""
    Kill tRaisable
    If $IsObject(tSeason.rules.slip) Set tRaisable("supplier") = ""
    If $IsObject(tSeason.rules.humidity) Set tRaisable("humidity") = ""
    For tDay = 1:1:tSeason.days.Count() {
        Kill tAllowed, tCatchAll, tCatchAllId, tNeed
        Set tWeek = ..WeekKinds(tDay)
        Merge tNeed = tRaisable
        For i = 1:1:$Length(tWeek, ",") {
            Set tNeed($Piece(tWeek, ",", i)) = ""
        }
        Set tOwn = "", tKind = ""
        For {
            Set tKind = $Order(tNeed(tKind))
            Quit:tKind=""
            Set tOwn = tOwn _ $Select(tOwn = "": "", 1: ",") _ tKind
        }
        For i = 1:1:tSeason.sceneObjects.Count() {
            Set tScene = tSeason.sceneObjects.GetAt(i)
            If '..Allowed(tScene, tDay) Continue
            Set tKind = tScene.trigger.kind
            Set tAllowed(tKind) = $Get(tAllowed(tKind)) + 1
            If ..OnlyDayConditions(tScene) Set tCatchAll(tKind) = $Get(tCatchAll(tKind)) + 1, tCatchAllId(tKind) = tScene.id
            Set tUsed(tScene.id) = ""
        }
        Set tKinds = "", tKind = ""
        For {
            Set tKind = $Order(tAllowed(tKind))
            Quit:tKind=""
            Set tKinds = tKinds _ $Select(tKinds = "": "", 1: ",") _ tKind
            Do $$$AssertEquals($Get(tCatchAll(tKind)), 1, "day " _ tDay _ " has exactly one catch-all " _ tKind _ " scene")
            If (("," _ tWeek _ ",") '[ ("," _ tKind _ ",")) || ($Get(tCatchAllId(tKind)) = "") Continue
            If $Data(tDayOf(tCatchAllId(tKind)), tOther) {
                Set tShared = tShared _ " " _ tCatchAllId(tKind) _ " (days " _ tOther _ " and " _ tDay _ ")"
            } Else {
                Set tDayOf(tCatchAllId(tKind)) = tDay
            }
        }
        Do $$$AssertEquals(tKinds, tOwn, "day " _ tDay _ " allows exactly the kinds of its part of the week and the kinds the season's rules can raise, each with one catch-all scene")
    }
    Do $$$AssertEquals(tShared, "", "each day shows its own scene: no catch-all serves two days of its kind's part of the week")
    For i = 1:1:tSeason.sceneObjects.Count() {
        Set tId = tSeason.sceneObjects.GetAt(i).id
        Do $$$AssertTrue($Data(tUsed(tId)), "the scene " _ tId _ " is allowed on at least one day")
    }
}

/// DW-175: no situation, stakes, recommendation, label, outcome or overnight line of the season holds <b>{lot}</b> or <b>{nextLot}</b>, which are a lot's raw uid. The assertion names each
/// offending text by its file and JSON path.
Method TestNoLotIsNamedByItsId()
{
    Set tSeason = ..Season()
    If tSeason = "" Return
    Set tFound = ""
    For i = 1:1:tSeason.sceneObjects.Count() {
        Set tScene = tSeason.sceneObjects.GetAt(i)
        Set tFile = ..#SEASON _ "/scenes/" _ tScene.id _ ".json"
        Set tFound = tFound _ ..Offending(tFile, "$.situation", tScene.situation) _ ..Offending(tFile, "$.stakes", tScene.stakes) _ ..Offending(tFile, "$.recommendation", tScene.recommendation)
        For j = 1:1:tScene.options.Count() {
            Set tOption = tScene.options.GetAt(j), tPath = "$.options[" _ (j - 1) _ "]"
            Set tFound = tFound _ ..Offending(tFile, tPath _ ".label", tOption.label) _ ..Offending(tFile, tPath _ ".outcome", tOption.outcome)
            For k = 1:1:tOption.effects.Count() {
                Set tFound = tFound _ ..Offending(tFile, tPath _ ".effects[" _ (k - 1) _ "].overnight", tOption.effects.GetAt(k).overnight)
            }
        }
    }
    Do $$$AssertEquals(tFound, "", "no text names a lot by its uid")
}

/// " <var>file</var> <var>path</var>" when <var>text</var> holds <b>{lot}</b> or <b>{nextLot}</b>, else "".
ClassMethod Offending(file As %String, path As %String, text As %String) As %String
{
    If (text [ "{lot}") || (text [ "{nextLot}") Return " [" _ file _ " " _ path _ "]"
    Return ""
}

/// AC1: the options of each scene differ pairwise in their effects and at least one has an effect; the season holds a later effect and two <b>option-chosen</b> conditions.
Method TestEveryChoiceMatters()
{
    Set tSeason = ..Season()
    If tSeason = "" Return
    Set tLater = 0, tGates = 0
    For i = 1:1:tSeason.sceneObjects.Count() {
        Set tScene = tSeason.sceneObjects.GetAt(i)
        Kill tSeen
        Set tAny = 0, tSame = ""
        For j = 1:1:tScene.options.Count() {
            Set tOption = tScene.options.GetAt(j), tKey = $ListBuild("effects")
            For k = 1:1:tOption.effects.Count() {
                Set tEffect = tOption.effects.GetAt(k)
                Set tKey = tKey _ $ListBuild(tEffect.verb _ "|" _ tEffect.share _ "|" _ tEffect.price _ "|" _ tEffect.fee _ "|" _ tEffect.after _ "|" _ tEffect.overnight)
                If tEffect.after '= "" Set tLater = tLater + 1
            }
            If tOption.effects.Count() Set tAny = 1
            If $Data(tSeen(tKey)) Set tSame = tSame _ " " _ tOption.id
            Set tSeen(tKey) = ""
        }
        Do $$$AssertEquals(tSame, "", "the scene " _ tScene.id _ " has options with pairwise different effects")
        Do $$$AssertTrue(tAny, "the scene " _ tScene.id _ " has an option with an effect")
        Do $$$AssertTrue((tScene.options.Count() >= 2) && (tScene.options.Count() <= 3), "the scene " _ tScene.id _ " has two or three options")
        For j = 1:1:tScene.trigger.when.Count() {
            If tScene.trigger.when.GetAt(j).condition = "option-chosen" Set tGates = tGates + 1
        }
    }
    Do $$$AssertTrue(tLater >= 1, "the season holds a later effect: " _ tLater)
    Do $$$AssertTrue(tGates >= 2, "the season holds two option-chosen gates: " _ tGates)
}

/// AC4: the estimate of one game: for each day and each kind that the designed week raises that day (<method>WeekKinds</method>), the scene with the most words among those allowed that day (<method>SceneWords</method>) is read, and the minutes are the words over
/// <parameter>WORDSPERMINUTE</parameter>, plus <parameter>CHOICEMINUTES</parameter> for each scene, plus a third of a minute for each day. It lies between <parameter>LEASTMINUTES</parameter> and
/// <parameter>MOSTMINUTES</parameter>, and the message prints the minutes.
Method TestOneGamePlaysInAboutTenMinutes()
{
    Set tSeason = ..Season()
    If tSeason = "" Return
    Set tDays = tSeason.days.Count(), tWords = 0, tScenes = 0
    For tDay = 1:1:tDays {
        Kill tLongest
        For i = 1:1:tSeason.sceneObjects.Count() {
            Set tScene = tSeason.sceneObjects.GetAt(i)
            If '..Allowed(tScene, tDay) || (("," _ ..WeekKinds(tDay) _ ",") '[ ("," _ tScene.trigger.kind _ ",")) Continue
            Set tCount = ..SceneWords(tScene)
            If tCount > +$Get(tLongest(tScene.trigger.kind)) Set tLongest(tScene.trigger.kind) = tCount
        }
        Set tKind = ""
        For {
            Set tKind = $Order(tLongest(tKind), 1, tCount)
            Quit:tKind=""
            Set tWords = tWords + tCount, tScenes = tScenes + 1
        }
    }
    Set tMinutes = $FNumber(tWords / ..#WORDSPERMINUTE + (..#CHOICEMINUTES * tScenes) + (tDays / 3), "", 1)
    Do $$$AssertTrue((tMinutes >= ..#LEASTMINUTES) && (tMinutes <= ..#MOSTMINUTES), "one game takes about " _ tMinutes _ " minutes (" _ tWords _ " words, " _ tScenes _ " scenes, " _ tDays _ " days); the estimate lies between " _ ..#LEASTMINUTES _ " and " _ ..#MOSTMINUTES)
}

}
