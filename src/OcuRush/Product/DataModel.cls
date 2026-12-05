/// The gateway's custom objects: makes the product hold the objects OcuRush needs through the documented data
/// model API over <method>Rest</method>. No in-process product call, so no exception letter.
Class OcuRush.Product.DataModel Extends OcuRush.Product.Gateway
{

/// The path of the product's documented data model API, which <method>EnsureCustomObjects</method> calls.
Parameter MODELPATH = "/api/SC/scmodel/v1/";

/// The attributes the product adds to every custom object: <method>CustomObjectPlan</method> ignores them.
Parameter PRODUCTATTRIBUTES = "uid,recordCreatedTime,lastUpdatedTime";

/// What <method>EnsureCustomObjects</method> has to do for the object <var>wanted</var> (an entry of
/// <method>OcuRush.Install.CustomObjects.List</method>) given <var>actual</var>: the answer of the product's
/// <b>GET objects/&lt;name&gt;</b>, or "" when the instance has no such object. Returns a dynamic object with
/// <b>action</b> (<b>create</b> when the object is absent, <b>mismatch</b> when it has a problem that a call cannot
/// fix, <b>add</b> when only listed attributes are missing, else <b>unchanged</b>), <b>add</b> (the listed
/// attributes the instance lacks, in list order; all of them for <b>create</b>) and <b>problems</b> (plain words,
/// one per listed attribute whose type, maximum length or required flag differs, and one per custom
/// attribute that the list does not have). The product's own attributes (<parameter>PRODUCTATTRIBUTES</parameter>
/// and any the product marks as not custom), the descriptions and the scale of a Numeric are not compared. The
/// required flag (true or false, or 1 or 0) and the maximum length (a number or a string) are normalized first.
/// Makes no product call.
ClassMethod CustomObjectPlan(wanted As %DynamicObject, actual) As %DynamicObject
{
    Set tPlan = {"action": "unchanged", "add": [], "problems": []}
    If '$IsObject(actual) {
        Set tPlan.action = "create"
        Set tIter = wanted.attributes.%GetIterator()
        While tIter.%GetNext(, .tAttr) {
            Do tPlan.add.%Push(tAttr)
        }
        Return tPlan
    }
    Set tIter = actual.attributes.%GetIterator()
    While tIter.%GetNext(, .tHave) {
        If '..ProductAttribute(tHave) Set tActual(tHave.name) = tHave
    }
    Set tIter = wanted.attributes.%GetIterator()
    While tIter.%GetNext(, .tAttr) {
        Set tName = tAttr.name
        Set tListed(tName) = ""
        If '$Data(tActual(tName)) {
            Do tPlan.add.%Push(tAttr)
            Continue
        }
        Set tHave = ..AttributeText(tActual(tName)), tWant = ..AttributeText(tAttr)
        If tHave '= tWant Do tPlan.problems.%Push("attribute " _ tName _ " is " _ tHave _ " on the instance but " _ tWant _ " in the list")
    }
    Set tName = ""
    For {
        Set tName = $Order(tActual(tName))
        Quit:tName=""
        If '$Data(tListed(tName)) Do tPlan.problems.%Push("attribute " _ tName _ " is " _ ..AttributeText(tActual(tName)) _ " on the instance but not in the list")
    }
    If tPlan.problems.%Size() {
        Set tPlan.action = "mismatch"
    } ElseIf tPlan.add.%Size() {
        Set tPlan.action = "add"
    }
    Return tPlan
}

/// 1 when <var>attr</var> (an attribute of the product's answer) is one the product adds itself.
/// Makes no product call.
ClassMethod ProductAttribute(attr As %DynamicObject) As %Boolean [ Private ]
{
    If ("," _ ..#PRODUCTATTRIBUTES _ ",") [ ("," _ attr.name _ ",") Return 1
    Return attr.%IsDefined("isCustom") && 'attr.isCustom
}

/// The type, the maximum length of a String and the required flag of <var>attr</var> in plain words, for
/// example <b>String(16), required</b>, after normalizing the forms the product and the list use. Makes no
/// product call.
ClassMethod AttributeText(attr As %DynamicObject) As %String [ Private ]
{
    Set tType = attr.dataType
    If tType = "String" Set tType = tType _ "(" _ +attr.maxLength _ ")"
    Set tRequired = attr.required
    Return tType _ ", " _ $Select((tRequired = 1) || ($ZConvert(tRequired, "L") = "true"): "required", 1: "optional")
}

/// Makes the product hold the custom objects <var>objects</var> (the <b>objects</b> of
/// <method>OcuRush.Install.CustomObjects.List</method>) through the documented data model API, with
/// <method>Rest</method> as the service user, and nothing else: no in-process product call. It reads the
/// object list and each listed object that exists, plans every object (<method>CustomObjectPlan</method>) and
/// sends nothing when any object has a problem a call cannot fix: the status then names every such object and
/// attribute, and <var>stoppedOn</var> returns the words that name the object, for the caller's message. Otherwise
/// it creates each absent object with its attributes (<b>POST objects</b>) and adds each missing attribute of an
/// existing object (<b>POST attributes/&lt;name&gt;</b>), and reads each changed object again; one that still
/// differs from the list is an error. It never changes or removes an attribute or an object. <var>changes</var>
/// returns a dynamic array of <b>created &lt;Object&gt;</b> and <b>added &lt;Object&gt;.&lt;attribute&gt;</b>
/// entries, empty when nothing changed. A call that fails stops the method with that call's own status, once.
ClassMethod EnsureCustomObjects(objects As %DynamicArray, Output changes As %DynamicArray, Output stoppedOn As %String) As %Status
{
    Set changes = [], stoppedOn = ""
    Set tSC = ..Rest("GET", ..#MODELPATH _ "objects", , .tList)
    If $$$ISERR(tSC) Return tSC
    If '$IsObject(tList) || 'tList.%IsA("%Library.DynamicArray") {
        Return $$$ERROR($$$GeneralError, "The product's list of objects is not a JSON array.")
    }
    Set tIter = tList.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tExists(tEntry.objectName) = ""
    }
    Set tCount = 0, tBad = 0
    Set tIter = objects.%GetIterator()
    While tIter.%GetNext(, .tWanted) {
        Set tName = tWanted.objectName, tActual = ""
        If $Data(tExists(tName)) {
            Set tSC = ..Rest("GET", ..#MODELPATH _ "objects/" _ tName, , .tActual)
            If $$$ISERR(tSC) Return tSC
        }
        Set tCount = tCount + 1
        Set tWantedList(tCount) = tWanted
        Set tPlan(tCount) = ..CustomObjectPlan(tWanted, tActual)
        If tPlan(tCount).action = "mismatch" Set tBad = tBad + 1
    }
    If tBad {
        Set tText = "", tNames = ""
        For i = 1:1:tCount {
            If tPlan(i).action '= "mismatch" Continue
            Set tName = tWantedList(i).objectName
            Set tNames = tNames _ $Select(tNames = "": "", 1: ", ") _ tName
            Set tProblems = "", tProblemIter = tPlan(i).problems.%GetIterator()
            While tProblemIter.%GetNext(, .tProblem) {
                Set tProblems = tProblems _ $Select(tProblems = "": "", 1: "; ") _ tProblem
            }
            Set tText = tText _ $Select(tText = "": "", 1: "; ") _ $Select(tBad > 1: tName _ ": ", 1: "") _ tProblems
        }
        Set stoppedOn = $Select(tBad = 1: "the custom object ", 1: "the custom objects ") _ tNames
        Return $$$ERROR($$$GeneralError, tText _ "; custom objects cannot be changed, so the install stops. Remove the instance and install again.")
    }
    For i = 1:1:tCount {
        Set tWanted = tWantedList(i), tName = tWanted.objectName, tAction = tPlan(i).action
        If tAction = "unchanged" Continue
        If tAction = "create" {
            Set tSC = ..Rest("POST", ..#MODELPATH _ "objects", tWanted)
            If $$$ISERR(tSC) {
                Set stoppedOn = "the custom object " _ tName
                Return tSC
            }
            Do changes.%Push("created " _ tName)
        } Else {
            Set tAddIter = tPlan(i).add.%GetIterator()
            While tAddIter.%GetNext(, .tAttr) {
                Set tSC = ..Rest("POST", ..#MODELPATH _ "attributes/" _ tName, tAttr)
                If $$$ISERR(tSC) {
                    Set stoppedOn = "the custom object " _ tName _ ", attribute " _ tAttr.name
                    Return tSC
                }
                Do changes.%Push("added " _ tName _ "." _ tAttr.name)
            }
        }
        Set tSC = ..Rest("GET", ..#MODELPATH _ "objects/" _ tName, , .tNow)
        If $$$ISERR(tSC) {
            Set stoppedOn = "the custom object " _ tName
            Return tSC
        }
        Set tAfter = ..CustomObjectPlan(tWanted, tNow)
        If tAfter.action '= "unchanged" {
            Set stoppedOn = "the custom object " _ tName
            Set tText = "", tProblemIter = tAfter.problems.%GetIterator()
            While tProblemIter.%GetNext(, .tProblem) {
                Set tText = tText _ $Select(tText = "": "", 1: "; ") _ tProblem
            }
            Set tAddIter = tAfter.add.%GetIterator()
            While tAddIter.%GetNext(, .tAttr) {
                Set tText = tText _ $Select(tText = "": "", 1: "; ") _ "attribute " _ tAttr.name _ " is missing"
            }
            Return $$$ERROR($$$GeneralError, "The product's answer for " _ tName _ " still differs from the list after the change: " _ tText _ ".")
        }
    }
    Return $$$OK
}

}
