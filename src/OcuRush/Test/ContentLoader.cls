/// Pins the content loader (AD-6): the fixture season is accepted with its shape, a season with one of each fault
/// is refused with exactly those faults, each with its file and JSON path, and a season that does not exist is one
/// fault. The faulty season is the XData block <b>Faulty</b>: <b>files</b> maps a path relative to the content
/// folder to the file's content (a string is written as it is, so a file can be invalid JSON; <b>null</b> writes no
/// file; any other value is written as JSON), and <b>faults</b> lists the <b>file</b> and <b>path</b> of every
/// planted fault. The season also holds near misses that must not fault: an object marked literal with a digit in
/// its text, digits in JSON numbers and valid slots. The XData block <b>Shape</b> lists cases (<b>season</b>,
/// <b>files</b>, <b>faults</b>) for the shape, id, date, vocabulary, art list and folder checks, with the files a
/// season folder may also hold (the play-through report, a name that starts with a dot) as near misses, and <b>Windows</b> lists seasons whose scenes carry day
/// conditions, and <b>Entries</b> is a season whose <b>when</b> list holds entries that are not objects. Tests build
/// their scratch folders with <method>NewDir</method>, which removes them afterwards.
Class OcuRush.Test.ContentLoader Extends OcuRush.Test.ScratchCase
{

XData Faulty [ MimeType = application/json ]
{
    {
      "files": {
        "art-ids.json": ["late-truck-bay", "short-dated-shelf"],
        "bad/season.json": {
          "id": "bad",
          "title": "A season { with faults",
          "dayZero": "2026-12-11",
          "days": [
            {"date": "2026-12-14", "label": "Monday 14"},
            {"date": "2026-12-16", "label": "Wednesday {date}"},
            {"date": "2026-12-15", "label": "Tuesday"}
          ],
          "design": {"seed": 1, "idPrefix": "BD"},
          "rules": {"maxScenesPerDay": 1, "score": {"start": 0}},
          "scenes": ["supplier-late", "expiry-first", "broken", "expiry-second", "expiry-missing", ""]
        },
        "bad/scenes/supplier-late.json": {
          "id": "supplier-late",
          "on": {"kind": "supplier"},
          "art": "late-truck-bay",
          "mood": "calm",
          "situation": "A truck due on {date} is late.",
          "stakes": "The shelves {may run short.",
          "recommendation": "Plan around the delay.",
          "options": [
            {"id": "supplier-wait", "label": "Wait for the truck", "outcome": "The truck is expected later.",
             "effects": [{"verb": "sell-lot", "share": 50, "price": 50}]},
            {"id": "supplier-reroute", "label": "Look for another carrier", "outcome": "A new carrier at {depot} is asked.", "literal": true}
          ]
        },
        "bad/scenes/expiry-first.json": {
          "id": "expiry-first",
          "on": {"kind": "expiry", "when": [{"condition": "stock-is-odd", "value": 1}]},
          "art": "short-dated-shelf",
          "mood": "urgent",
          "situation": "{units} units are stored in {warehouse}.",
          "stakes": "That is {value} at cost.",
          "recommendation": "Sell it within 3 days.",
          "options": [
            {"id": "first-a", "label": "Sell it", "outcome": "It is sold.", "shade": "blue",
             "effects": [{"verb": "give-away", "share": 10}]},
            {"id": "first-b", "label": "Write it off", "outcome": "It is removed from stock in 1 step.",
             "effects": [{"verb": "write-off-lot"}]},
            {"id": "first-b", "label": "Keep it", "outcome": "It stays."}
          ]
        },
        "bad/scenes/expiry-second.json": {
          "id": "expiry-second",
          "on": {"kind": "expiry", "when": [{"condition": "units-at-least", "value": 100}]},
          "art": "no-such-art",
          "mood": "tense",
          "situation": "Stock is aging in {item}.",
          "stakes": "It costs {value}.",
          "recommendation": "Act soon}.",
          "options": [
            {"id": "second-a", "label": "Pay 100 now", "outcome": "The bill of 100 is paid.", "literal": true}
          ]
        },
        "bad/scenes/broken.json": "{ this is not json",
        "bad/scenes/stray.json": {"id": "stray"},
        "bad/scenes/.json": {"id": "nameless"}
      },
      "faults": [
        {"file": "bad/season.json", "path": "$.title"},
        {"file": "bad/season.json", "path": "$.days[0].label"},
        {"file": "bad/season.json", "path": "$.days[1].label"},
        {"file": "bad/season.json", "path": "$.days[2].date"},
        {"file": "bad/season.json", "path": "$.rules.maxScenesPerDay"},
        {"file": "bad/season.json", "path": "$.scenes[4]"},
        {"file": "bad/season.json", "path": "$.scenes[5]"},
        {"file": "bad/season.json", "path": "$.scenes"},
        {"file": "bad/scenes/stray.json", "path": "$"},
        {"file": "bad/scenes/.json", "path": "$"},
        {"file": "bad/scenes/broken.json", "path": "$"},
        {"file": "bad/scenes/supplier-late.json", "path": "$.stakes"},
        {"file": "bad/scenes/supplier-late.json", "path": "$.options[0].effects[0].verb"},
        {"file": "bad/scenes/supplier-late.json", "path": "$.options[1].outcome"},
        {"file": "bad/scenes/expiry-first.json", "path": "$.on.when[0].condition"},
        {"file": "bad/scenes/expiry-first.json", "path": "$.situation"},
        {"file": "bad/scenes/expiry-first.json", "path": "$.recommendation"},
        {"file": "bad/scenes/expiry-first.json", "path": "$.options[0].shade"},
        {"file": "bad/scenes/expiry-first.json", "path": "$.options[0].effects[0].verb"},
        {"file": "bad/scenes/expiry-first.json", "path": "$.options[1].outcome"},
        {"file": "bad/scenes/expiry-first.json", "path": "$.options[1].effects[0].share"},
        {"file": "bad/scenes/expiry-first.json", "path": "$.options[2].id"},
        {"file": "bad/scenes/expiry-second.json", "path": "$.art"},
        {"file": "bad/scenes/expiry-second.json", "path": "$.recommendation"},
        {"file": "bad/scenes/expiry-second.json", "path": "$.options"}
      ]
    }
}

XData Shape [ MimeType = application/json ]
{
    {
      "cases": [
        {
          "season": "shape",
          "files": {
            "shape/season.json": {
              "id": "other",
              "title": "A season with shape faults",
              "dayZero": "2026-02-30",
              "days": [{"date": "2026-12-14", "label": "Monday"}],
              "design": {"seed": -1, "idPrefix": "SH"},
              "rules": {"maxScenesPerDay": 3, "score": {"start": 0}},
              "scenes": ["sc-one", "sc-two", "sc-three", "sc-four", "sc-one", "Sc_Upper"]
            },
            "shape/notes.txt": "A stray file.",
            "shape/playthrough.json": {},
            "shape/.keep": "",
            "shape/scenes/notes.txt": "A stray note.",
            "shape/scenes/old/sc-old.json": {},
            "shape/scenes/Sc_Upper.json": {"id": "Sc_Upper"},
            "shape/scenes/sc-four.JSON": {"id": "sc-four"},
            "shape/scenes/sc-one.json": {
              "id": "sc-one",
              "on": {"kind": "expiry"},
              "art": "short-dated-shelf",
              "mood": "grumpy",
              "situation": "Stock ages in {item}.",
              "stakes": 5,
              "options": [
                {"id": "abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcde", "label": "Write it off", "outcome": "It is removed.",
                 "effects": [{"verb": "write-off-lot", "share": 50.5, "price": 50}]},
                {"id": "sc-one-b", "label": "Sell it", "outcome": null,
                 "effects": [{"verb": "sell-lot", "share": 101, "price": 0}]}
              ]
            },
            "shape/scenes/sc-two.json": {
              "id": "sc-wrong",
              "on": {"kind": "weather"},
              "art": "short-dated-shelf",
              "mood": "calm",
              "situation": "Something happened on {date}.",
              "stakes": "It matters.",
              "recommendation": "Decide.",
              "options": [
                {"id": "sc-two-a", "label": "One", "outcome": "Done."},
                {"id": "sc-two-b", "label": "Two", "outcome": "Done."},
                {"id": "sc-two-c", "label": "Three", "outcome": "Done."},
                {"id": "Sc_Two_D", "label": "Four", "outcome": "Done."}
              ]
            },
            "shape/scenes/sc-three.json": {
              "id": "sc-three",
              "on": {"kind": "supplier", "when": [{"condition": "units-at-least", "value": 5}]},
              "art": "late-truck-bay",
              "mood": "calm",
              "situation": "A truck is late on {date}.",
              "stakes": "It matters.",
              "recommendation": "Decide.",
              "options": [
                {"id": "sc-three-a", "label": "Wait", "outcome": "Done."},
                {"id": "sc-three-b", "label": "Reroute", "outcome": "Done."}
              ]
            },
            "shape/scenes/sc-four.json": {
              "id": "sc-four",
              "on": {"kind": "supplier"},
              "art": "late-truck-bay",
              "mood": "calm",
              "situation": "A truck is late on {date}.",
              "stakes": "",
              "recommendation": "Decide.",
              "options": [
                {"id": "sc-three-a", "label": "Wait", "outcome": "Done."},
                {"id": "sc-four-b", "label": "Reroute", "outcome": "Done."}
              ]
            }
          },
          "faults": [
            {"file": "shape/season.json", "path": "$.id"},
            {"file": "shape/season.json", "path": "$.dayZero"},
            {"file": "shape/season.json", "path": "$.design.seed"},
            {"file": "shape/season.json", "path": "$.scenes[4]"},
            {"file": "shape/season.json", "path": "$.scenes[5]"},
            {"file": "shape/notes.txt", "path": "$"},
            {"file": "shape/scenes/notes.txt", "path": "$"},
            {"file": "shape/scenes/old", "path": "$"},
            {"file": "shape/scenes/sc-four.JSON", "path": "$"},
            {"file": "shape/scenes/sc-one.json", "path": "$.recommendation"},
            {"file": "shape/scenes/sc-one.json", "path": "$.stakes"},
            {"file": "shape/scenes/sc-one.json", "path": "$.mood"},
            {"file": "shape/scenes/sc-one.json", "path": "$.options[0].id"},
            {"file": "shape/scenes/sc-one.json", "path": "$.options[0].effects[0].share"},
            {"file": "shape/scenes/sc-one.json", "path": "$.options[0].effects[0].price"},
            {"file": "shape/scenes/sc-one.json", "path": "$.options[1].outcome"},
            {"file": "shape/scenes/sc-one.json", "path": "$.options[1].effects[0].share"},
            {"file": "shape/scenes/sc-one.json", "path": "$.options[1].effects[0].price"},
            {"file": "shape/scenes/sc-two.json", "path": "$.id"},
            {"file": "shape/scenes/sc-two.json", "path": "$.on.kind"},
            {"file": "shape/scenes/sc-two.json", "path": "$.options"},
            {"file": "shape/scenes/sc-two.json", "path": "$.options[3].id"},
            {"file": "shape/scenes/sc-three.json", "path": "$.on.when[0].condition"},
            {"file": "shape/scenes/sc-four.json", "path": "$.stakes"},
            {"file": "shape/scenes/sc-four.json", "path": "$.options[0].id"}
          ]
        },
        {
          "season": "forecasts",
          "files": {
            "forecasts/season.json": {"id": "forecasts", "title": "A forecast test", "dayZero": "2026-12-11", "days": [{"date": "2026-12-14", "label": "Monday"}], "design": {"seed": 1, "idPrefix": "FC", "forecasts": [
              {"product": "PROD001", "location": "LOC-WARE-001", "start": "2026-12-11", "days": 7, "quantity": 60},
              {"product": "PROD001", "location": "LOC-WARE-001", "start": "2027-02-30", "days": 7, "quantity": 60},
              {"product": "PROD001", "location": "LOC-WARE-001", "start": "2027-02-01", "days": 0, "quantity": 60},
              {"product": "PROD001", "location": "LOC-WARE-001", "start": "2026-12-12", "days": 1, "quantity": 1},
              {"product": "PROD001", "location": "LOC-WARE-001", "start": "2026-12-10", "days": 1, "quantity": 1}
            ]}, "rules": {"maxScenesPerDay": 1}, "scenes": []}
          },
          "faults": [
            {"file": "forecasts/season.json", "path": "$.design.forecasts[0].start"},
            {"file": "forecasts/season.json", "path": "$.design.forecasts[1].start"},
            {"file": "forecasts/season.json", "path": "$.design.forecasts[2].days"},
            {"file": "forecasts/season.json", "path": "$.design.forecasts[4].start"}
          ]
        },
        {
          "season": "prefix-ocr",
          "files": {
            "prefix-ocr/season.json": {"id": "prefix-ocr", "title": "A prefix test", "dayZero": "2026-12-11", "days": [{"date": "2026-12-14", "label": "Monday"}], "design": {"seed": 1, "idPrefix": "OCR"}, "rules": {"maxScenesPerDay": 1}, "scenes": []}
          },
          "faults": [{"file": "prefix-ocr/season.json", "path": "$.design.idPrefix"}]
        },
        {
          "season": "prefix-low",
          "files": {
            "prefix-low/season.json": {"id": "prefix-low", "title": "A prefix test", "dayZero": "2026-12-11", "days": [{"date": "2026-12-14", "label": "Monday"}], "design": {"seed": 1, "idPrefix": "fx"}, "rules": {"maxScenesPerDay": 1}, "scenes": []}
          },
          "faults": [{"file": "prefix-low/season.json", "path": "$.design.idPrefix"}]
        },
        {
          "season": "no-days",
          "files": {
            "no-days/season.json": {"id": "no-days", "title": "A season without days", "dayZero": "2026-12-11", "days": [], "design": {"seed": 1, "idPrefix": "ND"}, "rules": {"maxScenesPerDay": 1}, "scenes": []}
          },
          "faults": [{"file": "no-days/season.json", "path": "$.days"}]
        },
        {
          "season": "dates",
          "files": {
            "dates/season.json": {"id": "dates", "title": "A date test", "dayZero": "2026-12-14", "days": [{"date": "2026-12-14", "label": "Monday"}, {"date": "2026-13-01", "label": "Tuesday"}], "design": {"seed": 1, "idPrefix": "DT"}, "rules": {"maxScenesPerDay": 1, "score": {"start": 0}}, "scenes": ["as-list"]},
            "dates/scenes/as-list.json": ["as-list"]
          },
          "faults": [{"file": "dates/season.json", "path": "$.days[0].date"}, {"file": "dates/season.json", "path": "$.days[1].date"}, {"file": "dates/scenes/as-list.json", "path": "$"}]
        },
        {
          "season": "art",
          "files": {
            "art-ids.json": ["late-truck-bay", "late-truck-bay", "Not Kebab"],
            "art/season.json": {"id": "art", "title": "An art list test", "dayZero": "2026-12-11", "days": [{"date": "2026-12-14", "label": "Monday"}], "design": {"seed": 1, "idPrefix": "AR"}, "rules": {"maxScenesPerDay": 1}, "scenes": []}
          },
          "faults": [{"file": "art-ids.json", "path": "$[1]"}, {"file": "art-ids.json", "path": "$[2]"}]
        },
        {
          "season": "art-object",
          "files": {
            "art-ids.json": {"ids": ["late-truck-bay"]},
            "art-object/season.json": {"id": "art-object", "title": "An art list test", "dayZero": "2026-12-11", "days": [{"date": "2026-12-14", "label": "Monday"}], "design": {"seed": 1, "idPrefix": "AR"}, "rules": {"maxScenesPerDay": 1}, "scenes": []}
          },
          "faults": [{"file": "art-ids.json", "path": "$"}]
        },
        {
          "season": "art-missing",
          "files": {
            "art-ids.json": null,
            "art-missing/season.json": {"id": "art-missing", "title": "An art list test", "dayZero": "2026-12-11", "days": [{"date": "2026-12-14", "label": "Monday"}], "design": {"seed": 1, "idPrefix": "AR"}, "rules": {"maxScenesPerDay": 1}, "scenes": []}
          },
          "faults": [{"file": "art-ids.json", "path": "$"}]
        }
      ]
    }
}

XData Windows [ MimeType = application/json ]
{
    {
      "cases": [
        {
          "name": "windows keep every day within the limit",
          "max": 1,
          "scenes": [
            {"id": "sup-early", "kind": "supplier", "when": [{"condition": "day-at-most", "value": 2}]},
            {"id": "exp-late", "kind": "expiry", "when": [{"condition": "day-at-least", "value": 3}]}
          ],
          "faults": []
        },
        {
          "name": "the limit is exceeded on one day only",
          "max": 1,
          "scenes": [
            {"id": "sup-all", "kind": "supplier"},
            {"id": "exp-late", "kind": "expiry", "when": [{"condition": "day-at-least", "value": 3}]}
          ],
          "faults": [{"file": "win/season.json", "path": "$.rules.maxScenesPerDay", "text": "Day 3 "}]
        },
        {
          "name": "a kind has no catch-all on one day only",
          "max": 2,
          "scenes": [
            {"id": "sup-all", "kind": "supplier"},
            {"id": "exp-early", "kind": "expiry", "when": [{"condition": "day-at-most", "value": 2}]},
            {"id": "exp-late", "kind": "expiry", "when": [{"condition": "day-at-least", "value": 3}, {"condition": "units-at-least", "value": 5}]}
          ],
          "faults": [{"file": "win/season.json", "path": "$.scenes", "text": "On day 3 "}]
        },
        {
          "name": "a designed week with a gap in its humidity scenes is refused",
          "max": 1,
          "range": true,
          "damp": true,
          "scenes": [
            {"id": "hum-early", "kind": "humidity", "when": [{"condition": "day-at-most", "value": 2}]}
          ],
          "faults": [{"file": "win/season.json", "path": "$.scenes", "text": "Day 3 has no humidity scene whose only conditions are day conditions.", "says": "live weather can bring damp air on any day"}]
        },
        {
          "name": "a designed week with a gap of two days names the first of them, once",
          "max": 1,
          "range": true,
          "damp": true,
          "scenes": [
            {"id": "hum-first", "kind": "humidity", "when": [{"condition": "day-at-most", "value": 1}]}
          ],
          "faults": [{"file": "win/season.json", "path": "$.scenes", "text": "Day 2 has no humidity scene whose only conditions are day conditions.", "says": "live weather can bring damp air on any day"}]
        },
        {
          "name": "a designed week with a gap between two scenes names the day in the middle",
          "max": 1,
          "range": true,
          "damp": true,
          "scenes": [
            {"id": "hum-first", "kind": "humidity", "when": [{"condition": "day-at-most", "value": 1}]},
            {"id": "hum-last", "kind": "humidity", "when": [{"condition": "day-at-least", "value": 3}]}
          ],
          "faults": [{"file": "win/season.json", "path": "$.scenes", "text": "Day 2 has no humidity scene whose only conditions are day conditions.", "says": "live weather can bring damp air on any day"}]
        },
        {
          "name": "a designed week whose humidity scenes start late names the first day",
          "max": 1,
          "range": true,
          "damp": true,
          "scenes": [
            {"id": "hum-late", "kind": "humidity", "when": [{"condition": "day-at-least", "value": 2}]}
          ],
          "faults": [{"file": "win/season.json", "path": "$.scenes", "text": "Day 1 has no humidity scene whose only conditions are day conditions.", "says": "live weather can bring damp air on any day"}]
        },
        {
          "name": "a season with no slip range is not held to the damp-air coverage",
          "max": 1,
          "damp": true,
          "scenes": [
            {"id": "hum-early", "kind": "humidity", "when": [{"condition": "day-at-most", "value": 2}]}
          ],
          "faults": []
        },
        {
          "name": "a designed week covered on every day is accepted",
          "max": 1,
          "range": true,
          "damp": true,
          "scenes": [
            {"id": "hum-all", "kind": "humidity"}
          ],
          "faults": []
        },
        {
          "name": "a designed week whose day has only a gated humidity scene keeps the catch-all fault alone",
          "max": 1,
          "range": true,
          "damp": true,
          "scenes": [
            {"id": "hum-early", "kind": "humidity", "when": [{"condition": "day-at-most", "value": 2}]},
            {"id": "hum-late", "kind": "humidity", "when": [{"condition": "day-at-least", "value": 3}, {"condition": "option-chosen", "option": "hum-early-a"}]}
          ],
          "faults": [{"file": "win/season.json", "path": "$.scenes", "text": "On day 3 "}]
        },
        {
          "name": "a designed week with a damp-air rule and no humidity scene keeps the damp-air fault alone",
          "max": 1,
          "range": true,
          "damp": true,
          "scenes": [
            {"id": "sup-all", "kind": "supplier"}
          ],
          "faults": [{"file": "win/season.json", "path": "$.rules.humidity", "text": "A damp-air rule "}]
        },
        {
          "name": "a designed week with no damp-air rule needs no humidity scene",
          "max": 1,
          "range": true,
          "scenes": [
            {"id": "sup-all", "kind": "supplier"}
          ],
          "faults": []
        },
        {
          "name": "a designed week with a humidity scene and no damp-air rule keeps the scene's fault alone",
          "max": 1,
          "range": true,
          "scenes": [
            {"id": "hum-early", "kind": "humidity", "when": [{"condition": "day-at-most", "value": 2}]}
          ],
          "faults": [{"file": "win/scenes/hum-early.json", "path": "$.on.kind", "text": "Humidity scenes need a damp-air rule"}]
        }
      ]
    }
}

XData Entries [ MimeType = application/json ]
{
    {
      "season": "entries",
      "files": {
        "entries/season.json": {
          "id": "entries",
          "title": "A season with odd condition entries",
          "dayZero": "2026-12-11",
          "days": [{"date": "2026-12-14", "label": "Monday"}],
          "design": {"seed": 1, "idPrefix": "EN"},
          "rules": {"maxScenesPerDay": 1, "score": {"start": 0}},
          "scenes": ["sup-odd", "sup-all"]
        },
        "entries/scenes/sup-odd.json": {
          "id": "sup-odd",
          "on": {"kind": "supplier", "when": ["units-at-least", ["units-at-least"], 7, null]},
          "art": "late-truck-bay",
          "mood": "calm",
          "situation": "A truck is late on {date}.",
          "stakes": "It matters.",
          "recommendation": "Decide.",
          "options": [
            {"id": "sup-odd-a", "label": "Wait", "outcome": "Done."},
            {"id": "sup-odd-b", "label": "Reroute", "outcome": "Done."}
          ]
        },
        "entries/scenes/sup-all.json": {
          "id": "sup-all",
          "on": {"kind": "supplier"},
          "art": "late-truck-bay",
          "mood": "calm",
          "situation": "A truck is late on {date}.",
          "stakes": "It matters.",
          "recommendation": "Decide.",
          "options": [
            {"id": "sup-all-a", "label": "Wait", "outcome": "Done."},
            {"id": "sup-all-b", "label": "Reroute", "outcome": "Done."}
          ]
        }
      },
      "faults": [
        {"file": "entries/scenes/sup-odd.json", "path": "$.on.when[0]"},
        {"file": "entries/scenes/sup-odd.json", "path": "$.on.when[1]"},
        {"file": "entries/scenes/sup-odd.json", "path": "$.on.when[2]"},
        {"file": "entries/scenes/sup-odd.json", "path": "$.on.when[3]"}
      ]
    }
}

/// The XData block <var>name</var> as a dynamic object.
ClassMethod Block(name As %String) As %DynamicObject
{
    Set tXData = ##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||" _ name)
    Return {}.%FromJSON(tXData.Data)
}

/// The XData block <b>Faulty</b> as a dynamic object.
ClassMethod Faulty() As %DynamicObject
{
    Return ..Block("Faulty")
}

/// The files of a season <b>win</b> from a case of the XData block <b>Windows</b>: its scenes, each with two
/// options and a valid text, and a season of three days with the limit <b>max</b>. A case with <b>range</b> true gives the design a slip range (0 to 4 slips a day)
/// and one with <b>damp</b> true gives the rules a damp-air rule.
ClassMethod WindowFiles(case As %DynamicObject) As %DynamicObject
{
    Set tFiles = {}, tIds = []
    Set tIter = case.scenes.%GetIterator()
    While tIter.%GetNext(, .tScene) {
        Set tWhen = $Select(tScene.%IsDefined("when"): tScene.when, 1: [])
        Do tIds.%Push(tScene.id)
        Do tFiles.%Set("win/scenes/" _ tScene.id _ ".json", {"id": (tScene.id), "on": {"kind": (tScene.kind), "when": (tWhen)}, "art": "late-truck-bay", "mood": "calm", "situation": "Something happened on {date}.", "stakes": "It matters.", "recommendation": "Decide.", "options": [{"id": (tScene.id _ "-a"), "label": "Act", "outcome": "It is done."}, {"id": (tScene.id _ "-b"), "label": "Wait", "outcome": "It is not."}]})
    }
    Set tDesign = {"seed": 1, "idPrefix": "WN"}
    If case.range { Do tDesign.%Set("slipsPerDayMin", 0, "number"), tDesign.%Set("slipsPerDayMax", 4, "number") }
    Set tRules = {"maxScenesPerDay": (case.max), "score": {"start": 0}}
    If case.damp Do tRules.%Set("humidity", {"threshold": 88, "items": ["PART001"]})
    Do tFiles.%Set("win/season.json", {"id": "win", "title": "A window season", "dayZero": "2026-12-11", "days": [{"date": "2026-12-14", "label": "Monday"}, {"date": "2026-12-15", "label": "Tuesday"}, {"date": "2026-12-16", "label": "Wednesday"}], "design": (tDesign), "rules": (tRules), "scenes": (tIds)})
    Return tFiles
}

/// Writes <var>files</var> under a new scratch folder (with a valid <b>art-ids.json</b> when it does not name one) and
/// loads the season <var>seasonId</var> from it.
Method LoadFiles(files As %DynamicObject, seasonId As %String, Output season, Output faults As %DynamicArray) As %Status
{
    Set tArtFile = ##class(OcuRush.Content.Loader).#ARTFILE
    If files.%GetTypeOf(tArtFile) = "unassigned" Do files.%Set(tArtFile, ["late-truck-bay", "short-dated-shelf"])
    Set tDir = ..NewDir()
    Do ..WriteFiles(tDir, files)
    Return ##class(OcuRush.Content.Loader).Load(tDir, seasonId, .season, .faults)
}

/// Asserts that <var>faults</var> (the loader's) hold exactly the <b>file</b> and <b>path</b> pairs of <var>want</var>,
/// each once, and that each says what is wrong. <var>label</var> names the case in the messages.
Method AssertFaults(faults As %DynamicArray, want As %DynamicArray, label As %String)
{
    Set tIter = faults.%GetIterator()
    While tIter.%GetNext(, .tFault) {
        Set tGot(tFault.file _ " " _ tFault.path) = tFault.message
        Do $$$AssertTrue(tFault.message '= "", label _ "the fault at " _ tFault.file _ " " _ tFault.path _ " says what is wrong")
    }
    Set tIter = want.%GetIterator()
    While tIter.%GetNext(, .tFault) {
        Set tWant(tFault.file _ " " _ tFault.path) = ""
    }
    Set tMissing = "", tExtra = "", tKey = ""
    For {
        Set tKey = $Order(tWant(tKey))
        If tKey = "" Quit
        If '$Data(tGot(tKey)) Set tMissing = tMissing _ " [" _ tKey _ "]"
    }
    For {
        Set tKey = $Order(tGot(tKey))
        If tKey = "" Quit
        If '$Data(tWant(tKey)) Set tExtra = tExtra _ " [" _ tKey _ ": " _ tGot(tKey) _ "]"
    }
    Do $$$AssertEquals(tMissing, "", label _ "every planted fault is reported")
    Do $$$AssertEquals(tExtra, "", label _ "nothing else is reported")
    Do $$$AssertEquals(faults.%Size(), want.%Size(), label _ "each fault is reported once")
}

/// The Fixture row: the fixture season loads with no fault, with its days, design, rules and scenes in the
/// declared order, which is not alphabetical.
Method TestFixtureIsAccepted()
{
    Set tSC = ##class(OcuRush.Content.Loader).Load(##class(OcuRush.Engine.Config).Root() _ "content/", "fixture-3day", .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "the fixture is accepted: " _ $Select($IsObject(tFaults): tFaults.%ToJSON(), 1: ""))
    Do $$$AssertEquals(tFaults.%Size(), 0, "no fault")
    Do $$$AssertTrue($IsObject(tSeason), "the loaded copy is an object")
    If '$IsObject(tSeason) Return
    Do $$$AssertEquals(tSeason.id, "fixture-3day", "the season id")
    Do $$$AssertEquals(tSeason.dayZero, "2026-12-11", "day zero")
    Do $$$AssertEquals(tSeason.days.Count(), 3, "three days")
    Do $$$AssertEquals(tSeason.days.GetAt(1).date _ " " _ tSeason.days.GetAt(2).date _ " " _ tSeason.days.GetAt(3).date, "2026-12-14 2026-12-15 2026-12-16", "the dates")
    Do $$$AssertEquals(tSeason.rules.maxScenesPerDay, 3, "the scene limit")
    Do $$$AssertEquals(tSeason.design.seed, 1214, "the seed")
    Do $$$AssertEquals(tSeason.design.idPrefix, "FX", "the id prefix")
    Do $$$AssertEquals(tSeason.design.forecasts.Count(), 1, "one designed forecast")
    Set tForecast = tSeason.design.forecasts.GetAt(1)
    Do $$$AssertEquals(tForecast.product _ " " _ tForecast.location _ " " _ tForecast.start _ " " _ tForecast.days _ " " _ tForecast.quantity, "PROD001 LOC-WARE-001 2027-02-01 7 60", "the forecast")
    Do $$$AssertEquals(tSeason.rules.slip.threshold _ "|" _ tSeason.rules.slip.days, "89|1", "the slip rule")
    Set tTrucks = ""
    For i = 1:1:tSeason.design.lateTrucks.Count() {
        Set tTrucks = tTrucks _ $Select(tTrucks = "": "", 1: ",") _ tSeason.design.lateTrucks.GetAt(i).shipment
    }
    Do $$$AssertEquals(tTrucks, "f4d42743-8302-4e8e-b8ee-ae50ae402518,822ba292-11dc-4e01-a12c-ea9845c23082,70a70c59-a128-498b-b322-008e583038dc,deb80f67-33ec-4ed7-ad3d-f3abb1e9ebde", "the four late trucks, in the declared order")
    Set tWeather = ""
    For i = 1:1:tSeason.design.weather.Count() {
        Set tWeather = tWeather _ $Select(tWeather = "": "", 1: ",") _ tSeason.design.weather.GetAt(i).date _ ":" _ tSeason.design.weather.GetAt(i).sample
    }
    Do $$$AssertEquals(tWeather, "2026-12-14:nws-2026-12-07,2026-12-15:nws-2026-12-08,2026-12-16:nws-2026-12-08", "the three weather days name their samples, in the declared order")
    Do $$$AssertEquals(tSeason.sampleObjects.Count(), 2, "two samples are loaded")
    Do $$$AssertEquals(tSeason.sampleObjects.GetAt("nws-2026-12-07").properties.periods.Count() _ "|" _ tSeason.sampleObjects.GetAt("nws-2026-12-08").properties.periods.Count(), "24|24", "each sample holds 24 periods")
    Do $$$AssertEquals(tSeason.sceneObjects.Count(), 4, "four scenes")
    Do $$$AssertEquals(tSeason.sceneObjects.GetAt(1).id _ " " _ tSeason.sceneObjects.GetAt(2).id _ " " _ tSeason.sceneObjects.GetAt(3).id _ " " _ tSeason.sceneObjects.GetAt(4).id, "expiry-whole-lot expiry-short-dated supplier-late-truck humidity-damp-air", "the scenes in the declared order")
    Set tParts = ""
    For i = 1:1:tSeason.rules.humidity.items.Count() {
        Set tParts = tParts _ $Select(tParts = "": "", 1: ",") _ tSeason.rules.humidity.items.GetAt(i)
    }
    Do $$$AssertEquals(tSeason.rules.humidity.threshold _ "|" _ tParts, "88|PART001,PART002", "the damp-air rule")
    For i = 1:1:tSeason.sceneObjects.Count() {
        Set tCount = tSeason.sceneObjects.GetAt(i).options.Count()
        Do $$$AssertTrue((tCount >= 2) && (tCount <= 3), "scene " _ i _ " has two or three options: " _ tCount)
    }
    Set tScene = tSeason.sceneObjects.GetAt(1)
    Do $$$AssertEquals(tScene.trigger.kind, "expiry", "scene 1 trigger kind")
    Do $$$AssertEquals(tScene.trigger.when.Count(), 2, "scene 1 has two conditions")
    Do $$$AssertEquals(tScene.trigger.when.GetAt(1).condition _ " " _ tScene.trigger.when.GetAt(1).value, "units-at-least 1000", "scene 1 condition")
    Do $$$AssertEquals(tScene.trigger.when.GetAt(2).condition _ " " _ tScene.trigger.when.GetAt(2).value, "day-at-most 2", "scene 1 is bounded by day 2, so its later effect falls due inside the season")
    Do $$$AssertEquals(tScene.art _ " " _ tScene.mood, "short-dated-shelf urgent", "scene 1 art and mood")
    Do $$$AssertEquals(tScene.options.GetAt(1).id _ " " _ tScene.options.GetAt(2).id _ " " _ tScene.options.GetAt(3).id, "whole-lot-markdown whole-lot-donate whole-lot-keep", "scene 1 option ids")
    Set tSell = tScene.options.GetAt(1).effects.GetAt(1)
    Do $$$AssertEquals(tSell.verb _ " " _ tSell.share _ " " _ tSell.price, "sell-lot 100 60", "the markdown effect")
    Set tDonate = tScene.options.GetAt(2).effects.GetAt(1)
    Do $$$AssertEquals(tDonate.verb _ " " _ tDonate.share _ "|" _ tDonate.price, "donate-lot 50|", "the donate effect")
    Do $$$AssertTrue(($Find(tScene.options.GetAt(2).label, "half") > 0) && ($Find(tScene.options.GetAt(2).outcome, "Half of the lot") > 0) && (tDonate.share = 50), "the donate option's label and outcome say half, and its share is 50")
    Set tKeep = tScene.options.GetAt(3).effects
    Do $$$AssertEquals(tKeep.Count(), 1, "the keep option has one effect, a later one")
    Do $$$AssertEquals(tKeep.GetAt(1).verb _ " " _ tKeep.GetAt(1).share _ " " _ tKeep.GetAt(1).after, "write-off-lot 50 1", "the keep option's effect writes half of the lot off the next day")
    Do $$$AssertEquals(tSeason.sceneObjects.GetAt(2).trigger.when.Count(), 0, "scene 2 is the catch-all, with no condition")
}

/// AC 2: the faulty season is refused with exactly the planted faults, each once, with its file and path, and
/// the near misses add none.
Method TestEveryFaultIsReportedWithFileAndPath()
{
    Set tFaulty = ..Faulty()
    Set tSC = ..LoadFiles(tFaulty.files, "bad", .tSeason, .tFaults)
    Do $$$AssertStatusNotOK(tSC, "the faulty season is refused")
    Do $$$AssertNotTrue($IsObject(tSeason), "nothing is accepted")
    Do ..AssertFaults(tFaults, tFaulty.faults, "")
}

/// Shape, id, date, vocabulary and folder faults, each planted once: the loader reports exactly the planted
/// file and path pairs of each case of the XData block <b>Shape</b>, and accepts nothing.
Method TestShapeIdAndVocabularyFaultsAreReported()
{
    Set tIter = ..Block("Shape").cases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tSC = ..LoadFiles(tCase.files, tCase.season, .tSeason, .tFaults)
        Do $$$AssertStatusNotOK(tSC, tCase.season _ ": refused")
        Do $$$AssertNotTrue($IsObject(tSeason), tCase.season _ ": nothing is accepted")
        Do ..AssertFaults(tFaults, tCase.faults, tCase.season _ ": ")
    }
}

/// The day conditions of the scenes decide the limit and the catch-all check, one day at a time: a season whose
/// kinds exceed the limit only if the windows are ignored is accepted, and a limit exceeded, or a kind with no
/// catch-all, on one day only is refused with the file, the path and the day number. A designed week (a slip range) with a
/// damp-air rule is refused, once, for the first day that no humidity scene allows, with the reason; a season with no range or
/// no rule, a day with only a gated humidity scene and a rule with no humidity scene get no such fault.
Method TestDayWindowsDecideTheLimits()
{
    Set tIter = ..Block("Windows").cases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tSC = ..LoadFiles(..WindowFiles(tCase), "win", .tSeason, .tFaults)
        If tCase.faults.%Size() = 0 {
            Do $$$AssertStatusOK(tSC, tCase.name _ ": accepted: " _ tFaults.%ToJSON())
            Do $$$AssertEquals(tFaults.%Size(), 0, tCase.name _ ": no fault")
            Continue
        }
        Do $$$AssertStatusNotOK(tSC, tCase.name _ ": refused")
        Do ..AssertFaults(tFaults, tCase.faults, tCase.name _ ": ")
        Set tWant = tCase.faults.%Get(0)
        Do $$$AssertTrue(tFaults.%Size() && (tFaults.%Get(0).message [ tWant.text), tCase.name _ ": the message names the day: " _ tFaults.%ToJSON())
        If tWant.%IsDefined("says") Do $$$AssertTrue(tFaults.%Size() && (tFaults.%Get(0).message [ tWant.says), tCase.name _ ": the message says why: " _ tFaults.%ToJSON())
    }
}

/// The files of a one-scene season with a slip rule whose design also holds the fields of <var>extra</var> (a dynamic object of design fields), the
/// season's day 0 being 2026-12-11 and its id prefix WN.
ClassMethod DesignFiles(extra As %DynamicObject) As %DynamicObject
{
    Set tFiles = ..SlipFiles({"maxScenesPerDay": 1, "slip": {"threshold": 89, "days": 1}})
    Set tDesign = tFiles.%Get("win/season.json").design
    Set tIter = extra.%GetIterator()
    While tIter.%GetNext(.tKey, .tValue) {
        Do tDesign.%Set(tKey, tValue)
    }
    Return tFiles
}

/// A designed truck of the prefix WN with the fields of <var>change</var> (a dynamic object) set over a valid one.
ClassMethod Truck(change As %DynamicObject = "") As %DynamicObject
{
    Set tTruck = {"supplier": "SUP-0002", "carrier": "CAR001", "location": "LOC-WARE-001", "eta": "2026-12-15", "part": "PART008", "quantity": 300}
    If $IsObject(change) {
        Set tIter = change.%GetIterator()
        While tIter.%GetNext(.tKey, .tValue) {
            Do tTruck.%Set(tKey, tValue)
        }
    }
    Return tTruck
}

/// A designed lot with the fields of <var>change</var> (a dynamic object) set over a valid one.
ClassMethod Lot(change As %DynamicObject = "") As %DynamicObject
{
    Set tLot = {"part": "PART011", "location": "LOC-WARE-001", "quantity": 300, "expires": "2027-01-07"}
    If $IsObject(change) {
        Set tIter = change.%GetIterator()
        While tIter.%GetNext(.tKey, .tValue) {
            Do tLot.%Set(tKey, tValue)
        }
    }
    Return tLot
}

/// The designed rows of a season are checked, each fault at the season file and the path of the field: a truck and a lot with real dates after day 0 and a late truck that numbers a
/// designed truck are accepted (a kit uid and a uid that is not of the form <b>WN-SS-nnn</b> are not numbered, so they pass); a truck's eta that is not a real date, or is not after day 0, a lot's expiry that is
/// not, a quantity of 0, an unknown field, a missing field and a late truck <b>WN-SS-nnn</b> that is not one of the design's trucks (past the count, 0, or not in the form the generator writes)
/// are each refused with exactly one fault.
Method TestTheDesignedRowsAreChecked()
{
    Set tGood = ..DesignFiles({"trucks": [(..Truck()), (..Truck({"eta": "2026-12-18"}))], "lots": [(..Lot())], "lateTrucks": [{"shipment": "WN-SS-002"}, {"shipment": "f4d42743-8302-4e8e-b8ee-ae50ae402518"}, {"shipment": "WN-SS-ABC"}]})
    Set tSC = ..LoadFiles(tGood, "win", .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "two trucks, a lot and late trucks that name a designed truck are accepted: " _ tFaults.%ToJSON())
    Set tCases = [
        {"name": "eta not a date", "extra": {"trucks": [(..Truck({"eta": "2026-02-30"}))]}, "path": "$.design.trucks[0].eta"},
        {"name": "eta on day 0", "extra": {"trucks": [(..Truck({"eta": "2026-12-11"}))]}, "path": "$.design.trucks[0].eta"},
        {"name": "eta before day 0", "extra": {"trucks": [(..Truck()), (..Truck({"eta": "2026-12-10"}))]}, "path": "$.design.trucks[1].eta"},
        {"name": "expiry not a date", "extra": {"lots": [(..Lot({"expires": "soon"}))]}, "path": "$.design.lots[0].expires"},
        {"name": "expiry on day 0", "extra": {"lots": [(..Lot({"expires": "2026-12-11"}))]}, "path": "$.design.lots[0].expires"},
        {"name": "truck quantity 0", "extra": {"trucks": [(..Truck({"quantity": 0}))]}, "path": "$.design.trucks[0].quantity"},
        {"name": "lot quantity 0", "extra": {"lots": [(..Lot({"quantity": 0}))]}, "path": "$.design.lots[0].quantity"},
        {"name": "an unknown truck field", "extra": {"trucks": [(..Truck({"colour": "red"}))]}, "path": "$.design.trucks[0].colour"},
        {"name": "a truck with no part", "extra": {"trucks": [{"supplier": "SUP-0002", "carrier": "CAR001", "location": "LOC-WARE-001", "eta": "2026-12-15", "quantity": 3}]}, "path": "$.design.trucks[0].part"},
        {"name": "a lot with no expiry", "extra": {"lots": [{"part": "PART011", "location": "LOC-WARE-001", "quantity": 3}]}, "path": "$.design.lots[0].expires"},
        {"name": "a late truck past the designed trucks", "extra": {"trucks": [(..Truck())], "lateTrucks": [{"shipment": "WN-SS-002"}]}, "path": "$.design.lateTrucks[0].shipment"},
        {"name": "a late truck of a design with no truck", "extra": {"lateTrucks": [{"shipment": "WN-SS-001"}]}, "path": "$.design.lateTrucks[0].shipment"},
        {"name": "a late truck numbered 0", "extra": {"trucks": [(..Truck())], "lateTrucks": [{"shipment": "WN-SS-000"}]}, "path": "$.design.lateTrucks[0].shipment"},
        {"name": "a late truck not numbered the way the generator numbers", "extra": {"trucks": [(..Truck())], "lateTrucks": [{"shipment": "WN-SS-0001"}]}, "path": "$.design.lateTrucks[0].shipment"},
        {"name": "a malformed prefix with a late truck", "extra": {"idPrefix": "W(", "lateTrucks": [{"shipment": "W(-SS-001"}]}, "path": "$.design.idPrefix"}
    ]
    Set tIter = tCases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tSC = ..LoadFiles(..DesignFiles(tCase.extra), "win", .tSeason, .tFaults)
        Do $$$AssertStatusNotOK(tSC, tCase.name _ ": refused")
        Do $$$AssertNotTrue($IsObject($Get(tSeason)), tCase.name _ ": nothing is accepted")
        Do ..AssertFaults(tFaults, [{"file": "win/season.json", "path": (tCase.path)}], tCase.name _ ": ")
    }
}

/// The day-0 exceptions and the slip range of a design are checked, each fault at the season file and the path of the field: a figure of the vocabulary with a reason and a range
/// of two ends are accepted; an unknown figure, a figure listed twice, a reason that holds a digit, a missing reason, a range of one end, a least above the most and a negative end are each
/// refused with exactly one fault.
Method TestExceptionsAndTheSlipRangeAreChecked()
{
    Set tGood = ..DesignFiles({"exceptions": [{"figure": "units", "because": "Two lots stand in stock."}, {"figure": "expiringShare", "because": "The share falls."}], "slipsPerDayMin": 2, "slipsPerDayMax": 4})
    Set tSC = ..LoadFiles(tGood, "win", .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "two exceptions and a range of 2 to 4 are accepted: " _ tFaults.%ToJSON())
    Set tSC = ..LoadFiles(..DesignFiles({"slipsPerDayMin": 3, "slipsPerDayMax": 3}), "win", .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "a range whose ends are equal is accepted: " _ tFaults.%ToJSON())
    Set tCases = [
        {"name": "an unknown figure", "extra": {"exceptions": [{"figure": "bogus", "because": "A reason."}]}, "path": "$.design.exceptions[0].figure"},
        {"name": "a figure twice", "extra": {"exceptions": [{"figure": "units", "because": "A reason."}, {"figure": "units", "because": "Another reason."}]}, "path": "$.design.exceptions[1].figure"},
        {"name": "a reason with a digit", "extra": {"exceptions": [{"figure": "units", "because": "Two lots add 300 units."}]}, "path": "$.design.exceptions[0].because"},
        {"name": "no reason", "extra": {"exceptions": [{"figure": "units"}]}, "path": "$.design.exceptions[0].because"},
        {"name": "an unknown exception field", "extra": {"exceptions": [{"figure": "units", "because": "A reason.", "note": "x"}]}, "path": "$.design.exceptions[0].note"},
        {"name": "the least only", "extra": {"slipsPerDayMin": 2}, "path": "$.design.slipsPerDayMax"},
        {"name": "the most only", "extra": {"slipsPerDayMax": 4}, "path": "$.design.slipsPerDayMin"},
        {"name": "the least above the most", "extra": {"slipsPerDayMin": 5, "slipsPerDayMax": 4}, "path": "$.design.slipsPerDayMin"},
        {"name": "a negative least", "extra": {"slipsPerDayMin": -1, "slipsPerDayMax": 4}, "path": "$.design.slipsPerDayMin"}
    ]
    Set tIter = tCases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tSC = ..LoadFiles(..DesignFiles(tCase.extra), "win", .tSeason, .tFaults)
        Do $$$AssertStatusNotOK(tSC, tCase.name _ ": refused")
        Do $$$AssertNotTrue($IsObject($Get(tSeason)), tCase.name _ ": nothing is accepted")
        Do ..AssertFaults(tFaults, [{"file": "win/season.json", "path": (tCase.path)}], tCase.name _ ": ")
    }
}

/// The files of a one-scene season whose rules are <var>rules</var> and whose design adds <var>late</var> (a dynamic array of late trucks, or "" for none).
ClassMethod SlipFiles(rules As %DynamicObject, late As %DynamicArray = "") As %DynamicObject
{
    Set tFiles = ..WindowFiles({"max": 1, "scenes": [{"id": "w-a", "kind": "expiry"}]})
    Set tSeason = tFiles.%Get("win/season.json")
    Set tSeason.rules = rules
    If 'rules.%IsDefined("score") Set rules.score = {"start": 0}
    If $IsObject(late) Set tSeason.design.lateTrucks = late
    Return tFiles
}

/// The slip rule and the late trucks of a season are checked: a rule and two different late trucks are accepted; a threshold of 0 or of 101, a
/// number of days of 0, an empty shipment, a shipment listed twice and late trucks with no slip rule are each refused with exactly
/// one fault, at the season file and the path of the field.
Method TestTheSlipRuleAndTheLateTrucksAreChecked()
{
    Set tRule = {"maxScenesPerDay": 1, "slip": {"threshold": 89, "days": 1}}
    Set tTwo = [{"shipment": "SH-1"}, {"shipment": "SH-2"}]
    Set tSC = ..LoadFiles(..SlipFiles(tRule, tTwo), "win", .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "a rule with two different late trucks is accepted: " _ tFaults.%ToJSON())
    Set tSC = ..LoadFiles(..SlipFiles({"maxScenesPerDay": 1}), "win", .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "a season with no slip rule and no late trucks is accepted: " _ tFaults.%ToJSON())
    Set tCases = [
        {"name": "threshold 0", "rule": {"maxScenesPerDay": 1, "slip": {"threshold": 0, "days": 1}}, "late": (tTwo), "path": "$.rules.slip.threshold"},
        {"name": "threshold 101", "rule": {"maxScenesPerDay": 1, "slip": {"threshold": 101, "days": 1}}, "late": (tTwo), "path": "$.rules.slip.threshold"},
        {"name": "days 0", "rule": {"maxScenesPerDay": 1, "slip": {"threshold": 89, "days": 0}}, "late": (tTwo), "path": "$.rules.slip.days"},
        {"name": "empty shipment", "rule": (tRule), "late": [{"shipment": ""}], "path": "$.design.lateTrucks[0].shipment"},
        {"name": "duplicate shipment", "rule": (tRule), "late": [{"shipment": "SH-1"}, {"shipment": "SH-1"}], "path": "$.design.lateTrucks[1].shipment"},
        {"name": "no slip rule", "rule": {"maxScenesPerDay": 1}, "late": (tTwo), "path": "$.design.lateTrucks"}
    ]
    Set tIter = tCases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tSC = ..LoadFiles(..SlipFiles(tCase.rule, tCase.late), "win", .tSeason, .tFaults)
        Do $$$AssertStatusNotOK(tSC, tCase.name _ ": refused")
        Do $$$AssertNotTrue($IsObject($Get(tSeason)), tCase.name _ ": nothing is accepted")
        Do ..AssertFaults(tFaults, [{"file": "win/season.json", "path": (tCase.path)}], tCase.name _ ": ")
    }
}

/// The files of a one-scene season whose rules are <var>rules</var> and whose one scene is of the event kind <var>kind</var>.
ClassMethod DampFiles(rules As %DynamicObject, kind As %String) As %DynamicObject
{
    Set tFiles = ..WindowFiles({"max": 1, "scenes": [{"id": "w-a", "kind": "expiry"}]})
    Set tSeason = tFiles.%Get("win/season.json")
    Set tSeason.rules = rules
    If 'rules.%IsDefined("score") Set rules.score = {"start": 0}
    Set tScene = tFiles.%Get("win/scenes/w-a.json")
    Set tScene.on.kind = kind
    Return tFiles
}

/// The damp-air rule of a season is checked: a line of 77 to 100 with parts is accepted; a line of 76 or of 101, and a rule with no
/// part, are each refused with exactly one fault, at the season file and the path of the field.
Method TestTheDampAirRuleIsChecked()
{
    For tThreshold = 77, 88, 100 {
        Set tRules = {"maxScenesPerDay": 1, "humidity": {"threshold": (tThreshold), "items": ["PART001", "PART002"]}}
        Set tSC = ..LoadFiles(..DampFiles(tRules, "humidity"), "win", .tSeason, .tFaults)
        Do $$$AssertStatusOK(tSC, "a damp-air line of " _ tThreshold _ " with two parts is accepted: " _ tFaults.%ToJSON())
    }
    Set tCases = [
        {"name": "threshold 76", "rule": {"threshold": 76, "items": ["PART001"]}, "path": "$.rules.humidity.threshold"},
        {"name": "threshold 101", "rule": {"threshold": 101, "items": ["PART001"]}, "path": "$.rules.humidity.threshold"},
        {"name": "no part", "rule": {"threshold": 88, "items": []}, "path": "$.rules.humidity.items"}
    ]
    Set tIter = tCases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tSC = ..LoadFiles(..DampFiles({"maxScenesPerDay": 1, "humidity": (tCase.rule)}, "humidity"), "win", .tSeason, .tFaults)
        Do $$$AssertStatusNotOK(tSC, tCase.name _ ": refused")
        Do $$$AssertNotTrue($IsObject($Get(tSeason)), tCase.name _ ": nothing is accepted")
        Do ..AssertFaults(tFaults, [{"file": "win/season.json", "path": (tCase.path)}], tCase.name _ ": ")
        If tCase.name = "no part" Do $$$AssertTrue(tFaults.%Size() && (tFaults.%Get(0).message = "The damp-air rule needs at least one part in $.rules.humidity.items."), tCase.name _ ": the fault says what the rule needs (the ruled words)")
    }
}

/// The score rule of a season is checked (Story 3.4b, DW-108): a season that lists scenes and has no <b>rules.score</b> is refused with exactly one fault, at the season file and
/// <b>$.rules.score</b>, in the ruled words; a starting score below 0 is refused with exactly one fault, the schema's range fault at <b>$.rules.score.start</b>; a starting score of 0 and of 100,000 is
/// accepted; a season with no scene needs none; a field the rule does not have is refused; and the fixture loads with the starting score 100,000.
Method TestAScoreRuleIsChecked()
{
    Set tFiles = ..WindowFiles({"max": 1, "scenes": [{"id": "w-a", "kind": "expiry"}]})
    Do tFiles.%Get("win/season.json").rules.%Remove("score")
    Set tSC = ..LoadFiles(tFiles, "win", .tSeason, .tFaults)
    Do $$$AssertStatusNotOK(tSC, "a season with scenes and no score rule is refused")
    Do $$$AssertNotTrue($IsObject($Get(tSeason)), "nothing is accepted")
    Do ..AssertFaults(tFaults, [{"file": "win/season.json", "path": "$.rules.score"}], "no score rule: ")
    Do $$$AssertTrue(tFaults.%Size() && (tFaults.%Get(0).message = "A season with scenes needs a score rule in $.rules.score."), "the fault says what the season needs (the ruled words)")
    Set tFiles = ..WindowFiles({"max": 1, "scenes": [{"id": "w-a", "kind": "expiry"}]})
    Set tFiles.%Get("win/season.json").rules.score = {"start": -1}
    Set tSC = ..LoadFiles(tFiles, "win", .tSeason, .tFaults)
    Do $$$AssertStatusNotOK(tSC, "a starting score below 0 is refused")
    Do ..AssertFaults(tFaults, [{"file": "win/season.json", "path": "$.rules.score.start"}], "start -1: ")
    Set tFiles = ..WindowFiles({"max": 1, "scenes": [{"id": "w-a", "kind": "expiry"}]})
    Set tFiles.%Get("win/season.json").rules.score = {"start": 0, "bonus": 1}
    Set tSC = ..LoadFiles(tFiles, "win", .tSeason, .tFaults)
    Do $$$AssertStatusNotOK(tSC, "a field the score rule does not have is refused")
    Do ..AssertFaults(tFaults, [{"file": "win/season.json", "path": "$.rules.score.bonus"}], "an unknown field: ")
    For tStart = 0, 100000 {
        Set tFiles = ..WindowFiles({"max": 1, "scenes": [{"id": "w-a", "kind": "expiry"}]})
        Set tFiles.%Get("win/season.json").rules.score = {"start": (tStart)}
        Set tSC = ..LoadFiles(tFiles, "win", .tSeason, .tFaults)
        Do $$$AssertStatusOK(tSC, "a starting score of " _ tStart _ " is accepted: " _ tFaults.%ToJSON())
        If $IsObject($Get(tSeason)) Do $$$AssertEquals(tSeason.rules.score.start, tStart, "and kept")
    }
    Set tFiles = ..WindowFiles({"max": 1, "scenes": []})
    Do tFiles.%Get("win/season.json").rules.%Remove("score")
    Set tSC = ..LoadFiles(tFiles, "win", .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "a season with no scene needs no score rule: " _ tFaults.%ToJSON())
    Set tSC = ##class(OcuRush.Content.Loader).Load(##class(OcuRush.Engine.Config).Root() _ "content/", "fixture-3day", .tFixture, .tFixtureFaults)
    Do $$$AssertStatusOK(tSC, "the fixture is accepted: " _ tFixtureFaults.%ToJSON())
    If $IsObject($Get(tFixture)) Do $$$AssertEquals(tFixture.rules.score.start, 100000, "its starting score is 100,000")
}

/// A score rule that is not a rule is refused (Story 3.4b, QA; DW-108, AD-6): <b>rules.score</b> that is not an object (a number, a string, an array or null) is a fault at <b>$.rules.score</b>, a rule with no <b>start</b>
/// is a fault at <b>$.rules.score.start</b>, and a <b>start</b> that is not a whole number (1.5, a word, a number in quotes or null) is a fault at <b>$.rules.score.start</b>; nothing is accepted.
Method TestAMalformedScoreRuleIsRefused()
{
    Set tCases = [{"name": "a number", "score": 5, "path": "$.rules.score"}, {"name": "a string", "score": "x", "path": "$.rules.score"}, {"name": "an array", "score": [], "path": "$.rules.score"}, {"name": "null", "score": null, "path": "$.rules.score"}, {"name": "no start", "score": {}, "path": "$.rules.score.start"}, {"name": "a fraction", "score": {"start": 1.5}, "path": "$.rules.score.start"}, {"name": "a word", "score": {"start": "abc"}, "path": "$.rules.score.start"}, {"name": "a number in quotes", "score": {"start": "100"}, "path": "$.rules.score.start"}, {"name": "a null start", "score": {"start": null}, "path": "$.rules.score.start"}]
    Set tIter = tCases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tFiles = ..WindowFiles({"max": 1, "scenes": [{"id": "w-a", "kind": "expiry"}]})
        Set tRules = tFiles.%Get("win/season.json").rules
        If tCase.%GetTypeOf("score") = "null" {
            Do tRules.%Set("score", "", "null")
        } Else {
            Do tRules.%Set("score", tCase.%Get("score"))
        }
        Kill tSeason
        Set tSC = ..LoadFiles(tFiles, "win", .tSeason, .tFaults)
        Do $$$AssertStatusNotOK(tSC, tCase.name _ ": refused")
        Do $$$AssertNotTrue($IsObject($Get(tSeason)), tCase.name _ ": nothing is accepted")
        Set tAt = 0, tIterFault = tFaults.%GetIterator()
        While tIterFault.%GetNext(, .tFault) {
            If (tFault.file = "win/season.json") && (tFault.path = tCase.path) Set tAt = tAt + 1
        }
        Do $$$AssertTrue(tAt >= 1, tCase.name _ ": a fault at the season file and " _ tCase.path)
    }
}

/// A scene of the kind humidity needs the season's damp-air rule: with none it is refused with exactly one fault, at the scene's file and its kind; with the rule it is
/// accepted.
Method TestAHumiditySceneNeedsTheRule()
{
    Set tSC = ..LoadFiles(..DampFiles({"maxScenesPerDay": 1}, "humidity"), "win", .tSeason, .tFaults)
    Do $$$AssertStatusNotOK(tSC, "a humidity scene with no damp-air rule is refused")
    Do $$$AssertNotTrue($IsObject($Get(tSeason)), "nothing is accepted")
    Do ..AssertFaults(tFaults, [{"file": "win/scenes/w-a.json", "path": "$.on.kind"}], "no rule: ")
    Do $$$AssertTrue(tFaults.%Size() && (tFaults.%Get(0).message = "Humidity scenes need a damp-air rule in $.rules.humidity."), "the fault says what the season needs")
    Set tRules = {"maxScenesPerDay": 1, "humidity": {"threshold": 88, "items": ["PART001"]}}
    Set tSC = ..LoadFiles(..DampFiles(tRules, "humidity"), "win", .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "a humidity scene with the rule is accepted: " _ tFaults.%ToJSON())
}

/// A damp-air rule needs at least one humidity scene: a season with the rule whose only scene is of another kind is refused with exactly one
/// fault, at the season file and <b>$.rules.humidity</b>, in the ruled words; the same season with no rule is accepted.
Method TestADampAirRuleNeedsAHumidityScene()
{
    Set tRules = {"maxScenesPerDay": 1, "humidity": {"threshold": 88, "items": ["PART001"]}}
    Set tSC = ..LoadFiles(..DampFiles(tRules, "expiry"), "win", .tSeason, .tFaults)
    Do $$$AssertStatusNotOK(tSC, "a damp-air rule with no humidity scene is refused")
    Do $$$AssertNotTrue($IsObject($Get(tSeason)), "nothing is accepted")
    Do ..AssertFaults(tFaults, [{"file": "win/season.json", "path": "$.rules.humidity"}], "no humidity scene: ")
    Do $$$AssertTrue(tFaults.%Size() && (tFaults.%Get(0).message = "A damp-air rule in $.rules.humidity needs at least one humidity scene."), "the fault says what the rule needs (the ruled words)")
    Set tSC = ..LoadFiles(..DampFiles({"maxScenesPerDay": 1}, "expiry"), "win", .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "the same season with no damp-air rule is accepted: " _ tFaults.%ToJSON())
}

/// A humidity scene counts toward <b>maxScenesPerDay</b> like a scene of any kind: a season with the damp-air rule and an expiry and a humidity scene on
/// every day is refused with a limit of 1, with exactly one fault at the limit that names day 1, and accepted with a limit of 2. So the day's scene cap never
/// drops the humidity event of a season the loader accepts.
Method TestAHumiditySceneCountsTowardTheDailyLimit()
{
    For tMax = 1, 2 {
        Set tFiles = ..WindowFiles({"max": (tMax), "scenes": [{"id": "w-a", "kind": "expiry"}, {"id": "w-b", "kind": "humidity"}]})
        Set tSeasonFile = tFiles.%Get("win/season.json")
        Set tSeasonFile.rules.humidity = {"threshold": 88, "items": ["PART001"]}
        Set tSC = ..LoadFiles(tFiles, "win", .tSeason, .tFaults)
        If tMax = 2 {
            Do $$$AssertStatusOK(tSC, "limit 2: an expiry and a humidity scene are accepted: " _ tFaults.%ToJSON())
            Continue
        }
        Do $$$AssertStatusNotOK(tSC, "limit 1: an expiry and a humidity scene are refused")
        Do ..AssertFaults(tFaults, [{"file": "win/season.json", "path": "$.rules.maxScenesPerDay"}], "limit 1: ")
        Do $$$AssertTrue(tFaults.%Size() && (tFaults.%Get(0).message [ "Day 1 "), "limit 1: the fault names day 1")
    }
}

/// A valid weather sample as a dynamic object: 24 hourly periods of 2026-12-07 at -05:00, each with a humidity of 80 and the percent unit.
ClassMethod GoodSample() As %DynamicObject
{
    Set tPeriods = []
    For h = 0:1:23 {
        Do tPeriods.%Push({"number": (h + 1), "startTime": ("2026-12-07T" _ $Extract(100 + h, 2, 3) _ ":00:00-05:00"), "endTime": ($Select(h < 23: "2026-12-07T" _ $Extract(100 + h + 1, 2, 3), 1: "2026-12-08T00") _ ":00:00-05:00"), "relativeHumidity": {"unitCode": "wmoUnit:percent", "value": 80}})
    }
    Return {"source": "https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly", "fetchedAt": "2026-12-06T10:57:29Z", "coordinates": "40.2641,-76.7954", "properties": {"updateTime": "2026-12-06T09:35:58+00:00", "generatedAt": "2026-12-06T10:57:29+00:00", "periods": (tPeriods)}}
}

/// The files of the one-scene season <b>win</b> whose design names the weather entries <var>weather</var> (a dynamic array of
/// <b>{date, sample}</b>), with the sample file <b>weather/&lt;name&gt;.json</b> holding <var>sample</var> for the name <var>name</var>
/// ("" writes none).
ClassMethod WeatherFiles(weather As %DynamicArray, name As %String, sample As %DynamicObject) As %DynamicObject
{
    Set tFiles = ..WindowFiles({"max": 1, "scenes": [{"id": "w-a", "kind": "expiry"}]})
    Set tSeason = tFiles.%Get("win/season.json")
    Set tSeason.design.weather = weather
    If name '= "" Do tFiles.%Set("weather/" _ name _ ".json", sample)
    Return tFiles
}

/// The weather check of the loader: a season with no weather list, and one whose three days each name a good sample, load with no fault
/// (the sample is in the loaded copy); and each fault of the check is reported once, with its file and path: a date that is not a day of the
/// season, a day named twice, a day with no sample, a sample name that is not kebab-case, a sample with no file, and in the sample file an unknown
/// field, a missing field, a fetch time, source, coordinates, period count, time and unit that are not as the engine reads them, and a humidity
/// out of range.
Method TestTheWeatherSamplesAreChecked()
{
    Set tSC = ..LoadFiles(..WindowFiles({"max": 1, "scenes": [{"id": "w-a", "kind": "expiry"}]}), "win", .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "a season with no weather is accepted: " _ tFaults.%ToJSON())
    Set tDays = [{"date": "2026-12-14", "sample": "nws-a"}, {"date": "2026-12-15", "sample": "nws-a"}, {"date": "2026-12-16", "sample": "nws-a"}]
    Set tSC = ..LoadFiles(..WeatherFiles(tDays, "nws-a", ..GoodSample()), "win", .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "a season whose days all name a good sample is accepted: " _ tFaults.%ToJSON())
    Do $$$AssertEquals($Select($IsObject($Get(tSeason)): tSeason.sampleObjects.Count() _ "|" _ tSeason.sampleObjects.GetAt("nws-a").properties.periods.Count(), 1: "none"), "1|24", "the sample is in the loaded copy, once, with its 24 periods")
    Set tSeasonFile = "win/season.json", tSampleFile = "weather/nws-a.json"
    Set tCases = []
    Do tCases.%Push({"name": "a date that is not a day", "weather": (..Days(tDays, {"date": "2026-12-20", "sample": "nws-a"})), "faults": [{"file": (tSeasonFile), "path": "$.design.weather[3].date"}]})
    Do tCases.%Push({"name": "a day named twice", "weather": (..Days(tDays, {"date": "2026-12-15", "sample": "nws-a"})), "faults": [{"file": (tSeasonFile), "path": "$.design.weather[3].date"}]})
    Do tCases.%Push({"name": "a day with no sample", "weather": [{"date": "2026-12-14", "sample": "nws-a"}, {"date": "2026-12-15", "sample": "nws-a"}], "faults": [{"file": (tSeasonFile), "path": "$.design.weather"}]})
    Do tCases.%Push({"name": "a name that is not kebab-case", "weather": [{"date": "2026-12-14", "sample": "Nws_A"}, {"date": "2026-12-15", "sample": "nws-a"}, {"date": "2026-12-16", "sample": "nws-a"}], "faults": [{"file": (tSeasonFile), "path": "$.design.weather[0].sample"}]})
    Do tCases.%Push({"name": "a sample with no file", "weather": [{"date": "2026-12-14", "sample": "nws-none"}, {"date": "2026-12-15", "sample": "nws-a"}, {"date": "2026-12-16", "sample": "nws-a"}], "faults": [{"file": (tSeasonFile), "path": "$.design.weather[0].sample"}]})
    Set tIter = tCases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tSC = ..LoadFiles(..WeatherFiles(tCase.weather, "nws-a", ..GoodSample()), "win", .tSeason, .tFaults)
        Do $$$AssertStatusNotOK(tSC, tCase.name _ ": refused")
        Do ..AssertFaults(tFaults, tCase.faults, tCase.name _ ": ")
    }
    Set tBad = []
    Do tBad.%Push({"name": "an unknown field", "change": "extra", "path": "$.extra"})
    Do tBad.%Push({"name": "a missing field", "change": "nocoordinates", "path": "$.coordinates"})
    Do tBad.%Push({"name": "a fetch time with no Z", "change": "fetched", "path": "$.fetchedAt"})
    Do tBad.%Push({"name": "a source that is not api.weather.gov", "change": "source", "path": "$.source"})
    Do tBad.%Push({"name": "coordinates of 5 places", "change": "coordinates", "path": "$.coordinates"})
    Do tBad.%Push({"name": "23 periods", "change": "short", "path": "$.properties.periods"})
    Do tBad.%Push({"name": "a start time with no offset", "change": "start", "path": "$.properties.periods[2].startTime"})
    Do tBad.%Push({"name": "an end time with no offset", "change": "end", "path": "$.properties.periods[2].endTime"})
    Do tBad.%Push({"name": "a unit that is not percent", "change": "unit", "path": "$.properties.periods[3].relativeHumidity.unitCode"})
    Do tBad.%Push({"name": "a humidity of 101", "change": "value", "path": "$.properties.periods[4].relativeHumidity.value"})
    Set tIter = tBad.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tSample = ..GoodSample()
        Do ..Spoil(tSample, tCase.change)
        Set tSC = ..LoadFiles(..WeatherFiles(tDays, "nws-a", tSample), "win", .tSeason, .tFaults)
        Do $$$AssertStatusNotOK(tSC, tCase.name _ ": refused")
        Do ..AssertFaults(tFaults, [{"file": (tSampleFile), "path": (tCase.path)}], tCase.name _ ": ")
    }
}

/// <var>entries</var> with <var>extra</var> added at the end, as a new dynamic array.
ClassMethod Days(entries As %DynamicArray, extra As %DynamicObject) As %DynamicArray
{
    Set tList = {}.%FromJSON(entries.%ToJSON())
    Do tList.%Push(extra)
    Return tList
}

/// Plants the fault <var>change</var> in the weather sample <var>sample</var>: <b>extra</b> (an unknown field), <b>nocoordinates</b>, <b>fetched</b>, <b>source</b>,
/// <b>coordinates</b>, <b>short</b> (23 periods), <b>start</b> and <b>end</b> (a time with no offset in period 2), <b>unit</b> (period 3) and <b>value</b> (101 in period 4).
ClassMethod Spoil(sample As %DynamicObject, change As %String)
{
    If change = "extra" Set sample.extra = 1
    If change = "nocoordinates" Do sample.%Remove("coordinates")
    If change = "fetched" Set sample.fetchedAt = "2026-12-06T10:57:29"
    If change = "source" Set sample.source = "https://example.org/forecast"
    If change = "coordinates" Set sample.coordinates = "40.12345,-76.7"
    If change = "short" Do sample.properties.periods.%Pop()
    If change = "start" Set sample.properties.periods.%Get(2).startTime = "2026-12-07T02:00:00"
    If change = "end" Set sample.properties.periods.%Get(2).endTime = "2026-12-07T03:00:00"
    If change = "unit" Set sample.properties.periods.%Get(3).relativeHumidity.unitCode = "wmoUnit:degC"
    If change = "value" Set sample.properties.periods.%Get(4).relativeHumidity.value = 101
}

/// A <b>when</b> entry that is not an object (a string, an array whose first element names a condition, a number,
/// null) is one shape fault at its index, and the semantic checks skip it: the condition, day-window and catch-all
/// checks must not throw on it, and add no fault of their own. The scene <b>sup-all</b> is the catch-all, so the
/// season has no other fault.
Method TestNonObjectConditionsAreSkippedByTheSemanticChecks()
{
    Set tCase = ..Block("Entries")
    Set tSC = ..LoadFiles(tCase.files, tCase.season, .tSeason, .tFaults)
    Do $$$AssertStatusNotOK(tSC, "the season is refused")
    Do $$$AssertNotTrue($IsObject(tSeason), "nothing is accepted")
    Do ..AssertFaults(tFaults, tCase.faults, "")
    Do $$$AssertNotTrue(tFaults.%ToJSON() [ "ObjectScript error", "no unexpected error was caught: " _ tFaults.%ToJSON())
}

/// An unexpected error inside the walk never leaves <method>Load</method> as a thrown error and never as a partial
/// season: it is one fault at the season file, path <b>$</b>, with the error text without its <b>ERROR #n:</b>
/// prefix, and the status is an error with no season. The error is planted: <class>OcuRush.Test.FailingLoader</class>
/// is a loader whose day checks fail with a division by zero, and the season is otherwise valid.
Method TestAnUnexpectedErrorBecomesAFaultNeverAThrow()
{
    Set tDir = ..NewDir(), tThrown = ""
    Set tFiles = {"boom/season.json": {"id": "boom", "title": "A season that breaks the loader", "dayZero": "2026-12-11", "days": [{"date": "2026-12-14", "label": "Monday"}], "design": {"seed": 1, "idPrefix": "BM"}, "rules": {"maxScenesPerDay": 1}, "scenes": []}}
    Do tFiles.%Set(##class(OcuRush.Content.Loader).#ARTFILE, ["late-truck-bay"])
    Do ..WriteFiles(tDir, tFiles)
    Try {
        Set tSC = ##class(OcuRush.Test.FailingLoader).Load(tDir, "boom", .tSeason, .tFaults)
    } Catch tEx {
        Set tThrown = tEx.DisplayString()
    }
    Do $$$AssertEquals(tThrown, "", "Load threw nothing")
    If tThrown '= "" Return
    Do $$$AssertStatusNotOK(tSC, "the season is refused")
    Do $$$AssertNotTrue($IsObject(tSeason), "no partial season is returned")
    Do $$$AssertEquals(tFaults.%Size(), 1, "one fault: " _ tFaults.%ToJSON())
    If 'tFaults.%Size() Return
    Set tFault = tFaults.%Get(0)
    Do $$$AssertEquals(tFault.file _ " " _ tFault.path, "boom/season.json $", "at the season file, path $")
    Do $$$AssertTrue(tFault.message [ "<DIVIDE>", "the fault carries the error: " _ tFault.message)
    Do $$$AssertNotTrue(tFault.message [ "ERROR #", "the error prefix is stripped: " _ tFault.message)
}

/// The Missing season row: an id with no folder, a folder with no season file, and an id that is not kebab-case
/// are one fault at the season file. The folder <b>../bad</b> exists beside the content folder and holds a season
/// file, which the loader must not read.
Method TestAMissingSeasonIsOneFault()
{
    Set tDir = ..NewDir(), tContent = tDir _ "content/"
    Do ##class(%File).CreateDirectoryChain(tContent _ "empty")
    Do ..WriteFiles(tDir, {"bad/season.json": {}})
    For tId = "nope", "empty", "../bad" {
        Set tSC = ##class(OcuRush.Content.Loader).Load(tContent, tId, .tSeason, .tFaults)
        Do $$$AssertStatusNotOK(tSC, tId _ " is refused")
        Do $$$AssertNotTrue($IsObject(tSeason), tId _ ": nothing is accepted")
        Do $$$AssertEquals(tFaults.%Size(), 1, tId _ ": one fault: " _ tFaults.%ToJSON())
        Do $$$AssertEquals(tFaults.%Get(0).file _ " " _ tFaults.%Get(0).path, tId _ "/" _ ##class(OcuRush.Content.Loader).#SEASONFILE _ " $", tId _ ": at its season file, path $")
    }
}

/// The season hash (AD-7): <method>OcuRush.Content.Loader.Hash</method> of a scratch season of known bytes is the hash that
/// <b>ci/season-hash.sh</b> prints for the same files (the 64 hex digits written in this test, computed on the host with the script); the
/// top-level play-through report, a <b>.DS_Store</b> file and a folder that starts with a dot leave it as it is; a report in a
/// subfolder, a changed byte and an added scene file each change it; and a season that has no folder is an error with no hash.
Method TestTheSeasonHashCoversEveryFileButTheReport()
{
    Set tDir = ..NewDir(), tContent = tDir _ "content/"
    Set tQ = """", tIdText = "{" _ tQ _ "id" _ tQ _ ":" _ tQ _ "x" _ tQ _ "}"
    Set tOne = "{" _ tQ _ "a" _ tQ _ ":1}", tTwo = "{" _ tQ _ "a" _ tQ _ ":2}"
    Set tFiles = {"content/x/zeta.txt": "z", "content/x/B.txt": "upper", "content/x/10.json": "ten", "content/x/9.json": "nine", "content/x/a.b": "dot"}
    Do tFiles.%Set("content/x/season.json", tIdText)
    Do tFiles.%Set("content/x/scenes/b.json", "{" _ tQ _ "b" _ tQ _ ":1}")
    Do tFiles.%Set("content/x/scenes/a.json", tOne)
    Do ..WriteFiles(tDir, tFiles)
    Set tSC = ##class(OcuRush.Content.Loader).Hash(tContent, "x", .tHash)
    Do $$$AssertStatusOK(tSC, "the scratch season is hashed")
    Do $$$AssertEquals(tHash, "d81f1cd05e4ed2c6f34f47094bb6decb5d00adf1f5f75cfca1e982c8251b2adc", "the hash is the one ci/season-hash.sh prints for the same files")
    Set tReport = ##class(OcuRush.Content.Loader).#REPORTFILE
    Set tExtra = {"content/x/.DS_Store": "finder", "content/x/.hidden/f": "hidden", "content/x/scenes/.swap": "swap"}
    Do tExtra.%Set("content/x/" _ tReport, "a report")
    Do ..WriteFiles(tDir, tExtra)
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).Hash(tContent, "x", .tSame), "the season is hashed with a report and dot entries")
    Do $$$AssertEquals(tSame, tHash, "the top-level report and the dot entries are left out")
    Set tNestedFiles = {}
    Do tNestedFiles.%Set("content/x/scenes/" _ tReport, "a report in a subfolder")
    Do ..WriteFiles(tDir, tNestedFiles)
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).Hash(tContent, "x", .tNested), "the season is hashed with a report in a subfolder")
    Do $$$AssertNotEquals(tNested, tHash, "a file with the report's name in a subfolder is a season file")
    Do ##class(%File).Delete(tContent _ "x/scenes/" _ tReport)
    Do ..WriteFiles(tDir, {"content/x/scenes/a.json": (tTwo)})
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).Hash(tContent, "x", .tChanged), "the season is hashed after a byte changed")
    Do $$$AssertNotEquals(tChanged, tHash, "a changed byte of a scene file changes the hash")
    Do ..WriteFiles(tDir, {"content/x/scenes/a.json": (tOne), "content/x/scenes/c.json": "c"})
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).Hash(tContent, "x", .tAdded), "the season is hashed after a scene file was added")
    Do $$$AssertNotEquals(tAdded, tHash, "an added scene file changes the hash")
    Do $$$AssertNotEquals(tAdded, tChanged, "and differs from the changed byte's")
    Set tSC = ##class(OcuRush.Content.Loader).Hash(tContent, "nope", .tNone)
    Do $$$AssertStatusNotOK(tSC, "a season with no folder is an error")
    Do $$$AssertEquals(tNone, "", "and has no hash")
}

/// The source hash (AD-7, DW-161): <method>OcuRush.Content.Loader.TreeHash</method> of a scratch tree of known bytes, leaving out its top-level <b>Test</b> folder, is the hash that
/// <b>ci/season-hash.sh &lt;tree&gt; Test</b> prints for the same files (written in this test, computed on the host); a second tree of the same files with no <b>Test</b> folder, hashed with no entry left out, hashes the same, and the first with no entry left out
/// it differs; a byte changed outside <b>Test</b> and a byte changed inside it behave accordingly (the first changes the hash, the second does not); and a folder that does not exist is an error with no hash.
Method TestTheSourceHashLeavesOutTheTests()
{
    Set tDir = ..NewDir(), tTree = tDir _ "src/OcuRush"
    Do ..WriteFiles(tDir, {"src/OcuRush/a.txt": "alpha", "src/OcuRush/Sub/b.txt": "beta", "src/OcuRush/Test/t.txt": "test"})
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).TreeHash(tTree, "Test", .tHash), "the scratch tree is hashed without its Test folder")
    Do $$$AssertEquals(tHash, "3130706d6561987bdbf374d36e2119cb03e4dfe44d12808b60703d7756580062", "the hash is the one ci/season-hash.sh prints for the same files")
    Set tBare = ..NewDir()
    Do ..WriteFiles(tBare, {"src/OcuRush/a.txt": "alpha", "src/OcuRush/Sub/b.txt": "beta"})
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).TreeHash(tBare _ "src/OcuRush", "", .tWithout), "the same tree with no Test folder is hashed with no entry left out")
    Do $$$AssertEquals(tWithout, tHash, "and hashes the same as the tree with its Test folder left out")
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).TreeHash(tTree, "", .tAll), "the tree is hashed with no entry left out")
    Do $$$AssertNotEquals(tAll, tHash, "the Test folder is part of that hash")
    Do ..WriteFiles(tDir, {"src/OcuRush/Test/t.txt": "another test", "src/OcuRush/Test/u.txt": "more"})
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).TreeHash(tTree, "Test", .tTests), "the tree is hashed after its tests changed")
    Do $$$AssertEquals(tTests, tHash, "a changed or added file under Test leaves the hash as it is")
    Do ..WriteFiles(tDir, {"src/OcuRush/Sub/b.txt": "gamma"})
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).TreeHash(tTree, "Test", .tChanged), "the tree is hashed after a byte outside Test changed")
    Do $$$AssertNotEquals(tChanged, tHash, "a changed byte outside Test changes the hash")
    Do $$$AssertStatusNotOK(##class(OcuRush.Content.Loader).TreeHash(tDir _ "nope", "Test", .tNone), "a folder that does not exist is an error")
    Do $$$AssertEquals(tNone, "", "and has no hash")
}

/// The inputs hash (AD-7, DW-188): for a scratch content folder with <b>art-ids.json</b> and the samples <b>a</b>, <b>b</b> and <b>c</b> and a season that names <b>a</b>, <b>b</b> and <b>a</b>,
/// <method>OcuRush.Content.Loader.Inputs</method> lists the art ids and the two distinct samples in the order first named, and <method>OcuRush.Content.Loader.FilesHash</method> of them is the
/// hash that <b>ci/season-hash.sh --inputs</b> prints for the same files (written in this test and in <b>tests/ci/content-gate.test.sh</b>), as is the hash of the art ids alone for a
/// season that names no sample. An edit of the sample no season names leaves it,
/// an edit of a named sample or of the art ids changes it, and a named file that is missing is an error that names it, with no hash.
Method TestTheInputsHashCoversTheArtIdsAndTheNamedSamples()
{
    Set tDir = ..NewDir(), tContent = tDir _ "content/"
    Do ..WriteFiles(tDir, {"content/art-ids.json": ["a", "b"], "content/weather/a.json": "sample a", "content/weather/b.json": "sample b", "content/weather/c.json": "sample c"})
    Set tSeason = ##class(OcuRush.Content.Season).%New()
    Set tSeason.design = ##class(OcuRush.Content.Design).%New()
    For tName = "a", "b", "a" {
        Set tDay = ##class(OcuRush.Content.WeatherDay).%New()
        Set tDay.sample = tName
        Do tSeason.design.weather.Insert(tDay)
    }
    Set tInputs = ##class(OcuRush.Content.Loader).Inputs(tSeason)
    Do $$$AssertEquals(tInputs.%ToJSON(), "[""" _ ##class(OcuRush.Content.Loader).#ARTFILE _ """,""weather/a.json"",""weather/b.json""]", "the art ids, then each named sample once, in the order first named")
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).FilesHash(tContent, tInputs, .tHash), "the inputs are hashed")
    Do $$$AssertEquals(tHash, "376fa98b531cab77efe9ab7dbb2c61f9d8f3d86a0e3f1eee3cdc643933199f7d", "the hash is the one ci/season-hash.sh --inputs prints for the same files")
    Set tNoWeather = ##class(OcuRush.Content.Season).%New()
    Set tNoWeather.design = ##class(OcuRush.Content.Design).%New()
    Set tArtOnly = ##class(OcuRush.Content.Loader).Inputs(tNoWeather)
    Do $$$AssertEquals(tArtOnly.%ToJSON(), "[""" _ ##class(OcuRush.Content.Loader).#ARTFILE _ """]", "a season that names no sample has the art ids alone")
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).FilesHash(tContent, tArtOnly, .tArtOnlyHash), "the art ids alone are hashed")
    Do $$$AssertEquals(tArtOnlyHash, "6e9f63b9c51a7537cc71e77afc6999df48e8a40d46764e3dd329f630f95aa390", "the hash is the one ci/season-hash.sh --inputs prints for a season that names no sample")
    Do ..WriteFiles(tDir, {"content/weather/c.json": "another sample"})
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).FilesHash(tContent, tInputs, .tUnnamed), "the inputs are hashed after the unnamed sample changed")
    Do $$$AssertEquals(tUnnamed, tHash, "a sample no season names leaves the hash as it is")
    Do ..WriteFiles(tDir, {"content/weather/b.json": "changed"})
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).FilesHash(tContent, tInputs, .tSample), "the inputs are hashed after a named sample changed")
    Do $$$AssertNotEquals(tSample, tHash, "a named sample changes the hash")
    Do ..WriteFiles(tDir, {"content/weather/b.json": "sample b", "content/art-ids.json": ["a"]})
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).FilesHash(tContent, tInputs, .tArt), "the inputs are hashed after the art ids changed")
    Do $$$AssertNotEquals(tArt, tHash, "the art ids change the hash")
    Do $$$AssertNotEquals(tArt, tSample, "and differently from the sample")
    Do ##class(%File).Delete(tContent _ "weather/b.json")
    Set tSC = ##class(OcuRush.Content.Loader).FilesHash(tContent, tInputs, .tNone)
    Do $$$AssertStatusNotOK(tSC, "a named file that is missing is an error")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "weather/b.json", "that names the file")
    Do $$$AssertEquals(tNone, "", "and has no hash")
}

/// <method>OcuRush.Content.Loader.WriteReport</method> writes the report as UTF-8 JSON into the season folder, replaces a report that is already
/// there (the second write leaves only the second report), and is an error, writing nothing, for a season that has no folder.
Method TestTheReportIsWrittenAndReplaced()
{
    Set tDir = ..NewDir(), tContent = tDir _ "content/"
    Do ..WriteFiles(tDir, {"content/x/season.json": "{}"})
    Set tName = tContent _ "x/" _ ##class(OcuRush.Content.Loader).#REPORTFILE
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).WriteReport(tContent, "x", {"result": "pass", "text": "a long first report text"}), "the first report is written")
    Do $$$AssertEquals({}.%FromJSON(..Bytes(tName)).result, "pass", "the first report is JSON that says pass")
    Do $$$AssertStatusOK(##class(OcuRush.Content.Loader).WriteReport(tContent, "x", {"result": "fail"}), "the second report is written")
    Set tSecond = {}.%FromJSON(..Bytes(tName))
    Do $$$AssertEquals(tSecond.result, "fail", "the file holds the second report")
    Do $$$AssertEquals(tSecond.%IsDefined("text"), 0, "and nothing of the first")
    Do $$$AssertStatusNotOK(##class(OcuRush.Content.Loader).WriteReport(tContent, "nope", {"result": "pass"}), "a season with no folder is an error")
    Do $$$AssertNotTrue(##class(%File).DirectoryExists(tContent _ "nope"), "and no folder was made")
}

/// The files of a season of eight days with one expiry scene, allowed on day 1 only, whose first option has the effect <var>effect</var>, for the later-effect checks. The
/// scene can occur on day 1 only, so every later effect of 1 to 7 days falls due inside the season.
ClassMethod LaterFiles(effect As %DynamicObject) As %DynamicObject
{
    Set tFiles = ..WindowFiles({"max": 1, "scenes": [{"id": "w-a", "kind": "expiry", "when": [{"condition": "day-at-most", "value": 1}]}]})
    Set tFiles.%Get("win/scenes/w-a.json").options.%Get(0).effects = [(effect)]
    Set tFiles.%Get("win/season.json").days = ..EightDays()
    Return tFiles
}

/// The eight days of a season, Monday 2026-12-14 to Monday 2026-12-21 (a label holds no digit).
ClassMethod EightDays() As %DynamicArray
{
    Set tDays = [], tNames = $ListBuild("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday", "Monday")
    For tDay = 14:1:21 {
        Do tDays.%Push({"date": ("2026-12-" _ tDay), "label": ($List(tNames, tDay - 13))})
    }
    Return tDays
}

/// A later effect is checked (Story 3.4, AD-6): <b>after</b> and <b>overnight</b> come together on a verb the vocabulary's <b>later</b> entry lists, <b>after</b> is 1 to 7, and the
/// line uses only the later slots, holds no digit, has balanced braces and is at most 512 characters; any other verb keeps the fault of a parameter it does not take, for both keys. A good later effect, and the
/// fixture's two, are accepted. Each refusal is exactly one fault at the file and the JSON path, with the ruled words where the story ruled them.
Method TestALaterEffectIsChecked()
{
    Set tLine = "Lot {lot} stayed overnight."
    Set tMax = $Translate($Justify("", ##class(OcuRush.Content.Effect).#OVERNIGHTMAX), " ", "x")
    Do $$$AssertEquals(##class(OcuRush.Content.Effect).#OVERNIGHTMAX _ "|" _ ##class(OcuRush.Engine.Composer).#OVERNIGHTMAX, "512|512", "the one bound is 512 characters, and the composer reads it from the content's effect")
    Set tPath = "$.options[0].effects[0]."
    Set tCases = [
        {"name": "after and overnight", "effect": {"verb": "write-off-lot", "share": 50, "after": 1, "overnight": (tLine)}, "faults": []},
        {"name": "after 7", "effect": {"verb": "write-off-lot", "share": 50, "after": 7, "overnight": (tLine)}, "faults": []},
        {"name": "an overnight line of 512 characters", "effect": {"verb": "write-off-lot", "share": 50, "after": 1, "overnight": (tMax)}, "faults": []},
        {"name": "an overnight line of 513 characters", "effect": {"verb": "write-off-lot", "share": 50, "after": 1, "overnight": (tMax _ "x")}, "faults": [{"path": "overnight", "text": "The overnight line is longer than 512 characters."}]},
        {"name": "after without overnight", "effect": {"verb": "write-off-lot", "share": 50, "after": 1}, "faults": [{"path": "overnight", "text": "A later effect needs both after and overnight."}]},
        {"name": "overnight without after", "effect": {"verb": "write-off-lot", "share": 50, "overnight": (tLine)}, "faults": [{"path": "after", "text": "A later effect needs both after and overnight."}]},
        {"name": "after 0", "effect": {"verb": "write-off-lot", "share": 50, "after": 0, "overnight": (tLine)}, "faults": [{"path": "after", "text": "The value must be between 1 and 7."}]},
        {"name": "after 8", "effect": {"verb": "write-off-lot", "share": 50, "after": 8, "overnight": (tLine)}, "faults": [{"path": "after", "text": "The value must be between 1 and 7."}]},
        {"name": "a verb that cannot be scheduled", "effect": {"verb": "sell-lot", "share": 50, "price": 50, "after": 1, "overnight": (tLine)}, "faults": [{"path": "after", "text": "The verb sell-lot does not take the parameter after."}, {"path": "overnight", "text": "The verb sell-lot does not take the parameter overnight."}]},
        {"name": "an unknown slot", "effect": {"verb": "write-off-lot", "share": 50, "after": 1, "overnight": "Lot {lot} is worth {value}."}, "faults": [{"path": "overnight", "text": "The slot value is not a slot of this kind."}]},
        {"name": "a slot of a scene only", "effect": {"verb": "write-off-lot", "share": 50, "after": 1, "overnight": "Lot {nextLot} stayed."}, "faults": [{"path": "overnight", "text": "The slot nextLot is not a slot of this kind."}]},
        {"name": "unbalanced braces", "effect": {"verb": "write-off-lot", "share": 50, "after": 1, "overnight": "Lot {lot stayed."}, "faults": [{"path": "overnight", "text": "The braces do not balance."}]},
        {"name": "a digit", "effect": {"verb": "write-off-lot", "share": 50, "after": 1, "overnight": "Half of lot {lot} was lost in 1 night."}, "faults": [{"path": "overnight", "text": "The text holds a digit: write a figure as a slot, or mark the object literal."}]}
    ]
    Set tIter = tCases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tSC = ..LoadFiles(..LaterFiles(tCase.effect), "win", .tSeason, .tFaults)
        Set tWant = []
        Set tFaultIter = tCase.faults.%GetIterator()
        While tFaultIter.%GetNext(, .tFault) {
            Do tWant.%Push({"file": "win/scenes/w-a.json", "path": (tPath _ tFault.path)})
        }
        If tWant.%Size() = 0 {
            Do $$$AssertStatusOK(tSC, tCase.name _ ": accepted")
            Do $$$AssertEquals(tFaults.%Size(), 0, tCase.name _ ": no fault")
            Continue
        }
        Do $$$AssertStatusNotOK(tSC, tCase.name _ ": refused")
        Do $$$AssertNotTrue($IsObject($Get(tSeason)), tCase.name _ ": nothing is accepted")
        Do ..AssertFaults(tFaults, tWant, tCase.name _ ": ")
        Set tFaultIter = tCase.faults.%GetIterator()
        While tFaultIter.%GetNext(, .tFault) {
            Set tFound = 0, tGot = tFaults.%GetIterator()
            While tGot.%GetNext(, .tGotFault) {
                If (tGotFault.path = (tPath _ tFault.path)) && (tGotFault.message = tFault.text) Set tFound = 1
            }
            Do $$$AssertTrue(tFound, tCase.name _ ": the fault at " _ tFault.path _ " says the ruled words")
        }
    }
    Set tSC = ##class(OcuRush.Content.Loader).Load(##class(OcuRush.Engine.Config).Root() _ "content/", "fixture-3day", .tFixture, .tFixtureFaults)
    Do $$$AssertStatusOK(tSC, "the fixture is accepted")
    Set tLater = 0, tScenes = 1
    For tScenes = 1:1:tFixture.sceneObjects.Count() {
        Set tScene = tFixture.sceneObjects.GetAt(tScenes)
        For j = 1:1:tScene.options.Count() {
            Set tEffects = tScene.options.GetAt(j).effects
            For k = 1:1:tEffects.Count() {
                If tEffects.GetAt(k).after '= "" Set tLater = tLater + 1
            }
        }
    }
    Do $$$AssertEquals(tLater, 2, "the fixture has two later effects")
}

/// A later effect must fall due inside the season (AD-6, DW-145): the check reads the latest day a scene can occur on from its day conditions alone, and a later effect that would fall due
/// after the season's last day is one fault at the effect's <b>after</b>, in the ruled words, once; a scene bounded by <b>day-at-most</b> is accepted; a scene gated only on an
/// option is bounded by no day condition, so it is refused; an effect of a verb that takes no <b>after</b> and an <b>after</b> that is not a whole number each draw the one
/// fault of the shape and parameter checks at the same path, and none from this check; and the fixture is accepted.
Method TestALaterEffectMustFallDueInTheSeason()
{
    Set tFile = "win/scenes/w-a.json"
    Set tPath = "$.options[0].effects[0].after"
    Set tCases = [
        {"name": "past the end", "when": [{"condition": "day-at-least", "value": 5}], "after": 1, "days": 5, "text": "On day 5 this later effect would fall due on day 6, after the season's last day, day 5, so it would never be applied."},
        {"name": "bounded", "when": [{"condition": "day-at-most", "value": 4}], "after": 1, "days": 5, "text": ""},
        {"name": "bounded, still too late", "when": [{"condition": "day-at-most", "value": 4}], "after": 2, "days": 5, "text": "On day 4 this later effect would fall due on day 6, after the season's last day, day 5, so it would never be applied."},
        {"name": "gated, unbounded days", "when": [{"condition": "option-chosen", "option": "w-c-b"}], "after": 1, "days": 3, "text": "On day 3 this later effect would fall due on day 4, after the season's last day, day 3, so it would never be applied."},
        {"name": "a verb that cannot be scheduled, past the end", "when": [{"condition": "day-at-least", "value": 5}], "effect": {"verb": "sell-lot", "share": 50, "price": 50, "after": 1}, "days": 5, "text": "The verb sell-lot does not take the parameter after."},
        {"name": "an after that is not a whole number, past the end", "when": [{"condition": "day-at-least", "value": 5}], "effect": {"verb": "write-off-lot", "share": 50, "after": 1.5, "overnight": "Lot {lot} stayed overnight."}, "days": 5, "text": "The value must be an integer."}
    ]
    Set tIter = tCases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tFiles = ..WindowFiles({"max": 1, "scenes": [{"id": "w-a", "kind": "expiry", "when": (tCase.when)}, {"id": "w-c", "kind": "expiry"}]})
        Set tEffect = $Select(tCase.%IsDefined("effect"): tCase.effect, 1: {"verb": "write-off-lot", "share": 50, "after": (tCase.after), "overnight": "Lot {lot} stayed overnight."})
        Set tFiles.%Get(tFile).options.%Get(0).effects = [(tEffect)]
        Set tDays = ..EightDays(), tSeason = tFiles.%Get("win/season.json")
        Set tSeason.days = []
        For tDay = 1:1:tCase.days {
            Do tSeason.days.%Push(tDays.%Get(tDay - 1))
        }
        Set tSC = ..LoadFiles(tFiles, "win", .tLoaded, .tFaults)
        If tCase.text = "" {
            Do $$$AssertStatusOK(tSC, tCase.name _ ": accepted: " _ tFaults.%ToJSON())
            Continue
        }
        Do $$$AssertStatusNotOK(tSC, tCase.name _ ": refused")
        Do $$$AssertNotTrue($IsObject($Get(tLoaded)), tCase.name _ ": nothing is accepted")
        Do ..AssertFaults(tFaults, [{"file": (tFile), "path": (tPath)}], tCase.name _ ": ")
        Do $$$AssertTrue(tFaults.%Size() && (tFaults.%Get(0).message = tCase.text), tCase.name _ ": the fault says the ruled words")
    }
    Set tSC = ##class(OcuRush.Content.Loader).Load(##class(OcuRush.Engine.Config).Root() _ "content/", "fixture-3day", .tFixture, .tFixtureFaults)
    Do $$$AssertStatusOK(tSC, "the fixture is accepted, its two later effects bounded by day 2")
}

/// The files of a season of the scenes <b>w-a</b> and <b>w-b</b> (both of the kind expiry, <b>w-a</b> with no condition, so every day has a scene) and the scene <b>w-g</b> with
/// the trigger conditions <var>when</var>, declared at the place <var>place</var> (<b>last</b> or <b>first</b>).
ClassMethod GatedFiles(when As %DynamicArray, place As %String = "last") As %DynamicObject
{
    Set tScenes = [{"id": "w-a", "kind": "expiry"}, {"id": "w-b", "kind": "expiry"}]
    Set tGated = {"id": "w-g", "kind": "expiry", "when": (when)}
    If place = "first" {
        Set tScenes = [(tGated), {"id": "w-a", "kind": "expiry"}, {"id": "w-b", "kind": "expiry"}]
    } Else {
        Do tScenes.%Push(tGated)
    }
    Return ..WindowFiles({"max": 1, "scenes": (tScenes)})
}

/// A condition that takes an option is checked (AD-6, Story 5.2): an option id of the season, whichever scene declares it and wherever the gated scene is declared, is accepted;
/// an option that is missing or empty, one the season does not have and a value given with the option are each refused with exactly one fault, at the scene file and the path of the field, in the
/// ruled words (an option that is not a string is the shape check's one fault at the same path); a condition that takes a value is refused for an option it was given and for a value it lacks; and the fixture is still accepted.
Method TestAnOptionChosenConditionIsChecked()
{
    Set tFile = "win/scenes/w-g.json"
    Set tGood = [{"condition": "option-chosen", "option": "w-a-b"}, {"condition": "day-at-least", "value": 2}]
    Set tSC = ..LoadFiles(..GatedFiles(tGood), "win", .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "a known option of an earlier scene is accepted: " _ tFaults.%ToJSON())
    Do $$$AssertEquals(tSeason.sceneObjects.GetAt(3).trigger.when.GetAt(1).option, "w-a-b", "the loaded condition holds its option")
    Set tSC = ..LoadFiles(..GatedFiles([{"condition": "option-chosen", "option": "w-g-a"}]), "win", .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "an option of the gated scene itself is an option of the season: " _ tFaults.%ToJSON())
    Set tSC = ..LoadFiles(..GatedFiles([{"condition": "option-chosen", "option": "w-b-a"}], "first"), "win", .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "an option of a scene declared later is accepted: " _ tFaults.%ToJSON())
    Set tCases = [
        {"name": "no option", "when": [{"condition": "option-chosen"}], "path": "$.on.when[0].option", "text": "The condition option-chosen needs an option."},
        {"name": "unknown option", "when": [{"condition": "option-chosen", "option": "no-such-option"}], "path": "$.on.when[0].option", "text": "The option no-such-option is not an option of this season."},
        {"name": "empty option", "when": [{"condition": "option-chosen", "option": ""}], "path": "$.on.when[0].option", "text": "The condition option-chosen needs an option."},
        {"name": "null option", "when": [{"condition": "option-chosen", "option": null}], "path": "$.on.when[0].option", "text": ""},
        {"name": "number option", "when": [{"condition": "option-chosen", "option": 5}], "path": "$.on.when[0].option", "text": ""},
        {"name": "option with a value", "when": [{"condition": "option-chosen", "option": "w-a-b", "value": 1}], "path": "$.on.when[0].value", "text": "The condition option-chosen takes an option, not a value."},
        {"name": "option on a day condition", "when": [{"condition": "day-at-least", "value": 1, "option": "w-a-b"}], "path": "$.on.when[0].option", "text": "The condition day-at-least takes a value, not an option."},
        {"name": "no value", "when": [{"condition": "units-at-least"}], "path": "$.on.when[0].value", "text": "The condition units-at-least needs a value."},
        {"name": "second condition", "when": [{"condition": "day-at-most", "value": 3}, {"condition": "option-chosen", "option": "nowhere"}], "path": "$.on.when[1].option", "text": "The option nowhere is not an option of this season."}
    ]
    Set tIter = tCases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tSC = ..LoadFiles(..GatedFiles(tCase.when), "win", .tSeason, .tFaults)
        Do $$$AssertStatusNotOK(tSC, tCase.name _ ": refused")
        Do $$$AssertNotTrue($IsObject($Get(tSeason)), tCase.name _ ": nothing is accepted")
        Do ..AssertFaults(tFaults, [{"file": (tFile), "path": (tCase.path)}], tCase.name _ ": ")
        If tCase.text '= "" Do $$$AssertTrue(tFaults.%Size() && (tFaults.%Get(0).message = tCase.text), tCase.name _ ": the fault says the ruled words")
    }
    Set tSC = ##class(OcuRush.Content.Loader).Load(##class(OcuRush.Engine.Config).Root() _ "content/", "fixture-3day", .tFixture, .tFixtureFaults)
    Do $$$AssertStatusOK(tSC, "the fixture is still accepted")
}

}
