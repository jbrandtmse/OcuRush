/// Tests of the game's custom objects and their cubes on an installed instance: the list
/// <class>OcuRush.Install.CustomObjects</class> (its rules and its shapes), the plan
/// <method>OcuRush.Product.DataModel.CustomObjectPlan</method>, the create-only call
/// <method>OcuRush.Product.DataModel.EnsureCustomObjects</method>, the install steps, and the cubes over rows written
/// through the product's documented data API. The data model calls go through
/// <class>OcuRush.Product.DataModel</class> and the cube builds through <class>OcuRush.Product.Cubes</class>. Test records have uids that start <b>OCRTEST-1-6-</b> and are deleted,
/// with a cube rebuild, after each test. A custom object can never be removed, so the tests that make a scratch
/// object (<b>OcrTestAdd</b>, <b>OcrTestDiff</b> and <b>OcrTestNone</b> with a number) leave it on the instance; run
/// them only on a throwaway stack.
Class OcuRush.Test.CustomObjects Extends OcuRush.Test.ScratchCase
{

/// The attribute names the product adds itself.
Parameter PRODUCTNAMES = "uid,recordCreatedTime,lastUpdatedTime";

/// The characters the product refuses in a description (measured).
Parameter BADDESCRIPTION = ":_%+=-";

/// The shapes the list must have: one line per object, each attribute as name, type, maximum length (String only)
/// and required flag, in list order.
XData Shapes [ MimeType = application/json ]
{
{
  "RushEvent": "run Integer 1; day Integer 1; gameDate Date 1; kind String(16) 1; payload String(32000) 0",
  "RushLedger": "run Integer 1; day Integer 1; gameDate Date 1; sceneId String(50) 0; optionId String(64) 0; verb String(32) 0; account String(32) 0; amount Numeric 0; units Integer 0; payload String(32000) 0",
  "HumidityReading": "run Integer 1; day Integer 1; gameDate Date 1; peakHumidity Integer 0; peakAt String(20) 0; fetchedAt String(20) 0; mode String(16) 0; source String(128) 0; payload String(32000) 0"
}
}

/// The tests read the installed objects; a run on an instance without them stops here with a message
/// that names the missing object.
Method OnBeforeAllTests() As %Status
{
    Set tSC = ##class(OcuRush.Product.Gateway).Rest("GET", ##class(OcuRush.Product.DataModel).#MODELPATH _ "objects", , .tList)
    If $$$ISERR(tSC) Return $$$ERROR($$$GeneralError, "OcuRush.Test.CustomObjects needs an installed instance: " _ $System.Status.GetOneStatusText(tSC))
    Set tIter = tList.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tHave(tEntry.objectName) = ""
    }
    Set tIter = ##class(OcuRush.Install.CustomObjects).List().objects.%GetIterator()
    While tIter.%GetNext(, .tObject) {
        If '$Data(tHave(tObject.objectName)) {
            Return $$$ERROR($$$GeneralError, "OcuRush.Test.CustomObjects needs an installed instance: the product has no custom object " _ tObject.objectName _ ".")
        }
    }
    Return $$$OK
}

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// Set to 1 by a test that wrote records, so that the clean-up deletes them and rebuilds the cubes.
Property Wrote As %Boolean;

/// Marks the call log, so that the rows the test's product calls make are removed after it. A test that marks it
/// again keeps only the rows after its own mark for removal.
Method OnBeforeOneTest(testname As %String) As %Status
{
    Do ..MarkCallLog()
    Return $$$OK
}

/// Lets go of the lock double, deletes the test records and rebuilds the cubes when a test wrote records
/// or left a cube without a good build, and returns the status of all of it with the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    Set tSC = ##class(OcuRush.Test.SynchDouble).Stop("OcuRushLedgerCube")
    Set tCubes = ##class(OcuRush.Install.CustomObjects).List().cubes
    Set tRebuild = ..Wrote
    Set tIter = tCubes.%GetIterator()
    While tIter.%GetNext(, .tCube) {
        If '##class(OcuRush.Product.Cubes).LatestCubeBuild(tCube).ok Set tRebuild = 1
    }
    If ..Wrote Do ..DeleteRows(..Records())
    If tRebuild Set tSC = $$$ADDSC(tSC, ##class(OcuRush.Product.Cubes).BuildOwnCubes(tCubes, 5, 1))
    Set ..Wrote = 0
    Return $$$ADDSC(tSC, ##super(testname))
}

/// The rows the record test writes: one per object, each with the data API path, the cube over it and
/// the body to post.
ClassMethod Records() As %DynamicArray
{
    Set tRecords = []
    Set tBody = {"uid": "OCRTEST-1-6-rushevent-1", "run": 1, "day": 1, "gameDate": "2026-12-15", "kind": "unraised", "payload": "{}"}
    Do tRecords.%Push({"object": "RushEvent", "path": "rushevents", "cube": "OcuRushEventCube", "body": (tBody)})
    Set tBody = {"uid": "OCRTEST-1-6-rushledger-1", "run": 1, "day": 1, "gameDate": "2026-12-15", "account": "cash", "verb": "pay", "amount": 12.5, "units": -3}
    Do tRecords.%Push({"object": "RushLedger", "path": "rushledgers", "cube": "OcuRushLedgerCube", "body": (tBody)})
    Set tBody = {"uid": "OCRTEST-1-6-humidityreading-1", "run": 1, "day": 1, "gameDate": "2026-12-15", "peakHumidity": 81, "mode": "recorded"}
    Do tRecords.%Push({"object": "HumidityReading", "path": "humidityreadings", "cube": "OcuRushHumidityCube", "body": (tBody)})
    Return tRecords
}

/// The problems of the list <var>list</var> (a dynamic object like <method>OcuRush.Install.CustomObjects.List</method>
/// returns), as a dynamic array of plain-words entries; empty when it is valid. The rules are the product's, as
/// measured: names, types, lengths, the required flag, the descriptions, no Boolean or DateTime attribute, no
/// attribute the product adds, and cube names that start OcuRush and keep to 32 characters. <var>builtIn</var>, when given, is the dynamic array of the
/// names of the product's built-in objects; an object whose name equals one of them, ignoring case (the data API's path is the lower-case name), is a problem.
ClassMethod ListProblems(list As %DynamicObject, builtIn As %DynamicArray = "") As %DynamicArray
{
    Set tProblems = []
    If $IsObject(builtIn) {
        Set tNames = builtIn.%GetIterator()
        While tNames.%GetNext(, .tBuilt) {
            Set tBuiltIn($ZConvert(tBuilt, "L")) = tBuilt
        }
    }
    Set tObjects = list.objects.%GetIterator()
    While tObjects.%GetNext(, .tObject) {
        Set tName = tObject.objectName
        If (tName '= "") && $Data(tBuiltIn($ZConvert(tName, "L"))) Do tProblems.%Push("object " _ tName _ " takes the name of the product's built-in object " _ tBuiltIn($ZConvert(tName, "L")))
        If '$Match(tName, "[A-Z][A-Za-z0-9]{1,31}") Do tProblems.%Push("object name " _ tName _ " is not an upper-case letter and then 1 to 31 letters and digits")
        If (tName '= "") && $Get(tSeenObject(tName)) Do tProblems.%Push("object " _ tName _ " is listed twice")
        If tName '= "" Set tSeenObject(tName) = 1
        Do ..DescriptionProblems(tObject.description, tName, tProblems)
        Kill tSeen
        Set tAttributes = tObject.attributes.%GetIterator()
        While tAttributes.%GetNext(, .tAttr) {
            Set tWhere = tName _ "." _ tAttr.name
            If '$Match(tAttr.name, "[a-z][A-Za-z0-9]{1,31}") Do tProblems.%Push(tWhere _ " is not a lower-case letter and then 1 to 31 letters and digits")
            If $Get(tSeen(tAttr.name)) Do tProblems.%Push(tWhere _ " is listed twice")
            Set tSeen(tAttr.name) = 1
            If ("," _ ..#PRODUCTNAMES _ ",") [ ("," _ tAttr.name _ ",") Do tProblems.%Push(tWhere _ " is an attribute the product adds itself")
            If '$ListFind($ListBuild("String", "Integer", "Numeric", "Date"), tAttr.dataType) Do tProblems.%Push(tWhere _ " has the type '" _ tAttr.dataType _ "', which is not String, Integer, Numeric or Date")
            If (tAttr.dataType = "String") && '$Match(tAttr.%Get("maxLength"), "[1-9][0-9]{0,4}") Do tProblems.%Push(tWhere _ " is a String without a maximum length of 1 to 32000")
            If (tAttr.dataType = "String") && $Match(tAttr.%Get("maxLength"), "[1-9][0-9]{0,4}") && (tAttr.maxLength > 32000) Do tProblems.%Push(tWhere _ " has a maximum length over 32000")
            If (tAttr.dataType '= "String") && tAttr.%IsDefined("maxLength") Do tProblems.%Push(tWhere _ " has a maximum length but is not a String")
            If '$ListFind($ListBuild(0, 1), tAttr.%Get("required", "none")) Do tProblems.%Push(tWhere _ " has no required flag of 0 or 1")
            Do ..DescriptionProblems(tAttr.%Get("description"), tWhere, tProblems)
        }
    }
    Set tCubes = list.cubes.%GetIterator()
    While tCubes.%GetNext(, .tCube) {
        If $Extract(tCube, 1, 7) '= "OcuRush" Do tProblems.%Push("cube " _ tCube _ " does not start OcuRush")
        If $Length(tCube) > 32 Do tProblems.%Push("cube " _ tCube _ " is longer than 32 characters")
        If $Get(tSeenCube(tCube)) Do tProblems.%Push("cube " _ tCube _ " is listed twice")
        Set tSeenCube(tCube) = 1
    }
    Return tProblems
}

/// Adds to <var>problems</var> what is wrong with the description <var>text</var> of <var>where</var>: empty, or
/// holding a character the product refuses.
ClassMethod DescriptionProblems(text As %String, where As %String, problems As %DynamicArray)
{
    If text = "" Do problems.%Push(where _ " has no description")
    For i = 1:1:$Length(..#BADDESCRIPTION) {
        If text [ $Extract(..#BADDESCRIPTION, i) Do problems.%Push(where _ " has a description with the character " _ $Extract(..#BADDESCRIPTION, i) _ ", which the product refuses")
    }
}

/// One line per attribute of <var>object</var> (an entry of the list or the product's answer): name, type with the
/// maximum length of a String, and the required flag, in order, joined with semicolons.
ClassMethod Shape(object As %DynamicObject) As %String
{
    Set tText = "", tIter = object.attributes.%GetIterator()
    While tIter.%GetNext(, .tAttr) {
        Set tType = tAttr.dataType
        If tType = "String" Set tType = tType _ "(" _ tAttr.maxLength _ ")"
        Set tText = tText _ $Select(tText = "": "", 1: "; ") _ tAttr.name _ " " _ tType _ " " _ tAttr.required
    }
    Return tText
}

/// An attribute as the product reports it: <var>required</var> as true or false, and <var>maxLength</var> as given.
ClassMethod Attr(name As %String, type As %String, required As %Boolean, maxLength As %String = "") As %DynamicObject
{
    Set tAttr = {"name": (name), "dataType": (type), "description": "d"}
    Do tAttr.%Set("required", required, "boolean")
    If maxLength '= "" Set tAttr.maxLength = maxLength
    Return tAttr
}

/// The product's answer to <b>GET objects/&lt;name&gt;</b> with the three attributes it adds and <var>attributes</var>.
ClassMethod Answer(attributes As %DynamicArray) As %DynamicObject
{
    Set tAll = []
    Do tAll.%Push({"name": "uid", "dataType": "String", "required": true, "maxLength": "50", "isCustom": false})
    Do tAll.%Push({"name": "recordCreatedTime", "dataType": "DateTime", "required": false, "isCustom": false})
    Do tAll.%Push({"name": "lastUpdatedTime", "dataType": "DateTime", "required": false, "isCustom": false})
    Set tIter = attributes.%GetIterator()
    While tIter.%GetNext(, .tAttr) {
        Do tAttr.%Set("isCustom", 1, "boolean")
        Do tAll.%Push(tAttr)
    }
    Return {"objectName": "Scratch", "attributes": (tAll)}
}

/// A small wanted object for the plan cases.
ClassMethod Wanted() As %DynamicObject
{
    Return {"objectName": "Scratch", "description": "d", "attributes": [{"name": "run", "dataType": "Integer", "required": 1, "description": "d"}, {"name": "kind", "dataType": "String", "maxLength": 16, "required": 1, "description": "d"}, {"name": "amount", "dataType": "Numeric", "required": 0, "description": "d"}]}
}

/// The attributes of <method>Wanted</method> as the product reports them, sorted by name, with the maximum length
/// as text and the scale of a Numeric.
ClassMethod WantedAsReported() As %DynamicArray
{
    Set tAmount = ..Attr("amount", "Numeric", 0)
    Set tAmount.scale = "2"
    Set tAll = []
    Do tAll.%Push(tAmount)
    Do tAll.%Push(..Attr("kind", "String", 1, "16"))
    Do tAll.%Push(..Attr("run", "Integer", 1))
    Return tAll
}

/// A scratch object name with the prefix <var>prefix</var> and a number that no earlier run used.
ClassMethod ScratchName(prefix As %String) As %String
{
    Return prefix _ $Increment(^OcuRush.Test.ScratchObject)
}

/// The list is valid by the product's rules, has exactly the ruled shapes (DW-4, DW-5), and the validator itself
/// finds each kind of fault in a bad list.
Method TestListIsValid()
{
    Set tList = ##class(OcuRush.Install.CustomObjects).List()
    Set tProblems = ..ListProblems(tList)
    Do $$$AssertEquals(tProblems.%Size(), 0, "the list has no problem: " _ tProblems.%ToJSON())
    Set tShapes = {}.%FromJSON(##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||Shapes").Data)
    Set tIter = tList.objects.%GetIterator()
    Set tCount = 0
    While tIter.%GetNext(, .tObject) {
        Set tCount = tCount + 1
        Do $$$AssertEquals(..Shape(tObject), tShapes.%Get(tObject.objectName), tObject.objectName _ " has its ruled shape")
    }
    Do $$$AssertEquals(tCount, 3, "three objects are listed")
    Do $$$AssertEquals(tList.cubes.%Size(), 3, "three cubes are listed")
    Set tBad = {"objects": [{"objectName": "Bad_Name", "description": "a:b", "attributes": [{"name": "uid", "dataType": "Boolean", "required": 2}, {"name": "text", "dataType": "String", "required": 0, "description": "d"}, {"name": "text", "dataType": "Integer", "maxLength": 5, "required": 0, "description": "d"}, {"name": "when", "dataType": "DateTime", "required": 0, "description": "d"}, {"name": "blank", "dataType": "Integer", "required": 0, "description": ""}, {"name": "huge", "dataType": "String", "maxLength": 32001, "required": 0, "description": "d"}]}, {"objectName": "Bad_Name", "description": "d", "attributes": []}], "cubes": ["NotOurs", "OcuRushCubeNameThatIsFarTooLongToKeep", "NotOurs"]}
    Set tFound = ..ListProblems(tBad).%ToJSON()
    For tNeedle = "object name Bad_Name", "description with the character :", "adds itself", "not String, Integer, Numeric or Date", "without a maximum length", "has a maximum length but is not a String", "no required flag", "is listed twice", "does not start OcuRush", "longer than 32", "has no description", "maximum length over 32000", "object Bad_Name is listed twice", "cube NotOurs is listed twice" {
        Do $$$AssertTrue(tFound [ tNeedle, "the validator reports '" _ tNeedle _ "'")
    }
}

/// No object OcuRush lists takes the name of one of the product's built-in objects, ignoring case (tracker issue 47): the product's <b>GET objects</b> answer, read
/// through the gateway, gives every entry an <b>isCustom</b> flag and at least one built-in name (an entry that is not custom), and
/// <method>ListProblems</method> finds no problem in the list against those names. A fixture list whose objects are named like the first built-in name, in
/// its own case and in lower case, has each reported by its own name; that name has an upper-case letter, so the two spellings differ.
Method TestNoObjectTakesTheNameOfABuiltInObject()
{
    Set tSC = ##class(OcuRush.Product.Gateway).Rest("GET", ##class(OcuRush.Product.DataModel).#MODELPATH _ "objects", , .tAnswer)
    Do $$$AssertStatusOK(tSC, "the product's objects are read")
    If $$$ISERR(tSC) || '$IsObject($Get(tAnswer)) Return
    Set tBuiltIn = [], tUnflagged = 0
    Set tIter = tAnswer.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If 'tEntry.%IsDefined("isCustom") Set tUnflagged = tUnflagged + 1 Continue
        If 'tEntry.isCustom Do tBuiltIn.%Push(tEntry.objectName)
    }
    Do $$$AssertEquals(tUnflagged, 0, "every entry carries isCustom")
    Do $$$AssertTrue(tBuiltIn.%Size() > 0, "the product has at least one built-in object")
    If tBuiltIn.%Size() = 0 Return
    Set tProblems = ..ListProblems(##class(OcuRush.Install.CustomObjects).List(), tBuiltIn)
    Do $$$AssertEquals(tProblems.%Size(), 0, "no listed object takes a built-in name: " _ tProblems.%ToJSON())
    Set tName = tBuiltIn.%Get(0)
    Do $$$AssertNotEquals(tName, $ZConvert(tName, "L"), "the first built-in name has an upper-case letter, so its lower-case form is another spelling of it")
    Set tFixture = {"objects": [{"objectName": (tName), "description": "d", "attributes": []}, {"objectName": ($ZConvert(tName, "L")), "description": "d", "attributes": []}], "cubes": []}
    Set tReported = "", tFound = ..ListProblems(tFixture, tBuiltIn).%GetIterator()
    While tFound.%GetNext(, .tProblem) {
        If $Piece(tProblem, " takes the name of the product's built-in object ", 2) = tName Set tReported = tReported _ $Piece(tProblem, " takes the name", 1) _ ";"
    }
    Do $$$AssertEquals(tReported, "object " _ tName _ ";object " _ $ZConvert(tName, "L") _ ";", "the fixture objects named like the built-in name, in its own case and in lower case, are each reported by their own names")
}

/// An object with no name is reported by the name rule, never by the built-in-name rule, and checking it against a list of built-in names raises no error
/// (an empty name cannot be looked up in the lower-cased names).
Method TestAnObjectWithNoNameIsReportedWithoutARuntimeError()
{
    Set tFixture = {"objects": [{"objectName": "", "description": "d", "attributes": []}], "cubes": []}
    Set tRaised = 0
    Try {
        Set tProblems = ..ListProblems(tFixture, ["Product"])
    } Catch tException {
        Set tRaised = 1
    }
    Do $$$AssertEquals(tRaised, 0, "an object with no name is checked against built-in names without a runtime error")
    If tRaised Return
    Set tText = tProblems.%ToJSON()
    Do $$$AssertTrue(tText [ "is not an upper-case letter and then 1 to 31 letters and digits", "the empty name is reported by the name rule")
    Do $$$AssertNotTrue(tText [ "built-in", "the empty name is not reported as a built-in name")
}

/// The plan for each kind of difference between the list and the instance, with no product call.
Method TestPlanCases()
{
    Set tWanted = ..Wanted()
    Set tPlan = ##class(OcuRush.Product.DataModel).CustomObjectPlan(tWanted, "")
    Do $$$AssertEquals(tPlan.action, "create", "an absent object is created")
    Do $$$AssertEquals(tPlan.add.%Size(), 3, "with every listed attribute")
    Set tPlan = ##class(OcuRush.Product.DataModel).CustomObjectPlan(tWanted, ..Answer(..WantedAsReported()))
    Do $$$AssertEquals(tPlan.action, "unchanged", "an equal object is unchanged, with true and false, text lengths, the scale and the product's attributes ignored: " _ tPlan.%ToJSON())
    Set tReported = ..WantedAsReported()
    Do tReported.%Remove(0)
    Set tPlan = ##class(OcuRush.Product.DataModel).CustomObjectPlan(tWanted, ..Answer(tReported))
    Do $$$AssertEquals(tPlan.action, "add", "a missing attribute is added")
    Do $$$AssertEquals(tPlan.add.%Size(), 1, "one attribute")
    Do $$$AssertEquals(tPlan.add.%Get(0).name, "amount", "the missing one")
    Set tReported = ..WantedAsReported()
    Do tReported.%Set(2, ..Attr("run", "String", 1, "16"))
    Set tPlan = ##class(OcuRush.Product.DataModel).CustomObjectPlan(tWanted, ..Answer(tReported))
    Do $$$AssertEquals(tPlan.action, "mismatch", "another type is a mismatch")
    Do $$$AssertTrue(tPlan.problems.%Get(0) [ "attribute run is String(16), required on the instance but Integer, required in the list", "naming the attribute: " _ tPlan.problems.%ToJSON())
    Set tReported = ..WantedAsReported()
    Do tReported.%Set(1, ..Attr("kind", "String", 1, "8"))
    Set tPlan = ##class(OcuRush.Product.DataModel).CustomObjectPlan(tWanted, ..Answer(tReported))
    Do $$$AssertEquals(tPlan.action, "mismatch", "another maximum length is a mismatch")
    Do $$$AssertTrue(tPlan.problems.%Get(0) [ "attribute kind is String(8), required on the instance but String(16), required in the list", "naming the attribute: " _ tPlan.problems.%ToJSON())
    Set tReported = ..WantedAsReported()
    Do tReported.%Set(1, ..Attr("kind", "String", 0, "16"))
    Set tPlan = ##class(OcuRush.Product.DataModel).CustomObjectPlan(tWanted, ..Answer(tReported))
    Do $$$AssertEquals(tPlan.action, "mismatch", "another required flag is a mismatch")
    Do $$$AssertTrue(tPlan.problems.%Get(0) [ "attribute kind is String(16), optional on the instance but String(16), required in the list", "naming the attribute: " _ tPlan.problems.%ToJSON())
    Set tReported = ..WantedAsReported()
    Do tReported.%Push(..Attr("extra", "Integer", 0))
    Set tPlan = ##class(OcuRush.Product.DataModel).CustomObjectPlan(tWanted, ..Answer(tReported))
    Do $$$AssertEquals(tPlan.action, "mismatch", "an extra custom attribute is a mismatch")
    Do $$$AssertTrue(tPlan.problems.%Get(0) [ "attribute extra is Integer, optional on the instance but not in the list", "naming the attribute: " _ tPlan.problems.%ToJSON())
}

/// Each listed object is on the instance as listed, and each listed cube's latest build is good.
Method TestObjectsMatchList()
{
    Set tList = ##class(OcuRush.Install.CustomObjects).List()
    Set tIter = tList.objects.%GetIterator()
    While tIter.%GetNext(, .tObject) {
        Set tSC = ##class(OcuRush.Product.Gateway).Rest("GET", ##class(OcuRush.Product.DataModel).#MODELPATH _ "objects/" _ tObject.objectName, , .tActual)
        Do $$$AssertStatusOK(tSC, "the product answers for " _ tObject.objectName)
        If $$$ISERR(tSC) Continue
        Set tPlan = ##class(OcuRush.Product.DataModel).CustomObjectPlan(tObject, tActual)
        Do $$$AssertEquals(tPlan.action, "unchanged", tObject.objectName _ " is as listed: " _ tPlan.%ToJSON())
    }
    Set tIter = tList.cubes.%GetIterator()
    While tIter.%GetNext(, .tCube) {
        Set tBuild = ##class(OcuRush.Product.Cubes).LatestCubeBuild(tCube)
        Do $$$AssertTrue(tBuild.found, tCube _ " has a build row")
        Do $$$AssertTrue(tBuild.ok, tCube _ "'s latest build is good: " _ tBuild.message)
    }
}

/// A second run sends only GET requests and changes nothing.
Method TestSecondRunChangesNothing()
{
    Do ..MarkCallLog()
    Set tSC = ##class(OcuRush.Product.DataModel).EnsureCustomObjects(##class(OcuRush.Install.CustomObjects).List().objects, .tChanges, .tStoppedOn)
    Do $$$AssertStatusOK(tSC, "the objects are ensured again")
    Do $$$AssertEquals(tChanges.%Size(), 0, "nothing changed")
    Set tIds = ..CallLogRowsSince()
    Do $$$AssertTrue(tIds.%Size() >= 4, "the objects step called the product: " _ tIds.%Size() _ " rows")
    Set tIter = tIds.%GetIterator()
    While tIter.%GetNext(, .tId) {
        Set tRow = ##class(OcuRush.Store.CallLog).%OpenId(tId)
        Do $$$AssertEquals(tRow.Method, "GET", "call " _ tId _ " is a GET: " _ tRow.Path)
        Do $$$AssertEquals(tRow.Status, 200, "call " _ tId _ " was answered: " _ tRow.Path)
    }
}

/// The objects step reports an instance that is as listed.
Method TestStepReportsUnchanged()
{
    Set tSC = ..CallText("OcuRush.Install.Installer", "StepCustomObjects", .tText, ##class(OcuRush.Engine.Config).Root(), ##class(OcuRush.Engine.Config).Profile())
    Do $$$AssertStatusOK(tSC, "the step succeeds")
    Do $$$AssertEquals($ZStrip(tText, "*C"), "Objects: unchanged (RushEvent, RushLedger, HumidityReading)", "the step says unchanged and names the objects")
}

/// The objects line for each kind of change: created, added, both, and none.
Method TestObjectsLineFormats()
{
    Set tObjects = ##class(OcuRush.Install.CustomObjects).List().objects
    Set tInstaller = "OcuRush.Install.Installer"
    Do $$$AssertEquals($ClassMethod(tInstaller, "ObjectsLine", tObjects, []), "Objects: unchanged (RushEvent, RushLedger, HumidityReading)", "no change names the objects")
    Do $$$AssertEquals($ClassMethod(tInstaller, "ObjectsLine", tObjects, ["created RushEvent", "created RushLedger", "created HumidityReading"]), "Objects: created RushEvent, RushLedger, HumidityReading", "created objects")
    Do $$$AssertEquals($ClassMethod(tInstaller, "ObjectsLine", tObjects, ["added RushLedger.note", "added HumidityReading.later"]), "Objects: added RushLedger.note, HumidityReading.later", "added attributes")
    Do $$$AssertEquals($ClassMethod(tInstaller, "ObjectsLine", tObjects, ["created RushEvent", "added RushLedger.note"]), "Objects: created RushEvent; added RushLedger.note", "both")
}

/// The cubes step compiles the late classes, builds every cube of ours (the dashboard's stock cube too) and says so.
Method TestLateStepReportsCubes()
{
    Set tSC = ..CallText("OcuRush.Install.Installer", "StepLateCubes", .tText, ##class(OcuRush.Engine.Config).Root(), ##class(OcuRush.Engine.Config).Profile())
    Do $$$AssertStatusOK(tSC, "the step succeeds")
    Set tText = $Replace(tText, $Char(13), "")
    Set tCompiled = 0, tCubes = 0
    For i = 1:1:$Length(tText, $Char(10)) {
        Set tLine = $Piece(tText, $Char(10), i)
        If tLine = "Install: loaded and compiled 4 late classes" Set tCompiled = 1
        If $Match(tLine, "Cubes: compiled 4 classes; built OcuRushEventCube [0-9]+, OcuRushLedgerCube [0-9]+, OcuRushHumidityCube [0-9]+, OcuRushStockCube [0-9]+ facts") Set tCubes = 1
    }
    Do $$$AssertTrue(tCompiled, "the step says it compiled the four classes: " _ tText)
    Do $$$AssertTrue(tCubes, "the step lists the four cubes with their facts: " _ tText)
}

/// A row written through the data API reaches its cube (AC 4): each cube counts one more fact after the rebuild,
/// and one fewer after the delete and the rebuild.
Method TestRecordReachesCube()
{
    Set ..Wrote = 1
    Do ..DeleteRows(..Records())
    Set tIter = ..Records().%GetIterator()
    While tIter.%GetNext(, .tRecord) {
        Set tObject = tRecord.object, tPath = ..#DATAPATH _ tRecord.path
        Do $$$AssertStatusOK(##class(OcuRush.Product.Cubes).BuildOwnCubes([(tRecord.cube)], 5, 1, , .tBefore), tObject _ ": the cube is built before")
        Set tSC = ##class(OcuRush.Test.GatewayOpenDouble).Rest("POST", tPath, tRecord.body)
        Do $$$AssertStatusOK(tSC, tObject _ ": the record is written")
        Do $$$AssertStatusOK(##class(OcuRush.Product.Cubes).BuildOwnCubes([(tRecord.cube)], 5, 1, , .tWith), tObject _ ": the cube is built with the record")
        Do $$$AssertEquals(tWith(tRecord.cube), tBefore(tRecord.cube) + 1, tObject _ ": the cube counts the record")
        Set tSC = ##class(OcuRush.Product.Gateway).Rest("DELETE", tPath _ "/" _ tRecord.body.uid)
        Do $$$AssertStatusOK(tSC, tObject _ ": the record is deleted")
        Do $$$AssertStatusOK(##class(OcuRush.Product.Cubes).BuildOwnCubes([(tRecord.cube)], 5, 1, , .tAfter), tObject _ ": the cube is built after the delete")
        Do $$$AssertEquals(tAfter(tRecord.cube), tBefore(tRecord.cube), tObject _ ": the cube is back to its earlier count")
    }
}

/// A cube whose build lock is held by another process is built on a later attempt, once the lock is let go.
Method TestLockedOwnCubeIsBuiltOnRetry()
{
    Do $$$AssertStatusOK(##class(OcuRush.Test.SynchDouble).Start("OcuRushLedgerCube", 1, 120), "the lock is held")
    Set tSC = ##class(OcuRush.Product.Cubes).BuildOwnCubes(["OcuRushLedgerCube"], 5, 1, .tAttempts, .tFacts, .tFailed)
    Do $$$AssertStatusOK(tSC, "the build succeeds once the lock clears: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertTrue(tAttempts >= 2, "the lost lock cost an attempt: " _ tAttempts)
    Set tBuild = ##class(OcuRush.Product.Cubes).LatestCubeBuild("OcuRushLedgerCube")
    Do $$$AssertTrue(tBuild.ok, "the cube's latest build is good: " _ tBuild.message)
}

/// A lock that never clears fails the build and names the cube.
Method TestLockThatNeverClearsFailsNamingTheCube()
{
    Do $$$AssertStatusOK(##class(OcuRush.Test.SynchDouble).Start("OcuRushLedgerCube", 0, 120), "the lock is held")
    Set tSC = ##class(OcuRush.Product.Cubes).BuildOwnCubes(["OcuRushLedgerCube"], 2, 0, .tAttempts, .tFacts, .tFailed)
    Do $$$AssertStatusNotOK(tSC, "a lock that never clears fails")
    Do $$$AssertEquals(tAttempts, 2, "every attempt was made")
    Do $$$AssertEquals(tFailed, "OcuRushLedgerCube", "the failed cube is named")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "locked on all 2 attempts", "the message says every attempt was locked: " _ tText)
    Do $$$AssertTrue(tText '[ "ERROR #", "no error prefix is repeated: " _ tText)
}

/// A double for a cube build with an argument: fails with the lock error on its first call, then succeeds, and
/// notes the argument it got.
Method LockOnceWithArgument(argument As %String) As %Status
{
    Set tCalls = $Increment(^||OcuRush.Test.ArgumentCalls)
    Set ^||OcuRush.Test.Argument = argument
    If tCalls = 1 Return $System.Status.Error(20005, "the cube is locked")
    Return $$$OK
}

/// The retry passes its extra arguments to the method it calls.
Method TestRetryOnLockPassesArguments()
{
    Kill ^||OcuRush.Test.ArgumentCalls, ^||OcuRush.Test.Argument
    Set tSC = ##class(OcuRush.Product.Cubes).RetryOnLock($CLASSNAME(), "LockOnceWithArgument", 5, 0, .tAttempts, "the-argument")
    Do $$$AssertStatusOK(tSC, "the call succeeds after one lock")
    Do $$$AssertEquals(tAttempts, 2, "two calls were made")
    Do $$$AssertEquals($Get(^||OcuRush.Test.Argument), "the-argument", "the method got the argument")
    Kill ^||OcuRush.Test.ArgumentCalls, ^||OcuRush.Test.Argument
}

/// A listed attribute that the instance lacks is added, the step says so, and the next run changes nothing.
Method TestAttributeIsAdded()
{
    Set tName = ..ScratchName("OcrTestAdd")
    Set tFirst = {"objectName": (tName), "description": "A scratch object of the tests.", "attributes": [{"name": "run", "dataType": "Integer", "required": 1, "description": "d"}]}
    Set tSecond = {"objectName": (tName), "description": "A scratch object of the tests.", "attributes": [{"name": "run", "dataType": "Integer", "required": 1, "description": "d"}, {"name": "note", "dataType": "String", "maxLength": 16, "required": 0, "description": "d"}]}
    Do $$$AssertStatusOK(##class(OcuRush.Product.DataModel).EnsureCustomObjects([(tFirst)], .tChanges), "the object is made")
    Do $$$AssertEquals(tChanges.%ToJSON(), "[""created " _ tName _ """]", "it was created")
    Do $$$AssertStatusOK(##class(OcuRush.Product.DataModel).EnsureCustomObjects([(tSecond)], .tChanges), "the new attribute is added")
    Do $$$AssertEquals(tChanges.%ToJSON(), "[""added " _ tName _ ".note""]", "it was added")
    Do $$$AssertStatusOK(##class(OcuRush.Product.DataModel).EnsureCustomObjects([(tSecond)], .tChanges), "the next run succeeds")
    Do $$$AssertEquals(tChanges.%Size(), 0, "the next run changes nothing")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("GET", ##class(OcuRush.Product.DataModel).#MODELPATH _ "objects/" _ tName, , .tActual), "the product answers for the object")
    Do $$$AssertEquals(##class(OcuRush.Product.DataModel).CustomObjectPlan(tSecond, tActual).action, "unchanged", "the object is as listed")
}

/// An object that differs from the list in a way no call can fix stops the objects call before any POST, and the
/// message names the object and the attribute; an absent object listed with it is not created.
Method TestDifferingObjectStopsBeforeAnyPost()
{
    Set tName = ..ScratchName("OcrTestDiff"), tAbsent = ..ScratchName("OcrTestNone")
    Set tHas = {"objectName": (tName), "description": "A scratch object of the tests.", "attributes": [{"name": "run", "dataType": "Integer", "required": 1, "description": "d"}]}
    Do $$$AssertStatusOK(##class(OcuRush.Product.DataModel).EnsureCustomObjects([(tHas)], .tChanges), "the object is made")
    Set tWants = {"objectName": (tName), "description": "A scratch object of the tests.", "attributes": [{"name": "run", "dataType": "String", "maxLength": 10, "required": 1, "description": "d"}, {"name": "later", "dataType": "Integer", "required": 0, "description": "d"}]}
    Set tNew = {"objectName": (tAbsent), "description": "A scratch object of the tests.", "attributes": [{"name": "run", "dataType": "Integer", "required": 1, "description": "d"}]}
    Do ..MarkCallLog()
    Set tSC = ##class(OcuRush.Product.DataModel).EnsureCustomObjects([(tNew), (tWants)], .tChanges, .tStoppedOn)
    Do $$$AssertStatusNotOK(tSC, "the object that differs stops the call")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "attribute run is Integer, required on the instance but String(10), required in the list", "the message names the attribute and both forms: " _ tText)
    Do $$$AssertTrue(tText [ "custom objects cannot be changed, so the install stops. Remove the instance and install again.", "the message says what to do: " _ tText)
    Do $$$AssertEquals(tStoppedOn, "the custom object " _ tName, "the call names the object")
    Do $$$AssertEquals(tChanges.%Size(), 0, "nothing changed")
    Set tIter = ..CallLogRowsSince().%GetIterator()
    While tIter.%GetNext(, .tId) {
        Set tRow = ##class(OcuRush.Store.CallLog).%OpenId(tId)
        Do $$$AssertEquals(tRow.Method, "GET", "call " _ tId _ " is a GET: " _ tRow.Path)
    }
    Set tSC = ##class(OcuRush.Product.Gateway).Rest("GET", ##class(OcuRush.Product.DataModel).#MODELPATH _ "objects/" _ tAbsent, , .tReply)
    Do $$$AssertStatusNotOK(tSC, "the absent object was not created")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "HTTP 404", "the product says it is not there: " _ $System.Status.GetOneStatusText(tSC))
}

/// A product that does not answer is an error that names no object.
Method TestUnreachableProductIsAnError()
{
    Set tSC = ##class(OcuRush.Test.GatewayDouble).EnsureCustomObjects(##class(OcuRush.Install.CustomObjects).List().objects, .tChanges, .tStoppedOn)
    Do $$$AssertStatusNotOK(tSC, "no answer is an error")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "did not answer", "the message says so: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(tStoppedOn, "", "no object is named")
}

}
