/// Pins the composer's pure rules (<class>OcuRush.Engine.Composer</class>, AD-6, AD-8): <method>Fill</method> replaces each
/// <b>{slot}</b> of a scene's texts with the text of the slot's figure and keeps the options in content order with the letters A to
/// C and the figures as given; the forms of whole numbers, dollars and dates; a text with a slot that the vocabulary does not list, or
/// that no figure fills, is an error that names the scene and the slot; a filled text over the product's field for it is an error
/// and a text at the limit is not; and every text of the fixture season's scenes, filled with figures wider than the fixture can
/// give, fits its field. It needs no installed instance: it calls no product API and reads the fixture season's content files from
/// the install's root.
Class OcuRush.Test.ComposerRule Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// A set of figures for the expiry slots, shaped like those of day 1 of the fixture season (a record's source is a method, a path and
/// a field; a game rule's is its words and the paths it reads) but with fixture numbers of its own (the lot <b>LOT-1</b>), as a
/// dynamic array.
ClassMethod DayOneFigures() As %DynamicArray
{
    Set tLot = "/api/SC/scdata/v1/productinventories/LOT-1"
    Return [
        {"slot": "date", "value": "2026-12-14", "text": "December 14, 2026", "source": {"rule": "the game date", "from": []}},
        {"slot": "item", "value": "Roasted Cinnamon Almonds (8 oz)", "text": "Roasted Cinnamon Almonds (8 oz)", "source": {"method": "GET", "path": "/api/SC/scdata/v1/products/PART010", "field": "name"}},
        {"slot": "lot", "value": "LOT-1", "text": "LOT-1", "source": {"method": "GET", "path": (tLot), "field": "uid"}},
        {"slot": "units", "value": 1804, "text": "1,804", "source": {"method": "GET", "path": (tLot), "field": "quantity"}},
        {"slot": "expiresOn", "value": "2027-01-03", "text": "January 3, 2027", "source": {"method": "GET", "path": (tLot), "field": "expirationDate"}},
        {"slot": "daysLeft", "value": 20, "text": "20", "source": {"rule": "the whole days from the game date to the day the lot expires", "from": [(tLot)]}},
        {"slot": "value", "value": 7667.24, "text": "$7,667.24", "source": {"rule": "units times the part's unit cost, rounded to cents", "from": [(tLot)]}}
    ]
}

/// A content scene of the kind expiry with the given texts and two options, loaded the way the season's accepted copy is.
ClassMethod SceneWith(situation As %String, stakes As %String, recommendation As %String, label As %String, outcome As %String) As OcuRush.Content.Scene
{
    Set tJSON = {"id": "test-scene", "on": {"kind": "expiry"}, "art": "short-dated-shelf", "mood": "urgent", "situation": (situation), "stakes": (stakes), "recommendation": (recommendation), "options": [{"id": "first", "label": (label), "outcome": (outcome)}, {"id": "second", "label": "Keep it", "outcome": "It stays."}]}
    Set tScene = ##class(OcuRush.Content.Scene).%New()
    $$$ThrowOnError(tScene.%JSONImport(tJSON.%ToJSON()))
    Return tScene
}

/// A text of <var>length</var> characters that holds no slot.
ClassMethod Text(length As %Integer) As %String
{
    Return $Extract($Translate($Justify("", length), " ", "x"), 1, length)
}

/// The error text of <method>OcuRush.Engine.Composer.Fill</method> for <var>scene</var> and <var>figures</var>, "" when it succeeds.
ClassMethod FillError(scene As OcuRush.Content.Scene, figures As %DynamicArray) As %String
{
    Set tSC = ##class(OcuRush.Engine.Composer).Fill(scene, figures, .tView)
    If $$$ISOK(tSC) Return ""
    Return $System.Status.GetOneStatusText(tSC)
}

/// Every slot of a scene's texts is replaced by its figure's text, in the situation, the stakes and the recommendation and in each
/// option's label and outcome; the options keep content order with the letters A, B and C; the figures are those given; the
/// view carries the content id, kind, art and mood; and a text with no slot is unchanged.
Method TestFillFillsEverySlotWithItsText()
{
    Set tScene = ..SceneWith("{units} units of {item} in lot {lot} must ship by {expiresOn}, {daysLeft} days left on {date}.", "That is {value} at cost.", "Move it.", "Mark {units} down", "{item} is sold.")
    Set tFigures = ..DayOneFigures()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Composer).Fill(tScene, tFigures, .tView), "the scene is filled")
    Do $$$AssertEquals(tView.situation, "1,804 units of Roasted Cinnamon Almonds (8 oz) in lot LOT-1 must ship by January 3, 2027, 20 days left on December 14, 2026.", "every slot of the situation is its figure's text")
    Do $$$AssertEquals(tView.stakes, "That is $7,667.24 at cost.", "and of the stakes")
    Do $$$AssertEquals(tView.recommendation, "Move it.", "a text with no slot is unchanged")
    Do $$$AssertEquals(tView.options.%Size(), 2, "both options are in the view")
    Do $$$AssertEquals(tView.options.%Get(0).%ToJSON(), "{""id"":""first"",""letter"":""A"",""label"":""Mark 1,804 down"",""outcome"":""Roasted Cinnamon Almonds (8 oz) is sold.""}", "the first option is A with its slots filled")
    Do $$$AssertEquals(tView.options.%Get(1).id _ tView.options.%Get(1).letter, "secondB", "the second is B, in content order")
    Do $$$AssertEquals(tView.contentId _ "|" _ tView.kind _ "|" _ tView.art _ "|" _ tView.mood, "test-scene|expiry|short-dated-shelf|urgent", "the view names the content scene, kind, art and mood")
    Do $$$AssertEquals(tView.figures.%ToJSON(), tFigures.%ToJSON(), "the figures are the ones given, each with its value, text and source")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Composer).Fill(tScene, tFigures, .tHeaded, {"sceneId": "OCR-1-D1-expiry-1", "run": 1}), "the scene is filled with a head")
    Do $$$AssertEquals($Piece(tHeaded.%ToJSON(), ",", 1, 2), "{""sceneId"":""OCR-1-D1-expiry-1"",""run"":1", "the head's members come first")
}

/// A negative amount is written with its minus sign before the dollar sign (Story 3.4b): -1234.5 is <b>-$1,234.50</b>, -9922 is <b>-$9,922.00</b>, and an amount that rounds to zero is <b>$0.00</b>. A score is
/// written with commas and no currency sign, its cents only when it has them: 100000 is <b>100,000</b>, 99123.45 is <b>99,123.45</b>, 99123.5 is <b>99,123.50</b> and a negative score has its sign first.
Method TestANegativeAmountIsWrittenWithItsSign()
{
    Set tClass = "OcuRush.Engine.Composer"
    Do $$$AssertEquals($ClassMethod(tClass, "FormatDollars", -1234.5), "-$1,234.50", "a negative amount with cents")
    Do $$$AssertEquals($ClassMethod(tClass, "FormatDollars", -9922), "-$9,922.00", "a negative whole amount")
    Do $$$AssertEquals($ClassMethod(tClass, "FormatDollars", -0.5), "-$0.50", "a negative amount under a dollar")
    Do $$$AssertEquals($ClassMethod(tClass, "FormatDollars", -0.001), "$0.00", "an amount that rounds to zero has no sign")
    Do $$$AssertEquals($ClassMethod(tClass, "FormatDollars", 0), "$0.00", "zero")
    Do $$$AssertEquals($ClassMethod(tClass, "FormatDollars", 1234.5), "$1,234.50", "a positive amount is as before")
    Do $$$AssertEquals($ClassMethod(tClass, "FormatScore", 100000), "100,000", "a whole score has commas and no cents")
    Do $$$AssertEquals($ClassMethod(tClass, "FormatScore", 99123.45), "99,123.45", "a score with cents keeps them")
    Do $$$AssertEquals($ClassMethod(tClass, "FormatScore", 99123.5), "99,123.50", "one decimal is padded")
    Do $$$AssertEquals($ClassMethod(tClass, "FormatScore", -1234.5), "-1,234.50", "a negative score has its sign first")
    Do $$$AssertEquals($ClassMethod(tClass, "FormatScore", 0), "0", "a score of zero")
}

/// Units and day counts are whole numbers with commas, dollars have a dollar sign, commas and two decimals, and dates are the month's
/// name, the day without a leading zero, a comma and the year; the days between two dates are whole days and negative backwards.
Method TestFormsOfUnitsDollarsAndDates()
{
    Do $$$AssertEquals(##class(OcuRush.Engine.Composer).FormatUnits(1804), "1,804", "1804 units")
    Do $$$AssertEquals(##class(OcuRush.Engine.Composer).FormatUnits(0), "0", "no units")
    Do $$$AssertEquals(##class(OcuRush.Engine.Composer).FormatUnits(20), "20", "20 days")
    Do $$$AssertEquals(##class(OcuRush.Engine.Composer).FormatUnits(1234567), "1,234,567", "seven digits")
    Do $$$AssertEquals(##class(OcuRush.Engine.Composer).FormatDollars(7667.24), "$7,667.24", "dollars and cents")
    Do $$$AssertEquals(##class(OcuRush.Engine.Composer).FormatDollars(5), "$5.00", "whole dollars keep two decimals")
    Do $$$AssertEquals(##class(OcuRush.Engine.Composer).FormatDollars(1234.5), "$1,234.50", "one decimal is padded")
    Do $$$AssertEquals(##class(OcuRush.Engine.Composer).FormatDollars(0.5), "$0.50", "less than a dollar")
    Do $$$AssertEquals(##class(OcuRush.Engine.Composer).FormatDate("2027-01-03"), "January 3, 2027", "a day below 10 has no leading zero")
    Do $$$AssertEquals(##class(OcuRush.Engine.Composer).FormatDate("2026-12-14"), "December 14, 2026", "December")
    Do $$$AssertEquals(##class(OcuRush.Engine.Composer).FormatDate("2026-05-09"), "May 9, 2026", "May")
    Do $$$AssertEquals(##class(OcuRush.Engine.Composer).DaysBetween("2026-12-14", "2027-01-03"), 20, "20 days over the year's end")
    Do $$$AssertEquals(##class(OcuRush.Engine.Composer).DaysBetween("2026-12-14", "2026-12-14"), 0, "no days")
    Do $$$AssertEquals(##class(OcuRush.Engine.Composer).DaysBetween("2027-01-03", "2026-12-14"), -20, "negative backwards")
    Try {
        Do ##class(OcuRush.Engine.Composer).FormatDate("3 January 2027")
        Set tError = ""
    } Catch ex {
        Set tError = $System.Status.GetOneStatusText(ex.AsStatus())
    }
    Do $$$AssertTrue(tError [ "YYYY-MM-DD", "a date in another form is an error: " _ tError)
}

/// A slot the vocabulary does not list for the scene's kind, a slot of the vocabulary that no figure fills, and a figure whose text is
/// empty are errors that name the scene and the slot and leave no view.
Method TestAnUnknownOrUnfilledSlotIsAnError()
{
    Set tUnknown = ..SceneWith("{units} units of {warehouse}.", "Stakes.", "Move it.", "Mark it down", "It is sold.")
    Set tText = ..FillError(tUnknown, ..DayOneFigures())
    Do $$$AssertTrue((tText [ "test-scene") && (tText [ "{warehouse}") && (tText [ "does not list"), "an unknown slot names the scene and the slot: " _ tText)
    Set tOption = ..SceneWith("Situation.", "Stakes.", "Move it.", "Mark {nothing} down", "It is sold.")
    Set tText = ..FillError(tOption, ..DayOneFigures())
    Do $$$AssertTrue((tText [ "{nothing}") && (tText [ "option first label"), "an unknown slot in an option names the option's field: " _ tText)
    Set tUnfilled = ..SceneWith("{units} units are worth {value}.", "Stakes.", "Move it.", "Mark it down", "It is sold.")
    Set tFigures = ..DayOneFigures()
    Do tFigures.%Pop()
    Set tText = ..FillError(tUnfilled, tFigures)
    Do $$$AssertTrue((tText [ "test-scene") && (tText [ "{value}") && (tText [ "no figure"), "a slot with no figure names the scene and the slot: " _ tText)
    Set tEmpty = ..DayOneFigures()
    Set tUnits = tEmpty.%Get(3)
    Set tUnits.text = ""
    Set tText = ..FillError(..SceneWith("{units} units.", "Stakes.", "Move it.", "Mark it down", "It is sold."), tEmpty)
    Do $$$AssertTrue((tText [ "{units}") && (tText [ "no figure"), "a figure with no text fills nothing: " _ tText)
    Do $$$AssertEquals(..FillError(..SceneWith("{units} units.", "Stakes.", "Move it.", "Mark it down", "It is sold."), ..DayOneFigures()), "", "the same scene with its figures is filled")
    Set tSC = ##class(OcuRush.Engine.Composer).Fill(tUnknown, ..DayOneFigures(), .tView)
    Do $$$AssertStatusNotOK(tSC, "an error is returned")
    Do $$$AssertEquals(tView, "", "and the view is empty")
}

/// A filled text longer than the product's field for it is an error that names the scene and the field, never cut short: the
/// situation and stakes at 512, the recommendation at 128, an option's label at 64 and its outcome at 512; a text of exactly the limit is
/// filled, and a slot that makes a short text long counts by its filled length.
Method TestATextOverItsProductFieldIsAnError()
{
    Set tOk = ..SceneWith(..Text(512), ..Text(512), ..Text(128), ..Text(64), ..Text(512))
    Do $$$AssertEquals(..FillError(tOk, ..DayOneFigures()), "", "texts of exactly the limits are filled")
    Set tCases = $ListBuild($ListBuild("situation", 513), $ListBuild("stakes", 513), $ListBuild("recommendation", 129), $ListBuild("option first label", 65), $ListBuild("option first outcome", 513))
    For i = 1:1:$ListLength(tCases) {
        Set tField = $List($List(tCases, i), 1), tLength = $List($List(tCases, i), 2)
        Set tSituation = $Select(tField = "situation": ..Text(tLength), 1: ..Text(512))
        Set tStakes = $Select(tField = "stakes": ..Text(tLength), 1: ..Text(512))
        Set tRecommendation = $Select(tField = "recommendation": ..Text(tLength), 1: ..Text(128))
        Set tLabel = $Select(tField = "option first label": ..Text(tLength), 1: ..Text(64))
        Set tOutcome = $Select(tField = "option first outcome": ..Text(tLength), 1: ..Text(512))
        Set tText = ..FillError(..SceneWith(tSituation, tStakes, tRecommendation, tLabel, tOutcome), ..DayOneFigures())
        Do $$$AssertTrue((tText [ "test-scene") && (tText [ tField) && (tText [ (tLength _ " characters")), tField _ " over its limit is an error that names the scene and the field: " _ tText)
    }
    Set tSlot = ..SceneWith(..Text(510) _ "{units}", "Stakes.", "Move it.", "Mark it down", "It is sold.")
    Set tText = ..FillError(tSlot, ..DayOneFigures())
    Do $$$AssertTrue((tText [ "situation") && (tText [ "515 characters"), "a slot counts by its filled text: " _ tText)
}

/// Every text of every scene of the fixture season, with each slot filled by a figure wider than the fixture can give, is within
/// the product's field for it.
Method TestTheFixtureScenesFitTheProductFields()
{
    Set tSC = ##class(OcuRush.Content.Loader).Load(##class(OcuRush.Engine.Config).Root() _ "content/", "fixture-3day", .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "the fixture season is loaded")
    If $$$ISERR(tSC) Return
    Set tWide = {"date": "September 30, 2027", "item": (..Text(80)), "lot": (..Text(36)), "units": "9,999,999", "expiresOn": "September 30, 2027", "daysLeft": "999", "value": "$99,999,999.99", "nextLot": (..Text(50)), "nextUnits": "9,999,999", "nextExpiresOn": "September 30, 2027", "nextDaysLeft": "999", "supplier": (..Text(80)), "onTime": "9,999,999", "delivered": "9,999,999", "worth": "$99,999,999.99", "due": "September 30, 2027", "arrives": "September 30, 2027", "share": "100", "peak": "100%", "threshold": "100%", "forecast": (##class(OcuRush.Engine.Humidity).#STANDINTEXT), "fetchedAt": "September 30, 2027 at 23:59 UTC", "source": (..Text(40))}
    Do $$$AssertTrue(tSeason.sceneObjects.Count() > 1, "the season has scenes: " _ tSeason.sceneObjects.Count())
    For i = 1:1:tSeason.sceneObjects.Count() {
        Set tScene = tSeason.sceneObjects.GetAt(i)
        Set tFigures = [], tSlots = ##class(OcuRush.Content.Vocabulary).Slots(tScene.trigger.kind).%GetIterator()
        While tSlots.%GetNext(, .tSlot) {
            Do tFigures.%Push({"slot": (tSlot), "value": (tWide.%Get(tSlot)), "text": (tWide.%Get(tSlot)), "source": {}})
        }
        Set tText = ..FillError(tScene, tFigures)
        Do $$$AssertEquals(tText, "", "the scene " _ tScene.id _ " fits the product's fields with the widest figures: " _ tText)
    }
}

/// Every slot of every event kind has a label in the composer's texts, and no label names a slot the vocabulary does not list for that kind: the panel never shows a bare slot name, and a label never outlives its slot.
Method TestEverySlotOfEveryKindHasALabel()
{
    Set tTexts = ##class(OcuRush.Engine.Composer).Texts()
    For tKind = "expiry", "supplier", "humidity" {
        Kill tLabeled
        Set tSlots = ##class(OcuRush.Content.Vocabulary).Slots(tKind).%GetIterator()
        While tSlots.%GetNext(, .tSlot) {
            Try {
                Set tLabel = ##class(OcuRush.Engine.Composer).Label(tKind, tSlot)
            } Catch ex {
                Set tLabel = ""
            }
            Do $$$AssertTrue(tLabel '= "", "the slot " _ tSlot _ " of " _ tKind _ " has a label")
            Set tLabeled(tSlot) = ""
        }
        Set tOwn = tTexts.labels.%Get(tKind).%GetIterator(), tStray = ""
        While tOwn.%GetNext(.tSlot) {
            If '$Data(tLabeled(tSlot)) Set tStray = tStray _ " " _ tSlot
        }
        Do $$$AssertEquals(tStray, "", "no label of " _ tKind _ " names a slot it does not have")
    }
    Do $$$AssertEquals(tTexts.labels.all.%Size(), 1, "the labels every kind shares are the game date's")
    Set tFailed = 0
    Try {
        Do ##class(OcuRush.Engine.Composer).Label("expiry", "noSuchSlot")
    } Catch ex {
        Set tFailed = 1
    }
    Do $$$AssertTrue(tFailed, "a slot with no label is an error, never a bare slot name")
}

/// The game rules of each kind are filled from the season's rules and the engine's parameter, never typed: with rules whose slip line is 70 percent and 3 days and whose damp-air line is 95, the expiry
/// scene's good-stock rule holds <parameter>OcuRush.Engine.Lots.MINDAYS</parameter>, the supplier scene's late-truck rule 70 and 3, and the humidity scene's damp-day rule 95; with 71 in their place the
/// texts change with them; a season with no slip rule leaves out the late-truck rule, and one with no damp-air rule the damp-day rule; and each kind lists exactly its own rules in the order of the texts.
Method TestEachKindsRulesAreFilledFromTheRulesGiven()
{
    Set tClass = "OcuRush.Engine.Composer"
    Set tRules = ..RulesOf(70, 3, 95)
    Set tExpiry = $ClassMethod(tClass, "Rules", "expiry", tRules), tSupplier = $ClassMethod(tClass, "Rules", "supplier", tRules), tHumidity = $ClassMethod(tClass, "Rules", "humidity", tRules)
    Do $$$AssertEquals(..Ids(tExpiry) _ "|" _ ..Ids(tSupplier) _ "|" _ ..Ids(tHumidity), "good-stock,expiring-lot|late-truck,largest-truck|good-stock,damp-day,damp-lot", "each kind lists its own rules")
    Do $$$AssertEquals(tExpiry.%Get(0).text, "A lot is good stock while it expires more than " _ ##class(OcuRush.Engine.Lots).#MINDAYS _ " days after the game date.", "good stock holds the engine's days")
    Do $$$AssertEquals(tSupplier.%Get(0).text, "A truck the season marks as late slips when its supplier's on-time share is under 70%. Days it slips: 3.", "the late-truck rule holds the season's line and days")
    Do $$$AssertEquals(tHumidity.%Get(1).text, "A day is damp when its peak humidity is 95% or more.", "the damp-day rule holds the season's line")
    Do $$$AssertEquals(tHumidity.%Get(0).text, tExpiry.%Get(0).text, "the good-stock rule reads the same for both kinds that state it")
    Set tOther = ..RulesOf(71, 4, 96)
    Do $$$AssertEquals($ClassMethod(tClass, "Rules", "supplier", tOther).%Get(0).text, "A truck the season marks as late slips when its supplier's on-time share is under 71%. Days it slips: 4.", "a changed slip line and days change the text")
    Do $$$AssertEquals($ClassMethod(tClass, "Rules", "humidity", tOther).%Get(1).text, "A day is damp when its peak humidity is 96% or more.", "a changed damp-air line changes the text")
    Set tNoSlip = ..RulesOf("", "", 95), tNoHumidity = ..RulesOf(70, 3, "")
    Do $$$AssertEquals(..Ids($ClassMethod(tClass, "Rules", "supplier", tNoSlip)), "largest-truck", "a season with no slip rule states no late-truck rule")
    Do $$$AssertEquals(..Ids($ClassMethod(tClass, "Rules", "humidity", tNoHumidity)), "good-stock,damp-lot", "a season with no damp-air rule states no damp-day rule")
    Do $$$AssertEquals(..Ids($ClassMethod(tClass, "Rules", "humidity", "")), "good-stock,damp-lot", "and no rules at all leaves the rules that need none")
}

/// A season's rules (<class>OcuRush.Content.Rules</class>) with the slip line <var>threshold</var> and <var>days</var> and the damp-air line <var>damp</var>; a "" leaves that rule out.
ClassMethod RulesOf(threshold As %String, days As %String, damp As %String) As OcuRush.Content.Rules
{
    Set tJSON = {"maxScenesPerDay": 2}
    If threshold '= "" Set tJSON.slip = {"threshold": (threshold), "days": (days)}
    If damp '= "" Set tJSON.humidity = {"threshold": (damp), "items": ["PART010"]}
    Set tRules = ##class(OcuRush.Content.Rules).%New()
    $$$ThrowOnError(tRules.%JSONImport(tJSON.%ToJSON()))
    Return tRules
}

/// The ids of the game rules <var>rules</var> (a dynamic array of <b>{id, text}</b>), in order, joined with commas.
ClassMethod Ids(rules As %DynamicArray) As %String
{
    Set tIds = "", tIter = rules.%GetIterator()
    While tIter.%GetNext(, .tRule) {
        Set tIds = tIds _ $Select(tIds = "": "", 1: ",") _ tRule.id
    }
    Return tIds
}

/// A value the product works out from the real clock carries the real date, and nothing else does: a figure whose source reads a KPI that its list marks <b>realClock</b> gets <b>asOf</b>, the real date
/// (<b>YYYY-MM-DD</b>), and so does that KPI's own value read; a figure of an unmarked KPI, of a record and of a rule gets none, and neither does a KPI whose name only starts like a marked one's.
/// No KPI of the installed list is marked today, and no KPI that counts an arrival category (the product computes those from the real clock for a truck in transit) without the delivered filter is left unmarked.
Method TestAFigureAndAKpiOfAMarkedDefinitionCarryTheRealDate()
{
    Set tClass = "OcuRush.Engine.Composer"
    Set tList = {"kpis": [{"kind": "expiry", "realClock": true, "definition": {"name": "MarkedKpi"}}], "business": [{"task": "plain", "definition": {"name": "PlainKpi"}}, {"task": "marked", "realClock": true, "definition": {"name": "MarkedTwo"}}]}
    Set tIssues = "OcuRush.Product.Issues"
    Set tFigure = {"slot": "share", "label": "Share", "value": 1, "text": "1", "source": {"method": "GET", "path": ($ClassMethod(tIssues, "KpiValuesPath", "MarkedKpi", "supplier")), "field": "value"}}
    Set tDated = $ClassMethod(tClass, "Dated", tFigure, tList)
    Do $$$AssertTrue(tDated.%IsDefined("asOf") && (tDated.asOf ? 4N1"-"2N1"-"2N), "a figure of a marked KPI carries a date: " _ tDated.%Get("asOf"))
    Do $$$AssertEquals(tDated.asOf, $ClassMethod(tClass, "RealDate"), "which is the real date, in UTC")
    Set tFigure = {"slot": "share", "label": "Share", "value": 1, "text": "1", "source": {"method": "GET", "path": ($ClassMethod(tIssues, "KpiValuesPath", "MarkedTwo")), "field": "value"}}
    Do $$$AssertTrue($ClassMethod(tClass, "Dated", tFigure, tList).%IsDefined("asOf"), "the marked KPI of the other list carries one too")
    For tName = "PlainKpi", "MarkedKpiExtra" {
        Set tFigure = {"slot": "share", "label": "Share", "value": 1, "text": "1", "source": {"method": "GET", "path": ($ClassMethod(tIssues, "KpiValuesPath", tName, "supplier")), "field": "value"}}
        Do $$$AssertTrue('$ClassMethod(tClass, "Dated", tFigure, tList).%IsDefined("asOf"), "a figure of " _ tName _ " carries none")
    }
    Set tFigure = {"slot": "lot", "label": "Lot", "value": "L", "text": "L", "source": {"method": "GET", "path": "/api/SC/scdata/v1/productinventories/L", "field": "uid"}}
    Do $$$AssertTrue('$ClassMethod(tClass, "Dated", tFigure, tList).%IsDefined("asOf"), "a figure of a record carries none")
    Set tFigure = {"slot": "date", "label": "Game date", "value": "2026-12-14", "text": "December 14, 2026", "source": {"rule": "the game date", "from": []}}
    Do $$$AssertTrue('$ClassMethod(tClass, "Dated", tFigure, tList).%IsDefined("asOf"), "a figure of a rule carries none")
    Do $$$AssertTrue($ClassMethod(tClass, "ClockMarked", $ClassMethod(tIssues, "KpiValuesPath", "MarkedKpi"), tList), "the KPI's own read, with no query, is marked")
    Do $$$AssertTrue('$ClassMethod(tClass, "ClockMarked", $ClassMethod(tIssues, "KpiValuesPath", "MarkedKpiExtra"), tList), "a KPI whose name only starts like a marked one's is not")
    Do $$$AssertTrue('$ClassMethod(tClass, "ClockMarked", "", tList), "and no path is not")
    Set tInstalled = ##class(OcuRush.Install.KpiDefinitions).List(), tMarked = 0, tCounting = 0
    For tGroup = "kpis", "business" {
        Set tIter = tInstalled.%Get(tGroup).%GetIterator()
        While tIter.%GetNext(, .tEntry) {
            Set tSpec = tEntry.definition.deepseeKpiSpec.%ToJSON()
            If tEntry.%Get("realClock", 0) Set tMarked = tMarked + 1
            If '##class(%Regex.Matcher).%New("Vs(Committed|Requested)Delivery", tSpec).Locate() Continue
            Set tCounting = tCounting + 1
            If tSpec [ "[actualTimeOfArrival].[H1].[value].&[Delivered]" Continue
            Do $$$AssertTrue(tEntry.%Get("realClock", 0), "the KPI " _ tEntry.definition.name _ " counts an arrival category without the delivered filter, so it is marked realClock")
        }
    }
    Do $$$AssertTrue(tCounting > 0, "the check looked at a KPI that counts arrival categories: " _ tCounting)
    Do $$$AssertEquals(tMarked, 0, "no installed KPI is marked today, because the one that counts arrival categories counts delivered shipments only")
}

}
