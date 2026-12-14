/// Pins the rules of the advance that need no instance (AD-2, AD-16): the expiry detector
/// (<method>OcuRush.Engine.Expiry.Detect</method>) groups the lots that cross the 21-day line on a day into one event and picks its
/// lead; the one trigger evaluator (<method>OcuRush.Engine.Scenes.Choose</method>) takes the first scene in declared order whose kind
/// and conditions match, and knows every condition of the vocabulary; the day's events
/// (<method>OcuRush.Engine.Advance.Events</method>) are capped, numbered and each given a scene; and the stock after a plan holds the
/// new lots and the takes (<method>OcuRush.Engine.World.After</method>), and the repair of an earlier choice acts by the status the product
/// holds for its issue (<method>OcuRush.Engine.Advance.RepairOf</method>). It reads only the values it builds, so it runs anywhere the
/// classes are compiled.
Class OcuRush.Test.AdvanceRule Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The words of the two failed-scene texts (<parameter>OcuRush.Engine.Advance.FAILEDTEXT</parameter> and <parameter>NOISSUETEXT</parameter>) are the ruled ones word for word once
/// <method>OcuRush.Engine.Advance.Words</method> has filled their <b>{seconds}</b> slot from the scene time, which is 10 seconds; the texts themselves hold the slot and no digit; a text without the slot is returned as it is.
Method TestTheFailedScenesWordsAreTheRuledOnes()
{
    Set tClass = "OcuRush.Engine.Advance"
    Do $$$AssertEquals($ClassMethod(tClass, "Words", $Parameter(tClass, "FAILEDTEXT")), "The product did not take up this scene's issue within 10 seconds, so the day goes on without it.", "the taken-up text is the ruled one")
    Do $$$AssertEquals($ClassMethod(tClass, "Words", $Parameter(tClass, "NOISSUETEXT")), "The product did not raise this scene's issue within 10 seconds, so the day goes on without it. Play the day's other scenes, then go on to the next day.", "the raise text is the ruled one")
    Do $$$AssertEquals($Parameter(tClass, "SCENESECONDS"), 10, "the scene time is 10 seconds")
    Do $$$AssertTrue(($Parameter(tClass, "FAILEDTEXT") [ "{seconds}") && ($Parameter(tClass, "NOISSUETEXT") [ "{seconds}"), "both texts hold the slot")
    Do $$$AssertEquals($ClassMethod(tClass, "Words", $Parameter(tClass, "GONETEXT")), $Parameter(tClass, "GONETEXT"), "a text with no slot is returned as it is")
}

/// A lot as the data API lists it.
ClassMethod Lot(uid As %String, item As %String, location As %String, quantity As %Integer, expires As %String) As %DynamicObject
{
    Return {"uid": (uid), "productId": (item), "siteLocationId": (location), "quantity": (quantity), "expirationDate": (expires)}
}

/// The lot ids of the crossing lots of <var>facts</var>, in order, comma separated.
ClassMethod Crossing(facts As %DynamicObject) As %String
{
    Set tText = ""
    Set tIter = facts.lots.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tLot.lot
    }
    Return tText
}

/// The scene that <var>spec</var> describes, text of <b>id|kind|conditions</b>, the conditions being <b>name:value</b> pairs separated by
/// commas (for <b>option-chosen</b> the text after the colon is the option's id).
ClassMethod Scene(spec As %String) As OcuRush.Content.Scene
{
    Set id = $Piece(spec, "|", 1), kind = $Piece(spec, "|", 2), conditions = $Piece(spec, "|", 3)
    Set tScene = ##class(OcuRush.Content.Scene).%New()
    Set tScene.id = id
    Set tScene.trigger = ##class(OcuRush.Content.Trigger).%New()
    Set tScene.trigger.kind = kind
    For i = 1:1:$Length(conditions, ",") {
        Set tPair = $Piece(conditions, ",", i)
        If tPair = "" Continue
        Set tCondition = ##class(OcuRush.Content.Condition).%New()
        Set tCondition.condition = $Piece(tPair, ":", 1)
        If tCondition.condition = "option-chosen" {
            Set tCondition.option = $Piece(tPair, ":", 2)
        } Else {
            Set tCondition.value = $Piece(tPair, ":", 2)
        }
        Do tScene.trigger.when.Insert(tCondition)
    }
    Return tScene
}

/// A season with the scenes <var>scenes</var> (a $List of scene specs, see <method>Scene</method>) and the cap <var>maxScenes</var>.
ClassMethod Season(maxScenes As %Integer, scenes As %List) As OcuRush.Content.Season
{
    Set tSeason = ##class(OcuRush.Content.Season).%New()
    Set tSeason.id = "rule-season"
    Set tSeason.rules = ##class(OcuRush.Content.Rules).%New()
    Set tSeason.rules.maxScenesPerDay = maxScenes
    For i = 1:1:$ListLength(scenes) {
        Do tSeason.sceneObjects.Insert(..Scene($List(scenes, i)))
    }
    Return tSeason
}

/// A season with the scenes <var>scenes</var> (see <method>Season</method>), whose <b>sceneObjects</b> a test hands to the evaluator.
ClassMethod Scenes(scenes As %List) As OcuRush.Content.Season
{
    Return ..Season(1, scenes)
}

/// A lot crosses the line on a day when it is good on the day before and not good on the day: here December 11 to December 14, so
/// a lot that expires from January 2 to January 4 crosses. An expired lot, a lot short-dated already on December 11 (January 1
/// and before), an empty lot and a lot still good on December 14 do not. The lots form one event whose lead has the most units, then
/// the earliest expiry, then the lowest lot; its days left are counted from the day; with no crossing lot the result is "".
Method TestTheDetectorGroupsTheLotsThatCrossTheLine()
{
    Set tStock = [
        (..Lot("lot-a", "PART1", "LOC-A", 100, "2027-01-02T00:00:00Z")),
        (..Lot("lot-b", "PART1", "LOC-A", 300, "2027-01-04T00:00:00Z")),
        (..Lot("lot-m", "PART2", "LOC-B", 300, "2027-01-03T00:00:00Z")),
        (..Lot("lot-c", "PART6", "LOC-A", 300, "2027-01-03T00:00:00Z")),
        (..Lot("lot-d", "PART3", "LOC-A", 500, "2027-01-05T00:00:00Z")),
        (..Lot("lot-e", "PART3", "LOC-A", 50, "2026-12-20T00:00:00Z")),
        (..Lot("lot-f", "PART3", "LOC-A", 60, "2026-12-30T00:00:00Z")),
        (..Lot("lot-g", "PART4", "LOC-A", 0, "2027-01-03T00:00:00Z")),
        (..Lot("lot-h", "PART5", "LOC-A", 200, "2027-01-01T00:00:00Z"))
    ]
    Set tFacts = ##class(OcuRush.Engine.Expiry).Detect(tStock, "2026-12-11", "2026-12-14")
    Do $$$AssertEquals(..Crossing(tFacts), "lot-c,lot-m,lot-b,lot-a", "the crossing lots, most units first, then the earliest expiry, then the lowest lot; no lot that was already short-dated, expired, empty or still good")
    Do $$$AssertEquals(tFacts.lot _ "|" _ tFacts.item _ "|" _ tFacts.location _ "|" _ tFacts.units _ "|" _ tFacts.expiresOn _ "|" _ tFacts.daysLeft, "lot-c|PART6|LOC-A|300|2027-01-03|20", "the top-level facts are the lead lot's, with the days from the day to its expiry")
    Set tLast = tFacts.lots.%Get(3)
    Do $$$AssertEquals(tLast.lot _ "|" _ tLast.item _ "|" _ tLast.units _ "|" _ tLast.expiresOn _ "|" _ tLast.daysLeft, "lot-a|PART1|100|2027-01-02|19", "each crossing lot lists its own facts")
    Do $$$AssertEquals(tFacts.lots.%Get(2).daysLeft, 21, "a lot that expires 21 days after the day still crosses it")
    Set tNone = [(..Lot("lot-d", "PART3", "LOC-A", 500, "2027-01-05T00:00:00Z")), (..Lot("lot-e", "PART3", "LOC-A", 50, "2026-12-20T00:00:00Z")), (..Lot("lot-g", "PART4", "LOC-A", 0, "2027-01-03T00:00:00Z"))]
    Do $$$AssertEquals(##class(OcuRush.Engine.Expiry).Detect(tNone, "2026-12-11", "2026-12-14"), "", "no crossing lot gives no event")
    Do $$$AssertEquals(##class(OcuRush.Engine.Expiry).Detect(tStock, "2026-12-14", "2026-12-14"), "", "a day with no step in time has no crossing lot")
}

/// The detector names the lead lot's part's next good lot as <method>OcuRush.Engine.Lots.Next</method> gives it on the day, not on the day before:
/// the part <b>PART6</b> has a crossing lead lot, a lot that crosses with fewer units and was still good on the day before, an empty lot, a
/// lot short-dated already, a good lot at another location that expires first and a later good lot. The event's <b>next</b> holds that lot's
/// uid, location, units, expiry date and days left from the day, and the other facts are those of an event with no <b>next</b>; a lead part with no good
/// lot on the day gives facts with no <b>next</b> key and the same other facts.
Method TestTheDetectorNamesTheNextGoodLotOfTheLeadPart()
{
    Set tStock = [
        (..Lot("lot-c", "PART6", "LOC-A", 300, "2027-01-03T00:00:00Z")),
        (..Lot("lot-edge", "PART6", "LOC-A", 50, "2027-01-02T00:00:00Z")),
        (..Lot("lot-empty", "PART6", "LOC-A", 0, "2027-01-08T00:00:00Z")),
        (..Lot("lot-short", "PART6", "LOC-A", 70, "2026-12-30T00:00:00Z")),
        (..Lot("lot-near", "PART6", "LOC-B", 40, "2027-01-10T00:00:00Z")),
        (..Lot("lot-later", "PART6", "LOC-A", 900, "2027-02-01T00:00:00Z")),
        (..Lot("lot-other", "PART7", "LOC-A", 10, "2027-01-06T00:00:00Z"))
    ]
    Set tFacts = ##class(OcuRush.Engine.Expiry).Detect(tStock, "2026-12-11", "2026-12-14")
    Do $$$AssertEquals(..Crossing(tFacts), "lot-c,lot-edge", "the lot that crosses and the one that crosses with fewer units")
    Do $$$AssertEquals(tFacts.item _ "|" _ tFacts.lot, "PART6|lot-c", "the lead is the lot with the most units")
    If '$$$AssertTrue($IsObject(tFacts.%Get("next")), "the lead part has a next good lot") Return
    Set tWanted = ##class(OcuRush.Engine.Lots).Next(tStock, "PART6", "2026-12-14")
    Do $$$AssertEquals(tWanted.uid, "lot-near", "the rule's next lot is the good lot that expires first, at another location")
    Do $$$AssertEquals(tFacts.next.%ToJSON(), {"lot": (tWanted.uid), "location": (tWanted.siteLocationId), "units": (+tWanted.quantity), "expiresOn": ($Extract(tWanted.expirationDate, 1, 10)), "daysLeft": 27}.%ToJSON(), "next holds the rule's lot with its location, units, expiry date and days left from the day")
    Set tBare = [(..Lot("lot-c", "PART6", "LOC-A", 300, "2027-01-03T00:00:00Z")), (..Lot("lot-empty", "PART6", "LOC-A", 0, "2027-01-08T00:00:00Z")), (..Lot("lot-short", "PART6", "LOC-A", 70, "2026-12-30T00:00:00Z"))]
    Set tNone = ##class(OcuRush.Engine.Expiry).Detect(tBare, "2026-12-11", "2026-12-14")
    If '$$$AssertTrue($IsObject(tNone), "a part with no good lot still has its event") Return
    Do $$$AssertNotTrue(tNone.%IsDefined("next"), "but the facts have no next key")
    Do $$$AssertEquals(tNone.item _ "|" _ tNone.lot _ "|" _ tNone.location _ "|" _ tNone.units _ "|" _ tNone.expiresOn _ "|" _ tNone.daysLeft _ "|" _ tNone.lots.%Size(), tFacts.item _ "|" _ tFacts.lot _ "|" _ tFacts.location _ "|" _ tFacts.units _ "|" _ tFacts.expiresOn _ "|" _ tFacts.daysLeft _ "|1", "the other facts are the lead lot's as before")
}

/// A slip as <b>Plan</b> makes it, for the supplier detector: the truck <var>uid</var> of <var>units</var> units due at <var>eta</var>.
ClassMethod Slip(uid As %String, units As %Integer, eta As %String) As %DynamicObject
{
    Return {"uid": (uid), "supplierId": "SUP-A", "supplier": "Alpha", "eta": (eta), "updatedEta": ($Extract(eta, 1, 8) _ ($Extract(eta, 9, 10) + 1) _ $Extract(eta, 11, *)), "units": (units), "value": 60, "onTime": 3, "delivered": 5}
}

/// The supplier detector turns the day's slips into one event whose lead is the truck with the most at stake: the most units, then the earliest estimate, then the lowest uid. The
/// event's top-level facts are the lead's (<b>truck</b> for its uid, with the supplier, the estimate and new time, the units and the share that decided it), and <b>trucks</b>
/// lists every slipped truck in the same order, the lead first, each with the same facts. One slip is the event's lead and only truck; no slip gives "".
Method TestTheSupplierDetectorLeadsWithTheTruckWithTheMostAtStake()
{
    Set tSlips = [
        (..Slip("T-B", 100, "2026-12-15T09:00:00Z")),
        (..Slip("T-A", 300, "2026-12-16T09:00:00Z")),
        (..Slip("T-D", 300, "2026-12-15T09:00:00Z")),
        (..Slip("T-C", 300, "2026-12-15T09:00:00Z")),
        (..Slip("T-E", 50, "2026-12-14T09:00:00Z"))
    ]
    Set tFacts = ##class(OcuRush.Engine.LateTrucks).Detect(tSlips)
    If '$$$AssertTrue($IsObject(tFacts), "several slips give an event") Return
    Set tOrder = "", tIter = tFacts.trucks.%GetIterator()
    While tIter.%GetNext(, .tTruck) {
        Set tOrder = tOrder _ $Select(tOrder = "": "", 1: ",") _ tTruck.truck
    }
    Do $$$AssertEquals(tOrder, "T-C,T-D,T-A,T-B,T-E", "the trucks are listed with the most units first, then the earliest estimate, then the lowest uid")
    Do $$$AssertEquals(tFacts.truck _ "|" _ tFacts.units _ "|" _ tFacts.eta _ "|" _ tFacts.updatedEta, "T-C|300|2026-12-15T09:00:00Z|2026-12-16T09:00:00Z", "the top level is the lead's")
    Do $$$AssertEquals(tFacts.supplierId _ "|" _ tFacts.supplier _ "|" _ tFacts.value _ "|" _ tFacts.onTime _ "|" _ tFacts.delivered, "SUP-A|Alpha|60|3|5", "with its supplier and the share that decided it")
    Set tDiffer = 0, tIter = tFacts.trucks.%Get(0).%GetIterator()
    While tIter.%GetNext(.tKey, .tValue) {
        If tFacts.%Get(tKey) '= tValue Set tDiffer = tDiffer + 1
    }
    Do $$$AssertEquals(tDiffer, 0, "every fact of the first truck of the list is a fact of the top level")
    Set tOne = ##class(OcuRush.Engine.LateTrucks).Detect([(..Slip("T-ONLY", 7, "2026-12-15T09:00:00Z"))])
    Do $$$AssertEquals(tOne.truck _ "|" _ tOne.trucks.%Size() _ "|" _ tOne.trucks.%Get(0).truck, "T-ONLY|1|T-ONLY", "one slip is the lead and the only truck")
    Do $$$AssertEquals(##class(OcuRush.Engine.LateTrucks).Detect([]), "", "no slip gives no event")
}

/// The first scene in declared order whose kind matches and whose conditions all hold is chosen: a condition holds at its value
/// (inclusive bounds), a scene of another kind is passed over, a scene with no condition matches every event of its kind, and no
/// match gives "".
Method TestTheFirstMatchingSceneInDeclaredOrderIsChosen()
{
    Set tScenes = ..Scenes($ListBuild("s-big|expiry|units-at-least:1000", "s-late|expiry|day-at-least:2,day-at-most:3", "s-soon|expiry|days-left-at-most:5", "s-any|expiry|", "s-sup|supplier|"))
    Set tChoose = "OcuRush.Engine.Scenes"
    Do $$$AssertEquals($ClassMethod(tChoose, "Choose", "expiry", {"units": 1000, "daysLeft": 20}, 1, tScenes.sceneObjects), "s-big", "units at the value hold")
    Do $$$AssertEquals($ClassMethod(tChoose, "Choose", "expiry", {"units": 999, "daysLeft": 20}, 1, tScenes.sceneObjects), "s-any", "units below the value do not; the unconditional scene of the kind matches")
    Do $$$AssertEquals($ClassMethod(tChoose, "Choose", "expiry", {"units": 999, "daysLeft": 20}, 2, tScenes.sceneObjects), "s-late", "day 2 is inside day-at-least 2")
    Do $$$AssertEquals($ClassMethod(tChoose, "Choose", "expiry", {"units": 999, "daysLeft": 20}, 3, tScenes.sceneObjects), "s-late", "day 3 is inside day-at-most 3")
    Do $$$AssertEquals($ClassMethod(tChoose, "Choose", "expiry", {"units": 999, "daysLeft": 20}, 4, tScenes.sceneObjects), "s-any", "day 4 is past day-at-most 3")
    Do $$$AssertEquals($ClassMethod(tChoose, "Choose", "expiry", {"units": 10, "daysLeft": 5}, 1, tScenes.sceneObjects), "s-soon", "days left at the value hold")
    Do $$$AssertEquals($ClassMethod(tChoose, "Choose", "expiry", {"units": 10, "daysLeft": 6}, 1, tScenes.sceneObjects), "s-any", "days left above the value do not")
    Do $$$AssertEquals($ClassMethod(tChoose, "Choose", "supplier", {}, 1, tScenes.sceneObjects), "s-sup", "a scene of another kind is chosen for its own kind")
    Do $$$AssertEquals($ClassMethod(tChoose, "Choose", "humidity", {}, 1, tScenes.sceneObjects), "", "no scene of the kind gives none")
    Set tFirst = ..Scenes($ListBuild("s-any|expiry|", "s-big|expiry|units-at-least:1000"))
    Do $$$AssertEquals($ClassMethod(tChoose, "Choose", "expiry", {"units": 5000}, 1, tFirst.sceneObjects), "s-any", "the first match in declared order wins, though a later scene matches too")
    Set tNone = ..Scenes($ListBuild("s-big|expiry|units-at-least:1000"))
    Do $$$AssertEquals($ClassMethod(tChoose, "Choose", "expiry", {"units": 10}, 1, tNone.sceneObjects), "", "when no scene matches, the result is empty")
}

/// Every condition of the vocabulary holds at the edge of its value and fails just past it, so the evaluator knows each one; the
/// table below names each, a condition of the vocabulary that it lacks fails here, and a condition the evaluator does not know does
/// not hold.
Method TestEveryConditionOfTheVocabularyIsEvaluated()
{
    Set tTable = {
        "day-at-least": {"value": 3, "holds": {"day": 3}, "fails": {"day": 2}},
        "day-at-most": {"value": 3, "holds": {"day": 3}, "fails": {"day": 4}},
        "units-at-least": {"value": 50, "holds": {"units": 50}, "fails": {"units": 49}},
        "days-left-at-most": {"value": 10, "holds": {"daysLeft": 10}, "fails": {"daysLeft": 11}},
        "option-chosen": {"value": "x", "holds": {"chosen": {"x": 1}}, "fails": {"chosen": {}}}
    }
    Set tConditions = ##class(OcuRush.Content.Vocabulary).Get().conditions
    Do $$$AssertEquals(tConditions.%Size(), 5, "the vocabulary lists 5 conditions")
    Set tIter = tConditions.%GetIterator()
    While tIter.%GetNext(.tName) {
        Do $$$AssertTrue(tTable.%IsDefined(tName), "the table names the condition " _ tName)
        If 'tTable.%IsDefined(tName) Continue
        Set tCase = tTable.%Get(tName)
        Set tScenes = ..Scenes($ListBuild("s-" _ tName _ "|expiry|" _ tName _ ":" _ tCase.value))
        Set tHolds = {"units": 0, "daysLeft": 99}, tFails = {"units": 0, "daysLeft": 99}
        Set tDay = 1, tFailDay = 1, tHoldsChosen = "", tFailsChosen = ""
        Set tPart = tCase.holds.%GetIterator()
        While tPart.%GetNext(.tKey, .tValue) {
            If tKey = "day" {
                Set tDay = tValue
            } ElseIf tKey = "chosen" {
                Set tHoldsChosen = tValue
            } Else {
                Do tHolds.%Set(tKey, tValue)
            }
        }
        Set tPart = tCase.fails.%GetIterator()
        While tPart.%GetNext(.tKey, .tValue) {
            If tKey = "day" {
                Set tFailDay = tValue
            } ElseIf tKey = "chosen" {
                Set tFailsChosen = tValue
            } Else {
                Do tFails.%Set(tKey, tValue)
            }
        }
        Do $$$AssertEquals(##class(OcuRush.Engine.Scenes).Choose("expiry", tHolds, tDay, tScenes.sceneObjects, tHoldsChosen), "s-" _ tName, tName _ " holds at its value")
        Do $$$AssertEquals(##class(OcuRush.Engine.Scenes).Choose("expiry", tFails, tFailDay, tScenes.sceneObjects, tFailsChosen), "", tName _ " fails just past its value")
    }
    Set tGated = ..Scenes($ListBuild("s-gated|expiry|option-chosen:x"))
    Do $$$AssertEquals(##class(OcuRush.Engine.Scenes).Choose("expiry", {}, 1, tGated.sceneObjects, ""), "", "option-chosen never holds with no earlier choices (an empty string)")
    Do $$$AssertEquals(##class(OcuRush.Engine.Scenes).Choose("expiry", {}, 1, tGated.sceneObjects), "", "option-chosen never holds when the choices are left out")
    Do $$$AssertEquals(##class(OcuRush.Engine.Scenes).Choose("expiry", {}, 1, tGated.sceneObjects, {"y": 1}), "", "option-chosen does not hold for another option")
    Set tUnknown = ..Scenes($ListBuild("s-unknown|expiry|no-such-condition:1"))
    Do $$$AssertEquals(##class(OcuRush.Engine.Scenes).Choose("expiry", {"units": 1}, 1, tUnknown.sceneObjects), "", "an unknown condition does not hold")
}

/// At most <b>maxScenesPerDay</b> candidates are kept, in the vocabulary's order of kinds (supplier before expiry), each event gets
/// the uid <b>OCR-&lt;run&gt;-D&lt;day&gt;-&lt;kind&gt;-&lt;n&gt;</b> with <b>n</b> counting from 1 in each kind and the id of its scene, and a candidate
/// that no scene matches is an error that names the event's uid.
Method TestTheDaysEventsAreCappedAndEachHasAScene()
{
    Set tScenes = $ListBuild("s-exp|expiry|", "s-sup|supplier|")
    Set tCandidates = [{"kind": "expiry", "facts": {"units": 5}}, {"kind": "supplier", "facts": {}}]
    Set tSC = ##class(OcuRush.Engine.Advance).Events(7, 2, tCandidates, ..Season(1, tScenes), .tEvents)
    Do $$$AssertStatusOK(tSC, "the events are made")
    Do $$$AssertEquals(tEvents.%Size(), 1, "two candidates with a limit of 1 keep one")
    Do $$$AssertEquals(tEvents.%Get(0).uid _ "|" _ tEvents.%Get(0).kind _ "|" _ tEvents.%Get(0).scene, "OCR-7-D2-supplier-1|supplier|s-sup", "the one kept is the first in the vocabulary's order, with its uid and scene")
    Set tSC = ##class(OcuRush.Engine.Advance).Events(7, 2, tCandidates, ..Season(2, tScenes), .tEvents)
    Do $$$AssertEquals(tEvents.%Size(), 2, "a limit of 2 keeps both")
    Do $$$AssertEquals(tEvents.%Get(1).uid _ "|" _ tEvents.%Get(1).scene _ "|" _ tEvents.%Get(1).facts.units, "OCR-7-D2-expiry-1|s-exp|5", "the second event carries its facts and the scene of its kind")
    Set tTwo = [{"kind": "expiry", "facts": {"units": 5}}, {"kind": "expiry", "facts": {"units": 6}}]
    Set tSC = ##class(OcuRush.Engine.Advance).Events(7, 2, tTwo, ..Season(3, tScenes), .tEvents)
    Do $$$AssertEquals(tEvents.%Get(0).uid _ "," _ tEvents.%Get(1).uid, "OCR-7-D2-expiry-1,OCR-7-D2-expiry-2", "the number counts from 1 in each kind")
    Set tSC = ##class(OcuRush.Engine.Advance).Events(7, 2, [{"kind": "humidity", "facts": {}}], ..Season(3, tScenes), .tEvents)
    Do $$$AssertStatusNotOK(tSC, "an event that no scene matches is an error")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "OCR-7-D2-humidity-1", "the error names the event's uid: " _ $System.Status.GetOneStatusText(tSC))
    Set tEvents = ["not yet made"]
    Set tSC = ##class(OcuRush.Engine.Advance).Events(7, 2, [], ..Season(3, tScenes), .tEvents)
    Do $$$AssertStatusOK(tSC, "no candidate is no error")
    Do $$$AssertEquals(tEvents.%Size(), 0, "no candidate, no event")
}

/// The day's events choose with the earlier choices they are given: a scene gated on <b>option-chosen</b> is the one an event becomes when the choices hold the
/// option, and without them (or with other choices) the next matching scene is.
Method TestTheDaysEventsAreChosenWithTheEarlierChoices()
{
    Set tScenes = $ListBuild("s-gated|expiry|option-chosen:x", "s-plain|expiry|")
    Set tCandidates = [{"kind": "expiry", "facts": {"units": 5}}]
    Set tSeason = ..Season(1, tScenes)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Events(7, 3, tCandidates, tSeason, .tEvents, {"x": 1}), "events are made with the choice")
    Do $$$AssertEquals(tEvents.%Get(0).scene, "s-gated", "the gated scene is chosen when the option was chosen")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Events(7, 3, tCandidates, tSeason, .tEvents), "events are made without choices")
    Do $$$AssertEquals(tEvents.%Get(0).scene, "s-plain", "the next matching scene is chosen when no choice is given")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Advance).Events(7, 3, tCandidates, tSeason, .tEvents, {"y": 1}), "events are made with another choice")
    Do $$$AssertEquals(tEvents.%Get(0).scene, "s-plain", "the next matching scene is chosen when another option was chosen")
}

/// The stock after a plan is a copy of the stock read, with the plan's new lots appended (<b>Build</b> appends the new lots to the
/// stock it is given) and, for each lot the plan takes from, the quantity after the take; a lot the plan leaves alone is as it was,
/// and the quantities of the stock that was read are kept.
Method TestTheStockAfterThePlanHoldsTheNewLotsAndTheTakes()
{
    Set tShipments = [{"status": "Shipped", "estimatedTimeOfArrival": "2026-12-14T09:00:00Z", "destinationLocationId": "LOC-A", "lineItems": [{"productId": "PARTX", "quantityShipped": 9}]}]
    Set tStock = [(..Lot("kit-1", "PARTX", "LOC-A", 5, "2027-01-10T00:00:00Z")), (..Lot("kit-2", "PARTW", "LOC-A", 8, "2027-01-10T00:00:00Z"))]
    Set tDemand = [{"locationId": "LOC-A", "productId": "PROD1", "startDate": "2026-12-01T09:00:00Z", "timeFrameDays": 30, "quantity": 120}]
    Set tBom = [{"productId": "PROD1", "itemId": "PARTX", "isAlternate": 0, "quantity": 1}]
    Set tPlan = ##class(OcuRush.Engine.World).Build(7, 1, "2026-12-14", "2026-12-11", "2026-12-11", tShipments, tDemand, tBom, tStock)
    Do $$$AssertEquals(tPlan.packing.%Get(0).takes.%ToJSON(), "[{""uid"":""kit-1"",""before"":5,""after"":0},{""uid"":""OCR-7-D1-lot-1"",""before"":9,""after"":2}]", "the plan takes the kit lot, then the new one")
    Set tAfter = ##class(OcuRush.Engine.World).After(tStock, tPlan)
    Set tText = ""
    Set tIter = tAfter.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        Set tText = tText _ tLot.uid _ "=" _ tLot.quantity _ ";"
    }
    Do $$$AssertEquals(tText, "kit-1=0;kit-2=8;OCR-7-D1-lot-1=2;", "the stock after holds the new lot, each take's quantity after it, and a lot the plan leaves alone as it was")
    Do $$$AssertEquals(tStock.%Get(0).quantity _ "|" _ tStock.%Get(2).quantity, "5|9", "the stock that was read keeps its quantities")
}

/// What the repair does for a decision in <b>actionError</b>, by the status the product holds for its issue: <b>report</b> for <b>workflow action
/// triggered</b> (in any letter case), <b>mark</b> for <b>closed</b> (the product is not called: a report on a closed issue blocks for 25 seconds
/// and fails), and nothing ("") for <b>workflow action error</b>, <b>workflow</b>, <b>open</b> and no status at all.
Method TestTheRepairOfEachCachedIssueStatus()
{
    Set tClass = "OcuRush.Engine.Advance"
    Do $$$AssertEquals($ClassMethod(tClass, "RepairOf", "workflow action triggered"), "report", "an issue the product still waits to hear about is reported")
    Do $$$AssertEquals($ClassMethod(tClass, "RepairOf", "Workflow Action Triggered"), "report", "in any letter case")
    Do $$$AssertEquals($ClassMethod(tClass, "RepairOf", "closed"), "mark", "a closed issue is only marked repaired")
    Do $$$AssertEquals($ClassMethod(tClass, "RepairOf", "Closed"), "mark", "in any letter case")
    Do $$$AssertEquals($ClassMethod(tClass, "RepairOf", "workflow action error"), "", "an issue in workflow action error is left alone")
    Do $$$AssertEquals($ClassMethod(tClass, "RepairOf", "workflow"), "", "so is one at workflow")
    Do $$$AssertEquals($ClassMethod(tClass, "RepairOf", "open"), "", "one that is open")
    Do $$$AssertEquals($ClassMethod(tClass, "RepairOf", ""), "", "and one with no status")
}

}
