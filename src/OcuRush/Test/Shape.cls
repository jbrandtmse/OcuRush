/// Test support, pure: a checker for the subset of JSON Schema that <b>tests/contract/state-shape.json</b> uses (AD-9).
/// <method>Check</method> says in what ways a JSON value misfits a schema, one sentence each, naming the JSON path of the misfit
/// (<b>$.scenes[0].real.kpi.value</b>). The keywords it applies are <b>type</b> (a name or an array of names: <b>object</b>,
/// <b>array</b>, <b>string</b>, <b>number</b>, <b>integer</b>, <b>boolean</b>, <b>null</b>), <b>required</b>, <b>properties</b>,
/// <b>items</b> and <b>enum</b>; <b>$schema</b>, <b>$id</b>, <b>$comment</b>, <b>title</b> and <b>description</b> are read as notes. Any other
/// keyword anywhere in a schema is itself a fault, so a schema file cannot quietly use a keyword that is not checked. It has no
/// <b>additionalProperties</b> rule: a value may hold keys the schema does not list. <method>Load</method> reads a schema file, and
/// <method>LoadState</method> the state's shape file as the install copied it.
Class OcuRush.Test.Shape Extends %RegisteredObject
{

/// The keywords a schema may use, comma separated.
Parameter KEYWORDS = "$schema,$id,$comment,title,description,type,required,properties,items,enum";

/// The state's shape file, under the install's root (<method>OcuRush.Engine.Config.Root</method>).
Parameter STATEFILE = "tests/contract/state-shape.json";

/// Reads the state's shape file <parameter>STATEFILE</parameter> from the install's root into <var>schema</var>, as <method>Load</method> does.
ClassMethod LoadState(Output schema As %DynamicObject) As %Status
{
    Return ..Load(##class(OcuRush.Engine.Config).Root() _ ..#STATEFILE, .schema)
}

/// The number of faults of <var>value</var> against <var>schema</var> (both dynamic objects or arrays), and the faults themselves in
/// <var>faults</var>, a dynamic array of sentences, schema faults first.
ClassMethod Check(value As %DynamicAbstractObject, schema As %DynamicObject, Output faults As %DynamicArray) As %Integer
{
    Set faults = []
    Do ..SchemaFaults(schema, "$", faults)
    Do ..Walk(value, ..TypeOf(value), schema, "$", faults)
    Return faults.%Size()
}

/// Reads the JSON file <var>path</var> into <var>schema</var>. An error when the file is missing or is not JSON.
ClassMethod Load(path As %String, Output schema As %DynamicObject) As %Status
{
    Set schema = ""
    Try {
        If '##class(%File).Exists(path) {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "The shape file " _ path _ " does not exist."))
        }
        Set tStream = ##class(%Stream.FileCharacter).%New()
        Set tStream.Filename = path
        Set tStream.TranslateTable = "UTF8"
        Set schema = {}.%FromJSON(tStream)
    } Catch ex {
        Set schema = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The JSON type name of the dynamic object or array <var>value</var>; "string" for anything else.
ClassMethod TypeOf(value) As %String [ Private ]
{
    If '$IsObject(value) Return "string"
    Return $Select(value.%IsA("%Library.DynamicArray"): "array", 1: "object")
}

/// Adds to <var>faults</var> a sentence for each keyword of <var>schema</var>, and of the schemas inside its <b>properties</b> and
/// <b>items</b>, that is not in <parameter>KEYWORDS</parameter>; <var>path</var> is the schema's own path.
ClassMethod SchemaFaults(schema As %DynamicObject, path As %String, faults As %DynamicArray) [ Private ]
{
    Set tIter = schema.%GetIterator()
    While tIter.%GetNext(.tKey, .tValue) {
        If (","_..#KEYWORDS_",") '[ (","_tKey_",") {
            Do faults.%Push("The schema at " _ path _ " uses the keyword '" _ tKey _ "', which the checker does not apply.")
        }
    }
    If $IsObject(schema.%Get("properties")) {
        Set tIter = schema.properties.%GetIterator()
        While tIter.%GetNext(.tKey, .tValue) {
            If $IsObject(tValue) Do ..SchemaFaults(tValue, path _ ".properties." _ tKey, faults)
        }
    }
    If $IsObject(schema.%Get("items")) Do ..SchemaFaults(schema.items, path _ ".items", faults)
}

/// Adds to <var>faults</var> a sentence for each way <var>value</var>, of the JSON type <var>type</var> and at <var>path</var>, misfits
/// <var>schema</var>. A value of the wrong type is not looked into.
ClassMethod Walk(value, type As %String, schema As %DynamicObject, path As %String, faults As %DynamicArray) [ Private ]
{
    Set tTypes = schema.%Get("type")
    If tTypes '= "" {
        Set tFits = 0, tNames = ""
        If $IsObject(tTypes) {
            Set tIter = tTypes.%GetIterator()
            While tIter.%GetNext(, .tName) {
                Set tNames = tNames _ $Select(tNames = "": "", 1: " or ") _ tName
                If ..Fits(value, type, tName) Set tFits = 1
            }
        } Else {
            Set tNames = tTypes, tFits = ..Fits(value, type, tTypes)
        }
        If 'tFits {
            Do faults.%Push(path _ ": expected " _ tNames _ ", found " _ type _ ".")
            Return
        }
    }
    If $IsObject(schema.%Get("enum")) {
        Set tFound = 0, tList = ""
        Set tIter = schema.enum.%GetIterator()
        While tIter.%GetNext(, .tAllowed, .tAllowedType) {
            Set tList = tList _ $Select(tList = "": "", 1: ", ") _ $Select(tAllowedType = "null": "null", 1: tAllowed)
            If (tAllowedType = type) && ((type = "null") || (tAllowed = value)) Set tFound = 1
        }
        If 'tFound {
            Do faults.%Push(path _ ": " _ $Select(type = "null": "null", $IsObject(value): "the " _ type, 1: "'" _ value _ "'") _ " is not one of " _ tList _ ".")
            Return
        }
    }
    If (type = "object") && $IsObject(schema.%Get("required")) {
        Set tIter = schema.required.%GetIterator()
        While tIter.%GetNext(, .tKey) {
            If 'value.%IsDefined(tKey) Do faults.%Push(path _ ": the key '" _ tKey _ "' is missing.")
        }
    }
    If (type = "object") && $IsObject(schema.%Get("properties")) {
        Set tIter = schema.properties.%GetIterator()
        While tIter.%GetNext(.tKey, .tSub) {
            If value.%IsDefined(tKey) Do ..Walk(value.%Get(tKey), value.%GetTypeOf(tKey), tSub, path _ "." _ tKey, faults)
        }
    }
    If (type = "array") && $IsObject(schema.%Get("items")) {
        Set tIter = value.%GetIterator()
        While tIter.%GetNext(.tIndex, .tItem, .tItemType) {
            Do ..Walk(tItem, tItemType, schema.items, path _ "[" _ tIndex _ "]", faults)
        }
    }
}

/// 1 when a value of the JSON type <var>type</var> (and <var>value</var>) is of the schema type <var>name</var>: <b>integer</b> is a whole
/// number, and <b>number</b> any number.
ClassMethod Fits(value, type As %String, name As %String) As %Boolean [ Private ]
{
    If name = "integer" Return (type = "number") && (value = (value \ 1))
    Return type = name
}

}
