/// Pins the content vocabulary and the schema classes (AD-6) by reading the class dictionary and the vocabulary
/// only: the verbs of the vocabulary are exactly the verb classes of <b>OcuRush.Engine.Effect</b>, the effect
/// schema holds every verb parameter, every schema class refuses unknown fields, and the event kinds are the
/// closed list of AD-2.
Class OcuRush.Test.ContentVocabulary Extends %UnitTest.TestCase
{

/// The package of the verb classes.
Parameter VERBPACKAGE = "OcuRush.Engine.Effect.";

/// The base class of the verb classes.
Parameter VERBBASE = "OcuRush.Engine.EffectVerb";

/// The package of the schema classes.
Parameter SCHEMAPACKAGE = "OcuRush.Content.";

/// The PascalCase of the verb <var>verb</var>: <b>write-off-lot</b> is <b>WriteOffLot</b>.
ClassMethod Pascal(verb As %String) As %String
{
    Set tName = ""
    For i = 1:1:$Length(verb, "-") {
        Set tPart = $Piece(verb, "-", i)
        Set tName = tName _ $ZConvert($Extract(tPart), "U") _ $Extract(tPart, 2, *)
    }
    Return tName
}

/// The names of the compiled classes whose names start with <var>prefix</var>, sorted, as a dynamic array.
ClassMethod ClassesStartingWith(prefix As %String) As %DynamicArray
{
    Set tNames = []
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Name FROM %Dictionary.CompiledClass WHERE Name %STARTSWITH ? ORDER BY Name", prefix)
    While tRS.%Next() {
        Do tNames.%Push(tRS.%Get("Name"))
    }
    Return tNames
}

/// The members of the dynamic array <var>list</var> as a sorted, comma separated text.
ClassMethod Sorted(list As %DynamicArray) As %String
{
    Set tIter = list.%GetIterator()
    While tIter.%GetNext(, .tItem) {
        Set tSet(tItem) = ""
    }
    Set tText = "", tItem = ""
    For {
        Set tItem = $Order(tSet(tItem))
        If tItem = "" Quit
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tItem
    }
    Return tText
}

/// AC 3: the verbs of the vocabulary equal the verbs of the classes of the verb package, and each class is named
/// for its verb in PascalCase and extends the verb base.
Method TestVerbsMatchEffectClasses()
{
    Set tVerbs = []
    Set tIter = ##class(OcuRush.Content.Vocabulary).Get().verbs.%GetIterator()
    While tIter.%GetNext(.tVerb) {
        Do tVerbs.%Push(tVerb)
    }
    Set tClassVerbs = [], tNames = ..ClassesStartingWith(..#VERBPACKAGE)
    Set tIter = tNames.%GetIterator()
    While tIter.%GetNext(, .tName) {
        Set tParam = ##class(%Dictionary.CompiledParameter).%OpenId(tName _ "||VERB")
        Set tVerb = $Select($IsObject(tParam): tParam.Default, 1: "")
        Do tClassVerbs.%Push(tVerb)
        Do $$$AssertEquals(tName, ..#VERBPACKAGE _ ..Pascal(tVerb), "the class name is the PascalCase of its verb " _ tVerb)
        Set tDef = ##class(%Dictionary.CompiledClass).%OpenId(tName)
        Do $$$AssertTrue(tDef.PrimarySuper [ ("~" _ ..#VERBBASE _ "~"), tName _ " extends " _ ..#VERBBASE)
    }
    Do $$$AssertTrue(tVerbs.%Size() > 0, "the vocabulary lists verbs")
    Do $$$AssertEquals(..Sorted(tVerbs), ..Sorted(tClassVerbs), "the vocabulary verbs equal the verbs of the classes")
}

/// Every verb parameter of the vocabulary is a property of the effect schema class, and its type is a parameter type.
Method TestEffectSchemaCoversEveryVerbParameter()
{
    Set tVocabulary = ##class(OcuRush.Content.Vocabulary).Get()
    Set tIter = tVocabulary.verbs.%GetIterator()
    While tIter.%GetNext(.tVerb, .tDef) {
        Set tParams = tDef.params.%GetIterator()
        While tParams.%GetNext(.tName, .tType) {
            Do $$$AssertTrue(##class(%Dictionary.CompiledProperty).%ExistsId(..#SCHEMAPACKAGE _ "Effect||" _ tName), tVerb _ ": " _ tName _ " is a property of the effect schema")
            Do $$$AssertTrue(tVocabulary.paramTypes.%IsDefined(tType), tVerb _ ": " _ tName _ " has the known type " _ tType)
        }
    }
}

/// Every schema class extends the JSON adaptor and refuses unknown fields; the adaptor does refuse one.
Method TestSchemaClassesRefuseUnknownFields()
{
    Set tNames = ..ClassesStartingWith(..#SCHEMAPACKAGE), tChecked = 0
    Set tIter = tNames.%GetIterator()
    While tIter.%GetNext(, .tName) {
        If (tName = (..#SCHEMAPACKAGE _ "Loader")) || (tName = (..#SCHEMAPACKAGE _ "Vocabulary")) Continue
        Set tChecked = tChecked + 1
        Set tDef = ##class(%Dictionary.CompiledClass).%OpenId(tName)
        Do $$$AssertTrue($ListFind($ListFromString(tDef.Super), "%JSON.Adaptor") > 0, tName _ " extends %JSON.Adaptor")
        Set tParam = ##class(%Dictionary.CompiledParameter).%OpenId(tName _ "||%JSONIGNOREINVALIDFIELD")
        Do $$$AssertEquals($Select($IsObject(tParam): tParam.Default, 1: "missing"), 0, tName _ " keeps %JSONIGNOREINVALIDFIELD = 0")
    }
    Do $$$AssertTrue(tChecked >= 9, "the schema classes were found: " _ tChecked)
    Set tOption = ##class(OcuRush.Content.Option).%New()
    Do $$$AssertStatusNotOK(tOption.%JSONImport({"id": "a", "label": "b", "outcome": "c", "shade": "d"}), "an option with an unknown field is refused")
}

/// The event kinds are the closed list of AD-2.
Method TestEventKindsAreTheClosedList()
{
    Do $$$AssertEquals(..Sorted(##class(OcuRush.Content.Vocabulary).Get().kinds), "expiry,humidity,supplier", "the event kinds")
}

/// Every verb the vocabulary lets a later effect schedule (Story 3.4) is a verb of a lot, whose class exists and whose <b>Writes</b> lists no product row, so that working it out
/// on a later day writes only the lot's quantity and the ledger; each is a verb of the vocabulary, <b>days</b> is a parameter type of 1 to 7, and each later slot is a text of the
/// engine's composer: no verb of a truck is listed.
Method TestEveryLaterVerbWritesNoProductRow()
{
    Set tVocabulary = ##class(OcuRush.Content.Vocabulary).Get()
    Set tLater = ##class(OcuRush.Content.Vocabulary).Later()
    Do $$$AssertEquals(tLater.verbs.%Size() > 0, 1, "the vocabulary lists later verbs")
    Do $$$AssertEquals(tVocabulary.paramTypes.days.min _ "-" _ tVocabulary.paramTypes.days.max, "1-7", "the days of a later effect run from 1 to 7")
    Do $$$AssertEquals(..Sorted(tLater.slots), "amount,date,item,lot,units", "the slots of an overnight line")
    Set tFacts = {"lot": "LOT-1", "item": "PART010", "quantity": 1804, "value": 9922, "linesQuantity": 1804}
    Set tIter = tLater.verbs.%GetIterator()
    While tIter.%GetNext(, .tVerb) {
        Kill tWrites, tUnits, tLines
        Do $$$AssertTrue(tVocabulary.verbs.%IsDefined(tVerb), tVerb _ " is a verb of the vocabulary")
        Set tDef = tVocabulary.verbs.%Get(tVerb)
        Do $$$AssertEquals(tDef.kinds.%Get(0) '= "supplier", 1, tVerb _ " is not a verb of a truck")
        Set tEffect = {"verb": (tVerb)}
        Set tParams = tDef.params.%GetIterator()
        While tParams.%GetNext(.tName) {
            Do tEffect.%Set(tName, 50, "number")
        }
        Set tClass = ..#VERBPACKAGE _ ..Pascal(tVerb)
        Do $$$AssertTrue(##class(%Dictionary.CompiledClass).%ExistsId(tClass), tVerb _ " has the class " _ tClass)
        Do $$$AssertStatusOK($ClassMethod(tClass, "Writes", tEffect, tFacts, 0, .tWrites), tVerb _ " works out its writes")
        Do $$$AssertTrue($IsObject($Get(tWrites)), tVerb _ " gives its writes as a list")
        Do $$$AssertEquals($Select($IsObject($Get(tWrites)): tWrites.%Size(), 1: "none"), 0, tVerb _ " writes no product row")
        Do $$$AssertStatusOK($ClassMethod(tClass, "Lines", tEffect, tFacts, 1804, .tUnits, .tLines), tVerb _ " works out its lines")
    }
}

}
