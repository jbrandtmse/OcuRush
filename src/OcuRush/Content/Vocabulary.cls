/// The closed vocabularies of a season's content: event kinds, moods, trigger conditions, text slots, effect
/// verbs and effect parameter types. The vocabularies are engine-owned. A new entry is an engine story, never
/// a content change (AD-6): the loader refuses every name that is not listed here, and the verbs are checked
/// against the classes of <b>OcuRush.Engine.Effect</b> by a unit test. Content depends on nothing of ours, so
/// this class reads only its own XData.
Class OcuRush.Content.Vocabulary Extends %RegisteredObject
{

/// The vocabulary as a dynamic object: <b>kinds</b>, <b>figures</b> (the day-0 figures a season's design may list as exceptions), <b>moods</b>, <b>conditions</b> (name to
/// <b>kinds</b>; for a day condition, <b>day</b> as <b>from</b> or <b>to</b>: the condition holds on the game
/// days from its value on, or up to its value, both included, where game day 1 is the first day after day 0; and <b>takes</b>, what the
/// condition's object holds besides its name: <b>value</b> (the default, an integer) or <b>option</b> (the id of an option of the season: the condition holds when
/// an applied decision on an earlier day of the same game took it)),
/// <b>slots</b> (kind to slot
/// names, <b>*</b> for every kind), <b>verbs</b> (name to <b>kinds</b> and <b>params</b>, parameter name to
/// type), <b>paramTypes</b> (type to <b>min</b> and <b>max</b>) and <b>later</b> (<b>verbs</b>, the verbs whose effect may be scheduled for a later
/// day, and <b>slots</b>, the slots of the overnight line of such a later effect; see <method>Later</method>).
ClassMethod Get() As %DynamicObject
{
    Set tXData = ##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||Vocabulary")
    If '$IsObject(tXData) $$$ThrowStatus($$$ERROR($$$GeneralError, "The vocabulary XData is missing from " _ $CLASSNAME() _ "."))
    Return {}.%FromJSON(tXData.Data)
}

/// The conditions allowed for an event of kind <var>kind</var> as a dynamic object (condition name to its
/// definition): those whose kinds list names <b>*</b> or <var>kind</var>.
ClassMethod Conditions(kind As %String) As %DynamicObject
{
    Set tConditions = ..Get().conditions, tResult = {}
    Set tIter = tConditions.%GetIterator()
    While tIter.%GetNext(.tName, .tDef) {
        Set tKinds = tDef.kinds, tAllowed = 0
        For i = 0:1:tKinds.%Size() - 1 {
            If (tKinds.%Get(i) = "*") || (tKinds.%Get(i) = kind) Set tAllowed = 1
        }
        If tAllowed Do tResult.%Set(tName, tDef)
    }
    Return tResult
}

/// The slot names a text of an event of kind <var>kind</var> may use, as a dynamic array: the entries
/// for <b>*</b> first, then the kind's.
ClassMethod Slots(kind As %String) As %DynamicArray
{
    Set tSlots = ..Get().slots, tResult = []
    For tKey = "*", kind {
        If (tKey = kind) && (kind = "*") Continue
        If tSlots.%GetTypeOf(tKey) '= "array" Continue
        For i = 0:1:tSlots.%Get(tKey).%Size() - 1 {
            Do tResult.%Push(tSlots.%Get(tKey).%Get(i))
        }
    }
    Return tResult
}

/// The vocabulary's <b>later</b> entry as a dynamic object (Story 3.4): <b>verbs</b>, the names of the verbs an effect may carry <b>after</b> and
/// <b>overnight</b> for (a later effect), and <b>slots</b>, the slot names the effect's overnight line may use. The effect's <b>after</b> is of the
/// parameter type <b>days</b>.
ClassMethod Later() As %DynamicObject
{
    Return ..Get().later
}

XData Vocabulary [ MimeType = application/json ]
{
{
  "kinds": ["supplier", "expiry", "humidity"],
  "figures": ["units", "lots", "expiredLots", "expiredUnits", "expiringLots", "expiringUnits", "expiringShare", "items", "nextLots", "onTime"],
  "moods": ["calm", "tense", "urgent"],
  "conditions": {
    "day-at-least": {"kinds": ["*"], "day": "from"},
    "day-at-most": {"kinds": ["*"], "day": "to"},
    "units-at-least": {"kinds": ["expiry"]},
    "days-left-at-most": {"kinds": ["expiry"]},
    "option-chosen": {"kinds": ["*"], "takes": "option"}
  },
  "slots": {
    "*": ["date"],
    "expiry": ["item", "lot", "units", "expiresOn", "daysLeft", "value", "nextLot", "nextUnits", "nextExpiresOn", "nextDaysLeft"],
    "supplier": ["supplier", "units", "worth", "due", "arrives", "onTime", "delivered", "share"],
    "humidity": ["peak", "threshold", "forecast", "fetchedAt", "source", "item", "lot", "units", "value", "expiresOn"]
  },
  "verbs": {
    "sell-lot": {"kinds": ["expiry"], "params": {"share": "percent", "price": "percent"}},
    "write-off-lot": {"kinds": ["expiry"], "params": {"share": "percent"}},
    "donate-lot": {"kinds": ["expiry"], "params": {"share": "percent"}},
    "expedite-truck": {"kinds": ["supplier"], "params": {"fee": "percent"}},
    "reorder-elsewhere": {"kinds": ["supplier"], "params": {"fee": "percent"}},
    "cancel-truck": {"kinds": ["supplier"], "params": {"fee": "percent"}},
    "dry-lot": {"kinds": ["humidity"], "params": {"fee": "percent"}},
    "sell-damp-lot": {"kinds": ["humidity"], "params": {"share": "percent", "price": "percent"}}
  },
  "paramTypes": {
    "percent": {"min": 1, "max": 100},
    "days": {"min": 1, "max": 7}
  },
  "later": {
    "verbs": ["write-off-lot", "dry-lot"],
    "slots": ["date", "item", "lot", "units", "amount"]
  }
}
}

}
