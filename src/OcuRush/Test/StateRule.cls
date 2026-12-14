/// Pins the written contract of the state (<class>OcuRush.Engine.State</class>, AD-9) without a running game: the phase rules of
/// <method>OcuRush.Engine.State.Phase</method>; the shape file <b>tests/contract/state-shape.json</b>, as the install copied it, uses only
/// keywords that <class>OcuRush.Test.Shape</class> applies and carries the enum values of AD-9, AD-2 and AD-3; a state that fits the shape has
/// no fault; every key of a full state is required at its level; and each kind of misfit (a missing key, a wrong type, a value outside its enum, an array item that misfits, a
/// <b>null</b> where none is allowed, a keyword nothing applies) is named with its JSON path. It reads only the shape file, from the
/// install's root, so it needs an installed instance and no game.
Class OcuRush.Test.StateRule Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// A state at day 0, as the engine answers it.
ClassMethod DayZero() As %DynamicObject
{
    Return {"seat": null, "game": {"season": "fixture-3day", "day": 0, "date": "2026-12-11", "phase": "dayStart"}, "scenes": [], "board": null, "result": null, "weather": null, "overnight": null, "dashboard": null}
}

/// A state with one ready scene, as the engine answers it on day 1, except that its <b>overnight</b> holds one consequence, as only a later day's can, so that every
/// key of the contract is present.
ClassMethod ReadyScene() As %DynamicObject
{
    Set tState = ..DayZero()
    Set tState.game = {"season": "fixture-3day", "day": 1, "date": "2026-12-14", "phase": "scenes"}
    Set tCall = {"method": "GET", "path": "/api/SC/scdata/v1/products/PART010", "status": 200, "ms": 6.2}
    Do tState.scenes.%Push({"id": "OCR-1-D1-expiry-1", "kind": "expiry", "status": "ready", "message": "", "art": "short-dated-shelf", "mood": "urgent",
        "text": {"situation": "A lot expires soon.", "stakes": "It may be lost.", "recommendation": "Mark it down."},
        "options": [{"id": "whole-lot-markdown", "letter": "A", "label": "Mark it down"}, {"id": "whole-lot-donate", "letter": "B", "label": "Donate it"}],
        "decision": {"status": null, "productStatus": null, "outcome": null, "option": null},
        "real": {"issue": {"uid": "u-1", "status": "workflow", "kpi": "OcuRushExpiry"}, "kpi": {"name": "OcuRushExpiry", "value": 1, "watchingThreshold": 0, "warningThreshold": 1},
            "figures": [{"slot": "units", "label": "Units in the lot", "value": 1804, "text": "1,804", "source": {"method": "GET", "path": "/api/SC/scdata/v1/productinventories/LOT-1", "field": "quantity"}}, {"slot": "date", "label": "Game date", "value": "2026-12-14", "text": "December 14, 2026", "source": {"rule": "the game date", "from": []}}],
            "rules": [{"id": "good-stock", "text": "A lot is good stock while it expires more than 21 days after the game date."}, {"id": "expiring-lot", "text": "The scene is about the largest lot that stopped being good stock on this game day."}],
            "calls": [(tCall)], "dayCalls": [], "weather": null}})
    Set tState.weather = {"date": "2026-12-14", "peakHumidity": 93, "threshold": 88, "damp": true, "mode": "recorded", "source": "https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly", "fetchedAt": "2026-12-06T10:57:29Z", "peakAt": "2026-12-07T05:00:00Z", "fallback": null, "text": null}
    Set tState.overnight = {"day": 1, "date": "2026-12-14", "consequences": [{"scene": "OCR-1-D0-expiry-1", "option": "whole-lot-keep", "verb": "write-off-lot", "decidedOn": "2026-12-13", "text": "Lot LOT-1 was written off overnight.",
        "figures": [{"slot": "units", "value": 902, "text": "902", "source": {"rule": "the units the later effect took off the lot", "from": []}}], "ledger": ["OCR-1-D0-expiry-1-later1-L1"]}]}
    Return tState
}

/// Every rule of <method>OcuRush.Engine.State.Phase</method>, and an unknown game status as an error that names it.
Method TestThePhaseOfEachGameAndSceneState()
{
    Set tClass = "OcuRush.Engine.State"
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "resetting", 1, 3, $ListBuild("ready")), "resetting", "a game being reset is resetting, whatever its scenes")
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "ready", 0, 3, ""), "dayStart", "a game at day 0 is dayStart")
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "raising", 1, 3, $ListBuild("raising")), "dayStart", "a day being raised is dayStart")
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "open", 1, 3, $ListBuild("raised")), "dayStart", "an open day with a raised scene is dayStart")
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "open", 1, 3, $ListBuild("raising")), "dayStart", "an open day with a raising scene is dayStart")
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "open", 1, 3, $ListBuild("ready", "raised")), "dayStart", "a scene still raised keeps the day at dayStart beside a ready one")
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "open", 1, 3, $ListBuild("ready")), "scenes", "an open day with a ready scene is scenes")
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "open", 3, 3, $ListBuild("failed", "ready")), "scenes", "a ready scene makes scenes also on the last day")
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "open", 1, 3, $ListBuild("failed")), "outcome", "an open day whose every scene failed is outcome before the last day")
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "open", 1, 3, ""), "outcome", "an open day with no scene is outcome before the last day")
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "open", 3, 3, $ListBuild("failed")), "seasonEnd", "an open last day whose every scene failed is seasonEnd")
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "open", 3, 3, ""), "seasonEnd", "an open last day with no scene is seasonEnd")
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "open", 1, 3, $ListBuild("applied")), "outcome", "an open day whose every scene is applied is outcome before the last day")
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "open", 1, 3, $ListBuild("applied", "failed")), "outcome", "applied and failed scenes together are outcome")
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "open", 3, 3, $ListBuild("applied")), "seasonEnd", "an open last day whose every scene is applied is seasonEnd")
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "open", 1, 3, $ListBuild("applied", "ready")), "scenes", "a ready scene beside an applied one is scenes")
    Do $$$AssertEquals($ClassMethod(tClass, "Phase", "open", 1, 3, $ListBuild("applied", "raised")), "dayStart", "a raised scene beside an applied one is dayStart")
    Set tText = ""
    Try {
        Do $ClassMethod(tClass, "Phase", "closed", 1, 3, "")
    } Catch ex {
        Set tText = $System.Status.GetErrorText(ex.AsStatus())
    }
    Do $$$AssertTrue(tText [ "'closed'", "an unknown game status is an error that names it: " _ tText)
}

/// The file parses, has no keyword that nothing applies, requires exactly the top-level keys, and holds the enum values of the
/// architecture: the six phases (AD-9), the three event kinds (AD-2) and the decision's statuses (AD-3).
Method TestTheShapeFileUsesOnlyCheckedKeywordsAndTheArchitecturesEnums()
{
    Set tSC = ##class(OcuRush.Test.Shape).LoadState(.tSchema)
    Do $$$AssertStatusOK(tSC, "the shape file is in the install and parses")
    If $$$ISERR(tSC) Return
    Do ##class(OcuRush.Test.Shape).Check({}, tSchema, .tFaults)
    Set tKeyword = ""
    Set tIter = tFaults.%GetIterator()
    While tIter.%GetNext(, .tFault) {
        If tFault [ "keyword" Set tKeyword = tKeyword _ tFault _ " "
    }
    Do $$$AssertEquals(tKeyword, "", "the file uses no keyword the checker does not apply")
    Do $$$AssertEquals(tSchema.required.%ToJSON(), "[""seat"",""game"",""scenes"",""board"",""result"",""weather"",""overnight"",""dashboard""]", "the top level requires seat, game, scenes, board, result, weather, overnight and dashboard")
    Do $$$AssertEquals(tSchema.properties.weather.type.%ToJSON() _ tSchema.properties.weather.required.%ToJSON(), "[""object"",""null""][""date"",""peakHumidity"",""threshold"",""damp"",""mode"",""source"",""fetchedAt"",""peakAt"",""fallback"",""text""]", "the weather is an object or null with its ten members")
    Do $$$AssertEquals(tSchema.properties.scenes.items.properties.real.properties.weather.type.%ToJSON() _ tSchema.properties.scenes.items.properties.real.properties.weather.required.%ToJSON(), "[""object"",""null""][""mode"",""fetchedAt"",""source"",""peakAt"",""fallback""]", "a scene's real weather is an object or null with its five members")
    Set tReal = tSchema.properties.scenes.items.properties.real
    Do $$$AssertEquals(tReal.required.%ToJSON(), "[""issue"",""kpi"",""figures"",""rules"",""calls"",""dayCalls"",""weather""]", "a scene's real block requires its seven members, the game rules among them")
    Do $$$AssertEquals(tReal.properties.figures.items.required.%ToJSON(), "[""slot"",""label"",""value"",""text"",""source""]", "a figure of real requires its label")
    Do $$$AssertTrue(tReal.properties.figures.items.properties.%IsDefined("asOf") && (tReal.properties.figures.items.required.%ToJSON() '[ "asOf"), "a figure's asOf is described and not required")
    Do $$$AssertTrue(tReal.properties.kpi.properties.%IsDefined("asOf") && (tReal.properties.kpi.required.%ToJSON() '[ "asOf"), "the KPI's asOf is described and not required")
    Do $$$AssertEquals(tReal.properties.rules.items.required.%ToJSON(), "[""id"",""text""]", "a game rule is its id and its text")
    Do $$$AssertEquals(tSchema.properties.game.properties.phase.enum.%ToJSON(), "[""queue"",""dayStart"",""scenes"",""outcome"",""seasonEnd"",""resetting""]", "the phases are AD-9's six")
    Set tScene = tSchema.properties.scenes.items
    Do $$$AssertEquals(tScene.properties.kind.enum.%ToJSON(), "[""supplier"",""expiry"",""humidity""]", "the kinds are supplier, expiry and humidity")
    Do $$$AssertEquals(tScene.properties.status.enum.%ToJSON(), "[""raising"",""raised"",""ready"",""applied"",""failed""]", "the scene statuses are the four of AD-16 and applied (AD-3)")
    Do $$$AssertEquals(tScene.properties.options.items.properties.letter.enum.%ToJSON(), "[""A"",""B"",""C""]", "the letters are A to C")
    Set tDecision = tScene.properties.decision
    Do $$$AssertEquals(tDecision.properties.status.enum.%ToJSON(), "[""pending"",""applied"",""failed"",null]", "the decision's statuses are AD-3's, and null")
    Do $$$AssertEquals(tDecision.properties.productStatus.enum.%ToJSON(), "[""awaiting"",""confirmed"",""actionError"",""repaired"",null]", "the product statuses are AD-3's, and null")
    Do $$$AssertEquals(tDecision.required.%ToJSON(), "[""status"",""productStatus"",""outcome"",""option""]", "the decision requires its four members, the chosen option among them")
    Do $$$AssertEquals(tDecision.properties.option.type.%ToJSON() _ tDecision.properties.option.required.%ToJSON() _ tDecision.properties.option.properties.letter.enum.%ToJSON(), "[""object"",""null""][""id"",""letter""][""A"",""B"",""C""]", "the option is an object or null with an id and a letter from A to C")
}

/// A literal state at day 0 and a literal state with a ready scene, as the engine answers them, have no fault against the file.
Method TestAStateThatFitsTheShapeHasNoFault()
{
    $$$ThrowOnError(##class(OcuRush.Test.Shape).LoadState(.tSchema))
    Do $$$AssertEquals(##class(OcuRush.Test.Shape).Check(..DayZero(), tSchema, .tFaults), 0, "the day-0 state fits: " _ tFaults.%ToJSON())
    Do $$$AssertEquals(##class(OcuRush.Test.Shape).Check(..ReadyScene(), tSchema, .tFaults), 0, "the ready-scene state fits: " _ tFaults.%ToJSON())
    Set tScene = ..ReadyScene()
    Do tScene.scenes.%Get(0).%Set("art", "", "null")
    Do tScene.scenes.%Get(0).%Set("options", "", "null")
    Do $$$AssertEquals(##class(OcuRush.Test.Shape).Check(tScene, tSchema, .tFaults), 0, "a scene with no view yet fits: " _ tFaults.%ToJSON())
}

/// Every key of a full state, at every level, is one the file requires: the ready-scene state with a day call, without any one of its keys,
/// has exactly one fault, which names that key at its path. A figure's <b>source</b> is not looked into: the file does not list its keys.
Method TestEveryKeyOfAFullStateIsRequired()
{
    $$$ThrowOnError(##class(OcuRush.Test.Shape).LoadState(.tSchema))
    Set tState = ..ReadyScene()
    Do tState.scenes.%Get(0).real.dayCalls.%Push({"method": "POST", "path": "/api/SC/scbi/v1/kpiissues", "status": 200, "ms": 9.5})
    Set tTried = 0
    Do ..EachKeyRequired(tState, tState, "$", tSchema, .tTried)
    Do $$$AssertEquals(tTried, 95, "every key of the state was taken out once")
}

/// Takes each key of <var>node</var>, the object or array at <var>path</var> in <var>root</var>, out in turn, asserts that <var>root</var> then
/// has one fault and that it names the key at its path, and puts the key back; then does the same inside each object and array the node
/// holds, except a figure's <b>source</b>. <var>tried</var> counts the keys taken out.
Method EachKeyRequired(root As %DynamicObject, node As %DynamicAbstractObject, path As %String, schema As %DynamicObject, ByRef tried As %Integer)
{
    If node.%IsA("%Library.DynamicArray") {
        Set tIter = node.%GetIterator()
        While tIter.%GetNext(.tIndex, .tItem) {
            If $IsObject(tItem) Do ..EachKeyRequired(root, tItem, path _ "[" _ tIndex _ "]", schema, .tried)
        }
        Return
    }
    Set tKeys = "", tIter = node.%GetIterator()
    While tIter.%GetNext(.tKey) {
        Set tKeys = tKeys _ $ListBuild(tKey)
    }
    For i = 1:1:$ListLength(tKeys) {
        Set tKey = $List(tKeys, i), tType = node.%GetTypeOf(tKey), tValue = node.%Get(tKey)
        Do node.%Remove(tKey)
        Set tCount = ##class(OcuRush.Test.Shape).Check(root, schema, .tFaults)
        Do $$$AssertTrue((tCount = 1) && (tFaults.%Get(0) = (path _ ": the key '" _ tKey _ "' is missing.")), "without " _ path _ "." _ tKey _ " the state has that one fault: " _ tFaults.%ToJSON())
        If tType = "null" {
            Do node.%Set(tKey, "", "null")
        } ElseIf (tType = "number") || (tType = "boolean") {
            Do node.%Set(tKey, tValue, tType)
        } Else {
            Do node.%Set(tKey, tValue)
        }
        Set tried = tried + 1
        If $IsObject(tValue) && (tKey '= "source") Do ..EachKeyRequired(root, tValue, path _ "." _ tKey, schema, .tried)
    }
}

/// One misfit of each kind is one fault that names its JSON path: a missing key, a wrong type, a value outside its enum, an array
/// item that misfits, a null where none is allowed, and a keyword in a schema that nothing applies.
Method TestEachMisfitIsNamedWithItsPath()
{
    $$$ThrowOnError(##class(OcuRush.Test.Shape).LoadState(.tSchema))
    Set tState = ..ReadyScene()
    Do tState.scenes.%Get(0).%Remove("decision")
    Do $$$AssertEquals(##class(OcuRush.Test.Shape).Check(tState, tSchema, .tFaults), 1, "a missing key is one fault: " _ tFaults.%ToJSON())
    Do $$$AssertTrue(tFaults.%Get(0) [ "$.scenes[0]: the key 'decision' is missing", "and it names the scene and the key: " _ tFaults.%Get(0))
    Set tState = ..ReadyScene()
    Set tState.game.day = "1"
    Do $$$AssertEquals(##class(OcuRush.Test.Shape).Check(tState, tSchema, .tFaults), 1, "a wrong type is one fault: " _ tFaults.%ToJSON())
    Do $$$AssertTrue(tFaults.%Get(0) [ "$.game.day: expected integer, found string", "and it names the path, the type wanted and the type found: " _ tFaults.%Get(0))
    Set tState = ..ReadyScene()
    Set tState.game.phase = "lobby"
    Do $$$AssertEquals(##class(OcuRush.Test.Shape).Check(tState, tSchema, .tFaults), 1, "a value outside its enum is one fault: " _ tFaults.%ToJSON())
    Do $$$AssertTrue(tFaults.%Get(0) [ "$.game.phase: 'lobby' is not one of queue, dayStart", "and it names the path and the value: " _ tFaults.%Get(0))
    Set tState = ..ReadyScene()
    Set tOption = tState.scenes.%Get(0).options.%Get(1)
    Set tOption.letter = "D"
    Do $$$AssertEquals(##class(OcuRush.Test.Shape).Check(tState, tSchema, .tFaults), 1, "an array item that misfits is one fault: " _ tFaults.%ToJSON())
    Do $$$AssertTrue(tFaults.%Get(0) [ "$.scenes[0].options[1].letter: 'D' is not one of A, B, C", "and it names the index: " _ tFaults.%Get(0))
    Set tState = ..ReadyScene()
    Do tState.scenes.%Get(0).real.kpi.%Set("watchingThreshold", "", "null")
    Do $$$AssertEquals(##class(OcuRush.Test.Shape).Check(tState, tSchema, .tFaults), 1, "a null where none is allowed is one fault: " _ tFaults.%ToJSON())
    Do $$$AssertTrue(tFaults.%Get(0) [ "$.scenes[0].real.kpi.watchingThreshold: expected number, found null", "and it names the path: " _ tFaults.%Get(0))
    Set tOwn = {"type": "object", "properties": {"a": {"type": "string", "additionalProperties": false}}}
    Do $$$AssertEquals(##class(OcuRush.Test.Shape).Check({"a": "x"}, tOwn, .tFaults), 1, "a keyword nothing applies is one fault, in a schema inside a schema: " _ tFaults.%ToJSON())
    Do $$$AssertTrue(tFaults.%Get(0) [ "$.properties.a uses the keyword 'additionalProperties'", "and it names the schema's path: " _ tFaults.%Get(0))
}

}
