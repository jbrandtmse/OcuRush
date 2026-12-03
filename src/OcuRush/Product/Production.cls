/// The gateway's production configuration (AD-1 exception (h)): the items and settings OcuRush adds to the
/// product's production, and the test support that reads or drifts them.
Class OcuRush.Product.Production Extends OcuRush.Product.Gateway
{

/// The product's production, the one OcuRush's items are added to.
Parameter PRODUCTION = "SC.Core.BP.SCDefaultProduction";

/// Exception (h), production configuration: makes the production hold what <var>list</var> says
/// (the dynamic object <method>OcuRush.Install.ProductionItems.List</method> returns). Adds each
/// item of <b>items</b> that is missing, with its pool size and settings, and sets each of its
/// settings on an item that is there; sets each <b>shipped</b> setting on the product's item of
/// that name (a status naming the item when it is not there). The change goes through
/// <class>Ens.Config.Production</class> and <class>Ens.Config.Item</class> only; the production class
/// is not edited. <var>changes</var> returns a dynamic array of plain-words entries, one per item
/// added ("added OcuRush Workflow") or setting changed ("Queue Issue Analysis Adapter CallInterval
/// 30 -> 1"), empty when nothing changed. Saves, and updates the production when it is running,
/// only when something changed. Output of the product's calls is captured and discarded. A compile of
/// the production class reloads its configuration from the class and drops these changes; calling
/// this again puts them back.
ClassMethod EnsureProductionItems(list As %DynamicObject, Output changes As %DynamicArray) As %Status
{
    Set changes = []
    Set tSC = $$$OK
    Set tCapture = ..CaptureStart()
    Try {
        Set tProd = ##class(Ens.Config.Production).%OpenId(..#PRODUCTION, , .tSC)
        $$$ThrowOnError(tSC)
        If '$IsObject(tProd) $$$ThrowStatus($$$ERROR($$$GeneralError, "The production " _ ..#PRODUCTION _ " was not found."))
        Set tIter = list.items.%GetIterator()
        While tIter.%GetNext(, .tSpec) {
            Set tItem = ..FindItem(tProd, tSpec.name)
            Set tNew = '$IsObject(tItem)
            If tNew {
                Set tItem = ##class(Ens.Config.Item).%New()
                Set tItem.Production = tProd
                Set tItem.Name = tSpec.name
                Set tItem.ClassName = tSpec.className
                Set tItem.PoolSize = tSpec.%Get("poolSize", 1)
                Set tItem.Enabled = 1
                $$$ThrowOnError(tProd.Items.Insert(tItem))
                Do changes.%Push("added " _ tSpec.name)
            }
            Set tSettingList = $Select(tSpec.%IsDefined("settings"): tSpec.settings, 1: [])
            Set tSettings = tSettingList.%GetIterator()
            While tSettings.%GetNext(, .tSetting) {
                If ..SetItemSetting(tItem, tSetting.target, tSetting.name, tSetting.value, .tOld), 'tNew {
                    Do changes.%Push(tSpec.name _ " " _ tSetting.target _ " " _ tSetting.name _ " " _ tOld _ " -> " _ tSetting.value)
                }
            }
        }
        Set tIter = list.shipped.%GetIterator()
        While tIter.%GetNext(, .tSpec) {
            Set tItem = ..FindItem(tProd, tSpec.item)
            If '$IsObject(tItem) {
                $$$ThrowStatus($$$ERROR($$$GeneralError, "The production " _ ..#PRODUCTION _ " has no item named '" _ tSpec.item _ "', so its setting " _ tSpec.name _ " cannot be set."))
            }
            If ..SetItemSetting(tItem, tSpec.target, tSpec.name, tSpec.value, .tOld) {
                Do changes.%Push(tSpec.item _ " " _ tSpec.target _ " " _ tSpec.name _ " " _ tOld _ " -> " _ tSpec.value)
            }
        }
        If changes.%Size() {
            $$$ThrowOnError(tProd.%Save())
            If ##class(Ens.Director).IsProductionRunning() {
                $$$ThrowOnError(##class(Ens.Director).UpdateProduction(30))
            }
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (h), a read of the production configuration, <b>test support</b>: the items of the production as a dynamic
/// array of objects with <b>name</b>, <b>className</b>, <b>poolSize</b>, <b>enabled</b> and
/// <b>settings</b> (an array of objects with <b>target</b>, <b>name</b> and <b>value</b>), as saved
/// in the configuration tables. Empty when the production is not found.
ClassMethod ProductionItems() As %DynamicArray
{
    Set tResult = []
    Set tProd = ##class(Ens.Config.Production).%OpenId(..#PRODUCTION)
    If '$IsObject(tProd) Return tResult
    For i = 1:1:tProd.Items.Count() {
        Set tItem = tProd.Items.GetAt(i)
        Set tSettings = []
        For j = 1:1:tItem.Settings.Count() {
            Set tSetting = tItem.Settings.GetAt(j)
            Do tSettings.%Push({"target": (tSetting.Target), "name": (tSetting.Name), "value": (tSetting.Value)})
        }
        Set tEntry = {"name": (tItem.Name), "className": (tItem.ClassName), "poolSize": (+tItem.PoolSize), "settings": (tSettings)}
        Do tEntry.%Set("enabled", tItem.Enabled, "boolean")
        Do tResult.%Push(tEntry)
    }
    Return tResult
}

/// Exception (h), production configuration, <b>test support</b>: stops the production (up to 60 seconds, then forced),
/// starts it again and waits up to 60 seconds until it is running. Output of the product's calls
/// is captured and discarded.
ClassMethod RestartProduction() As %Status
{
    Set tSC = $$$OK
    Set tCapture = ..CaptureStart()
    Try {
        $$$ThrowOnError(##class(Ens.Director).StopProduction(60, 1))
        $$$ThrowOnError(##class(Ens.Director).StartProduction(..#PRODUCTION))
        Set tEnd = $ZHorolog + 60
        While '##class(Ens.Director).IsProductionRunning() {
            If $ZHorolog > tEnd {
                $$$ThrowStatus($$$ERROR($$$GeneralError, "The production " _ ..#PRODUCTION _ " was not running 60 seconds after it was started."))
            }
            Hang 1
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (h), a read of the production configuration, <b>test support</b>: the time the production was last started
/// (UTC text), or "" when it never was. It changes with every start.
ClassMethod ProductionStartedAt() As %String
{
    Return $Get(^Ens.Configuration("csp", "Activity", ..#PRODUCTION, "started"))
}

/// Exception (h), a read of the production configuration, <b>test support</b>: 1 when the workflow role
/// <var>name</var> exists. The workflow operation creates its role when it starts.
ClassMethod WorkflowRoleExists(name As %String) As %Boolean
{
    Return ''##class(EnsLib.Workflow.RoleDefinition).%ExistsId(name)
}

/// Exception (h), production configuration: the item named <var>name</var> of <var>prod</var>
/// (an <class>Ens.Config.Production</class>), or "" when it has none.
ClassMethod FindItem(prod As Ens.Config.Production, name As %String) As Ens.Config.Item [ Private ]
{
    For i = 1:1:prod.Items.Count() {
        Set tItem = prod.Items.GetAt(i)
        If tItem.Name = name Return tItem
    }
    Return ""
}

/// Exception (h), production configuration: sets the setting <var>name</var> of <var>target</var>
/// on <var>item</var> (an <class>Ens.Config.Item</class>) to <var>value</var>, adding it when the item has
/// none. Returns 1 when that changed anything; <var>old</var> returns the earlier value, or "unset".
ClassMethod SetItemSetting(item As Ens.Config.Item, target As %String, name As %String, value As %String, Output old As %String) As %Boolean [ Private ]
{
    Set tSetting = item.FindSettingByName(name, target)
    If $IsObject(tSetting) {
        Set old = tSetting.Value
        If old = value Return 0
        Set tSetting.Value = value
        Return 1
    }
    Set old = "unset"
    Set tSetting = ##class(Ens.Config.Setting).%New()
    Set tSetting.Target = target
    Set tSetting.Name = name
    Set tSetting.Value = value
    $$$ThrowOnError(item.Settings.Insert(tSetting))
    Return 1
}

/// Exception (h), production configuration, <b>test support</b>: sets the shipped value 30 on the
/// <b>CallInterval</b> setting of the Adapter of the item <b>Queue Issue Analysis</b> in the saved
/// configuration and saves it, without updating the production, so a running host keeps its job and a
/// test can show <method>EnsureProductionItems</method> repairs the drift. Never part of an install.
ClassMethod DriftQueueAnalysisInterval() As %Status
{
    Set tSC = $$$OK
    Set tCapture = ..CaptureStart()
    Try {
        Set tProd = ##class(Ens.Config.Production).%OpenId(..#PRODUCTION, , .tSC)
        $$$ThrowOnError(tSC)
        If '$IsObject(tProd) $$$ThrowStatus($$$ERROR($$$GeneralError, "The production " _ ..#PRODUCTION _ " was not found."))
        Set tItem = ..FindItem(tProd, "Queue Issue Analysis")
        If '$IsObject(tItem) $$$ThrowStatus($$$ERROR($$$GeneralError, "The production " _ ..#PRODUCTION _ " has no item named 'Queue Issue Analysis'."))
        Do ..SetItemSetting(tItem, "Adapter", "CallInterval", 30)
        $$$ThrowOnError(tProd.%Save())
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (h), a read of the running production, <b>test support</b>: the job numbers that <b>Ens.Job:Enumerate</b>
/// lists for the item <var>name</var> and marks <b>Alive</b> (the query also lists dead jobs, with their
/// old numbers, and jobs still starting, which have none), sorted as numbers and joined with commas; ""
/// when it lists none.
ClassMethod HostJobs(name As %String) As %String
{
    Set tRS = ##class(%ResultSet).%New("Ens.Job:Enumerate")
    Do tRS.Execute()
    While tRS.Next() {
        If (tRS.Get("ConfigName") = name) && (tRS.Get("State") = "Alive") && (tRS.Get("Job") '= "") Set tJobs(+tRS.Get("Job")) = ""
    }
    Set tText = "", tJob = ""
    For {
        Set tJob = $Order(tJobs(tJob))
        Quit:tJob=""
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tJob
    }
    Return tText
}

}
