/// The one list of what the install puts into the product's production: OcuRush's own items
/// (<b>items</b>) and settings on the product's items (<b>shipped</b>). A story that needs
/// another item or setting adds it here. <method>List</method> returns the list as a dynamic
/// object; <method>OcuRush.Product.Gateway.EnsureProductionItems</method> applies it.
Class OcuRush.Install.ProductionItems Extends %RegisteredObject
{

/// The list as a dynamic object: <b>items</b> (each with name and className, and optionally poolSize,
/// 1 when left out, and settings, each with target, name and value) and <b>shipped</b> (each with
/// item, target, name and value, for an item the product already has).
ClassMethod List() As %DynamicObject
{
    Set tXData = ##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||Items")
    If '$IsObject(tXData) $$$ThrowStatus($$$ERROR($$$GeneralError, "The production item list XData is missing from " _ $CLASSNAME() _ "."))
    Return {}.%FromJSON(tXData.Data)
}

XData Items [ MimeType = application/json ]
{
{
  "items": [
    {"name": "OcuRush Workflow", "className": "EnsLib.Workflow.Operation", "poolSize": 1, "settings": [{"target": "Host", "name": "AutoCreateRole", "value": "1"}]}
  ],
  "shipped": [
    {"item": "Queue Issue Analysis", "target": "Adapter", "name": "CallInterval", "value": "1"}
  ]
}
}

}
