/// The base of the install's lists: a class whose XData block <b>Items</b> holds one JSON document
/// that <method>List</method> returns. A list class extends this class and adds its XData block; the
/// class doc says what the keys of its document mean.
Class OcuRush.Install.ListData Extends %RegisteredObject [ Abstract ]
{

/// The XData block <b>Items</b> of the class this is called on, as a dynamic object. Throws a status
/// that names the class when it has no such block.
ClassMethod List() As %DynamicObject
{
    Set tXData = ##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||Items")
    If '$IsObject(tXData) $$$ThrowStatus($$$ERROR($$$GeneralError, "The list XData is missing from " _ $CLASSNAME() _ "."))
    Return {}.%FromJSON(tXData.Data)
}

}
