/// The gateway's production configuration (AD-1 exception (h)): the items and settings OcuRush adds to the
/// product's production, and the test support that reads or drifts them.
Class OcuRush.Product.Production Extends OcuRush.Product.Gateway
{

/// The product's production, the one OcuRush's items are added to.
Parameter PRODUCTION = "SC.Core.BP.SCDefaultProduction";

/// The production state <method>Ens.Director.GetProductionStatus</method> answers for a running production (the product's constant for it is
/// <b>$$$eProductionStateRunning</b>).
Parameter STATERUNNING = 1;

/// Exception (h), production configuration: makes the production hold what <var>list</var> says
/// (the dynamic object <method>OcuRush.Install.ProductionItems.List</method> returns). Adds each
/// item of <b>items</b> that is missing, with its pool size and settings; on an item that is there, sets its
/// class, pool size and enabled flag to the list's and each of its settings; sets each <b>shipped</b> setting on the product's item of
/// that name (a status naming the item when it is not there). The change goes through
/// <class>Ens.Config.Production</class> and <class>Ens.Config.Item</class> only; the production class
/// is not edited. <var>changes</var> returns a dynamic array of plain-words entries, one per item
/// added ("added OcuRush Workflow"), property of an item changed ("OcuRush Scene PoolSize 1 -> 4") or setting changed
/// ("Queue Issue Analysis Adapter CallInterval 30 -> 1"), empty when nothing changed; a last entry,
/// "running production updated", says the running production was updated. Saves only when something
/// changed. It reads the production's state with <method>Ens.Director.GetProductionStatus</method> (which takes the runtime lock, so it is reliable while the
/// production changes state) and, while the production is running, updates it (30 seconds) when something changed or when
/// <method>NeedsUpdate</method> says the running production differs from the saved one (a job that has died is such a difference). It returns an error, and
/// updates nothing, when the state cannot be read or when the running production answers that it needs no update and gives a reason, because then it could not
/// say (it could not take its lock or read itself, or it was no longer running). So while the production runs, an update is never skipped without a word. Output of
/// the product's calls is captured and discarded. A compile of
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
            } Else {
                Do ..Reconcile(tItem, tSpec, changes)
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
        Set tChanged = changes.%Size()
        If tChanged {
            $$$ThrowOnError(tProd.%Save())
        }
        Set tRead = ##class(Ens.Director).GetProductionStatus(.tRunName, .tState)
        If $$$ISERR(tRead) {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "The state of the production " _ ..#PRODUCTION _ " could not be read, so it is not known whether the saved configuration reached the running production: " _ $System.Status.GetOneStatusText(tRead)))
        }
        If tState = ..#STATERUNNING {
            Set tBehind = ..NeedsUpdate(.tReason)
            If 'tBehind && (tReason '= "") {
                $$$ThrowStatus($$$ERROR($$$GeneralError, "The running production " _ ..#PRODUCTION _ " could not say whether it differs from the saved one, so it was not updated: " _ tReason))
            }
            If tChanged || tBehind {
                $$$ThrowOnError(##class(Ens.Director).UpdateProduction(30))
                Do changes.%Push("running production updated")
            }
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (h), a read of the running production: 1 when it differs from the saved one (<method>Ens.Director.ProductionNeedsUpdate</method>, which also
/// counts a job that has died), else 0, with the product's reason in <var>reason</var>, "" when it gave none. With 0, a reason means the product could not say.
/// <method>EnsureProductionItems</method> reads it.
ClassMethod NeedsUpdate(Output reason As %String) As %Boolean [ Private ]
{
    Set reason = ""
    Return ##class(Ens.Director).ProductionNeedsUpdate(.reason)
}

/// Exception (h), production configuration: sets the class, pool size and enabled flag of <var>item</var> (an
/// <class>Ens.Config.Item</class> that is in the production) to those of <var>spec</var> (its entry in the list: <b>className</b>
/// and <b>poolSize</b>, 1 when left out; enabled is always 1), and pushes one "<b>name Property old -> new</b>" entry onto
/// <var>changes</var> for each that differed.
ClassMethod Reconcile(item As Ens.Config.Item, spec As %DynamicObject, changes As %DynamicArray) [ Private ]
{
    Set tPool = spec.%Get("poolSize", 1)
    If item.ClassName '= spec.className {
        Do changes.%Push(spec.name _ " ClassName " _ item.ClassName _ " -> " _ spec.className)
        Set item.ClassName = spec.className
    }
    If +item.PoolSize '= tPool {
        Do changes.%Push(spec.name _ " PoolSize " _ +item.PoolSize _ " -> " _ tPool)
        Set item.PoolSize = tPool
    }
    If 'item.Enabled {
        Do changes.%Push(spec.name _ " Enabled 0 -> 1")
        Set item.Enabled = 1
    }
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

/// Exception (h), a read of the running production, <b>test support</b>: waits, reading every 0.1 second for at most <var>timeout</var> seconds, until the production is
/// running (<method>Ens.Director.GetProductionStatus</method>) and says it needs no update and gives no reason (<method>Ens.Director.ProductionNeedsUpdate</method>, which
/// also compares the jobs of each item with its pool size), so that a read of its jobs after it is right. Returns 1 when it settled in time, else 0. Output of the product's calls is captured and discarded.
ClassMethod RunningSettled(timeout As %Numeric = 10) As %Boolean
{
    Set tSettled = 0
    Set tCapture = ..CaptureStart()
    Try {
        Set tEnd = $ZHorolog + timeout
        For {
            Set tState = 0
            If $$$ISOK(##class(Ens.Director).GetProductionStatus(.tName, .tState, 1)) && (tState = ..#STATERUNNING) {
                If '##class(Ens.Director).ProductionNeedsUpdate(.tReason, 1) && (tReason = "") {
                    Set tSettled = 1
                    Quit
                }
            }
            If $ZHorolog >= tEnd Quit
            Hang 0.1
        }
    } Catch ex {
        Set tSettled = 0
    }
    Do ..CaptureStop(tCapture)
    Return tSettled
}

/// Exception (h), a read of the production configuration: the time the production was last started
/// (UTC text), or "" when it never was. It changes with every start. <method>OcuRush.Engine.Restart.Due</method> reads it on every pass of <b>OcuRush Entry</b>, and the installer records it when it finishes.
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
/// configuration and saves it. Without <var>live</var> it leaves the production as it is, so a running host keeps its job and a
/// test can show <method>EnsureProductionItems</method> repairs the drift; with <var>live</var> it also updates the running
/// production (30 seconds), so the host polls every 30 seconds. Never part of an install.
ClassMethod DriftQueueAnalysisInterval(live As %Boolean = 0) As %Status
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
        If live && ##class(Ens.Director).IsProductionRunning() {
            $$$ThrowOnError(##class(Ens.Director).UpdateProduction(30))
        }
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Do ..CaptureStop(tCapture)
    Return tSC
}

/// Exception (h), production configuration, <b>test support</b>: sets the class (when <var>className</var> is not ""), pool size
/// (when <var>poolSize</var> is not "") and enabled flag (when <var>enabled</var> is not "") of the item <var>item</var> (<b>OcuRush Scene</b> by
/// default) in the saved configuration and saves it. Without <var>live</var> the running production keeps its jobs; with <var>live</var> it is
/// updated (30 seconds) to the saved configuration. A test shows <method>EnsureProductionItems</method> repairs the drift with
/// it. Never part of an install.
ClassMethod DriftSceneItem(poolSize As %String = "", className As %String = "", enabled As %String = "", live As %Boolean = 0, item As %String = "OcuRush Scene") As %Status
{
    Set tSC = $$$OK
    Set tCapture = ..CaptureStart()
    Try {
        Set tProd = ##class(Ens.Config.Production).%OpenId(..#PRODUCTION, , .tSC)
        $$$ThrowOnError(tSC)
        If '$IsObject(tProd) $$$ThrowStatus($$$ERROR($$$GeneralError, "The production " _ ..#PRODUCTION _ " was not found."))
        Set tItem = ..FindItem(tProd, item)
        If '$IsObject(tItem) $$$ThrowStatus($$$ERROR($$$GeneralError, "The production " _ ..#PRODUCTION _ " has no item named '" _ item _ "'."))
        If poolSize '= "" Set tItem.PoolSize = poolSize
        If className '= "" Set tItem.ClassName = className
        If enabled '= "" Set tItem.Enabled = enabled
        $$$ThrowOnError(tProd.%Save())
        If live && ##class(Ens.Director).IsProductionRunning() {
            $$$ThrowOnError(##class(Ens.Director).UpdateProduction(30))
        }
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

/// Exception (h), a read of the production's event log, <b>test support</b>: <var>text</var> returns the <b>Text</b> of the rows of
/// <b>Ens_Util.Log</b> whose <b>ID</b> is above <var>fromId</var>, in order, joined with line feeds, and <var>lastId</var> the highest
/// <b>ID</b> of the table (0 when it is empty). With <var>fromId</var> "" only <var>lastId</var> is returned, as a mark for a later
/// call, and <var>text</var> is "". Reads only.
ClassMethod EventLogText(fromId As %Integer, Output text As %String, Output lastId As %Integer) As %Status
{
    Set text = "", lastId = 0
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT MAX(ID) FROM Ens_Util.Log")
    If tRS.%SQLCODE < 0 Return $$$ERROR($$$GeneralError, "Reading the event log failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    If tRS.%Next() Set lastId = +tRS.%GetData(1)
    If fromId = "" Return $$$OK
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Text FROM Ens_Util.Log WHERE ID > ? ORDER BY ID", fromId)
    If tRS.%SQLCODE < 0 Return $$$ERROR($$$GeneralError, "Reading the event log failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    While tRS.%Next() {
        Set text = text _ tRS.%GetData(1) _ $Char(10)
    }
    Return $$$OK
}

}
