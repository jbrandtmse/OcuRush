/// Tests of OcuRush's production configuration on an installed instance: the items and settings of
/// <class>OcuRush.Install.ProductionItems</class>, the correction of a drifted setting, a second run
/// and a production restart. The drift is made in the saved configuration only, so no running host
/// is restarted. Every product call goes through <class>OcuRush.Product.Production</class>.
/// After each test the listed configuration is put back.
Class OcuRush.Test.Production Extends OcuRush.Test.ScratchCase
{

/// The tests read the installed production; a run on an instance without OcuRush's items stops
/// here with a message that names the missing item.
Method OnBeforeAllTests() As %Status
{
    Set tIter = ##class(OcuRush.Install.ProductionItems).List().items.%GetIterator()
    Set tItems = ##class(OcuRush.Product.Production).ProductionItems()
    While tIter.%GetNext(, .tSpec) {
        If '$IsObject(..FindEntry(tItems, tSpec.name)) {
            Return $$$ERROR($$$GeneralError, "OcuRush.Test.Production needs an installed instance: the production has no item " _ tSpec.name _ ".")
        }
    }
    Return $$$OK
}

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// Puts the listed configuration back, whatever the test did, and returns its status together with
/// the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    Set tSC = ##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).List(), .tChanges)
    Return $$$ADDSC(tSC, ##super(testname))
}

/// The entry named <var>name</var> in <var>items</var> (the array <method>OcuRush.Product.Production.ProductionItems</method>
/// returns), or "".
Method FindEntry(items As %DynamicArray, name As %String) As %DynamicObject
{
    Set tIter = items.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If tEntry.name = name Return tEntry
    }
    Return ""
}

/// The value of the setting <var>name</var> of <var>target</var> in <var>entry</var>, or "(none)".
Method SettingValue(entry As %DynamicObject, target As %String, name As %String) As %String
{
    Set tIter = entry.settings.%GetIterator()
    While tIter.%GetNext(, .tSetting) {
        If (tSetting.target = target) && (tSetting.name = name) Return tSetting.value
    }
    Return "(none)"
}

/// Checks that every listed item and setting is in the production as listed.
Method CheckListedConfiguration(label As %String)
{
    Set tList = ##class(OcuRush.Install.ProductionItems).List()
    Set tItems = ##class(OcuRush.Product.Production).ProductionItems()
    Set tIter = tList.items.%GetIterator()
    While tIter.%GetNext(, .tSpec) {
        Set tEntry = ..FindEntry(tItems, tSpec.name)
        If '$IsObject(tEntry) {
            Do $$$AssertTrue(0, label _ ": the item " _ tSpec.name _ " is missing")
            Continue
        }
        Do $$$AssertEquals(tEntry.className, tSpec.className, label _ ": " _ tSpec.name _ " has its class")
        Do $$$AssertEquals(tEntry.poolSize, tSpec.%Get("poolSize", 1), label _ ": " _ tSpec.name _ " has its pool size")
        Do $$$AssertTrue(tEntry.enabled, label _ ": " _ tSpec.name _ " is enabled")
        Set tSettingList = $Select(tSpec.%IsDefined("settings"): tSpec.settings, 1: [])
        Set tSettings = tSettingList.%GetIterator()
        While tSettings.%GetNext(, .tSetting) {
            Do $$$AssertEquals(..SettingValue(tEntry, tSetting.target, tSetting.name), tSetting.value, label _ ": " _ tSpec.name _ " " _ tSetting.target _ " " _ tSetting.name)
        }
    }
    Set tIter = tList.shipped.%GetIterator()
    While tIter.%GetNext(, .tSpec) {
        Set tEntry = ..FindEntry(tItems, tSpec.item)
        If '$IsObject(tEntry) {
            Do $$$AssertTrue(0, label _ ": the product's item " _ tSpec.item _ " is missing")
            Continue
        }
        Do $$$AssertEquals(..SettingValue(tEntry, tSpec.target, tSpec.name), tSpec.value, label _ ": " _ tSpec.item _ " " _ tSpec.target _ " " _ tSpec.name)
    }
}

Method TestListedItemsPresent()
{
    Do ..CheckListedConfiguration("installed")
}

/// The interval is drifted in the saved configuration only, so the running host is never restarted
/// and no job is asked to stop; the list puts the value back and the host keeps its job.
Method TestDriftedSettingIsCorrected()
{
    Do ..CheckListedConfiguration("before the drift")
    For i = 1:1:30 {
        If ##class(OcuRush.Product.Production).HostJobs("Queue Issue Analysis") '= "" Quit
        Hang 1
    }
    Set tJobs = ##class(OcuRush.Product.Production).HostJobs("Queue Issue Analysis")
    Do $$$AssertTrue(tJobs '= "", "the host has a job")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftQueueAnalysisInterval(), "the drift is saved")
    Set tItems = ##class(OcuRush.Product.Production).ProductionItems()
    Do $$$AssertEquals(..SettingValue(..FindEntry(tItems, "Queue Issue Analysis"), "Adapter", "CallInterval"), "30", "the interval drifted to 30")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).List(), .tChanges), "the list is applied")
    Do $$$AssertEquals(tChanges.%Size(), 1, "one change is reported")
    Do $$$AssertEquals(tChanges.%Get(0), "Queue Issue Analysis Adapter CallInterval 30 -> 1", "the change names the item, the setting and both values")
    Set tItems = ##class(OcuRush.Product.Production).ProductionItems()
    Do $$$AssertEquals(..SettingValue(..FindEntry(tItems, "Queue Issue Analysis"), "Adapter", "CallInterval"), "1", "the interval is back at 1")
    Do $$$AssertEquals(##class(OcuRush.Product.Production).HostJobs("Queue Issue Analysis"), tJobs, "no job was restarted")
}

Method TestSecondRunChangesNothing()
{
    Set tBefore = ##class(OcuRush.Product.Production).ProductionItems().%ToJSON()
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).List(), .tChanges), "the list is applied again")
    Do $$$AssertEquals(tChanges.%Size(), 0, "no change is reported")
    Do $$$AssertEquals(##class(OcuRush.Product.Production).ProductionItems().%ToJSON(), tBefore, "the items and settings are identical")
}

Method TestStepReportsUnchanged()
{
    Set tSC = ..CallText("OcuRush.Install.Installer", "StepProduction", .tText, ##class(OcuRush.Engine.Config).Root(), ##class(OcuRush.Engine.Config).Profile())
    Do $$$AssertStatusOK(tSC, "the step succeeds")
    Do $$$AssertEquals($ZStrip(tText, "*C"), "Production: unchanged", "the step says unchanged")
}

Method TestUnknownShippedItemIsAnError()
{
    Set tBefore = ##class(OcuRush.Product.Production).ProductionItems().%ToJSON()
    Set tList = {"items": [], "shipped": [{"item": "Queue Issue Analysis", "target": "Adapter", "name": "CallInterval", "value": "30"}, {"item": "No Such Item", "target": "Host", "name": "PoolSize", "value": "2"}]}
    Set tSC = ##class(OcuRush.Product.Production).EnsureProductionItems(tList, .tChanges)
    Do $$$AssertStatusNotOK(tSC, "an item that is not there is an error")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "No Such Item", "the message names the item: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(##class(OcuRush.Product.Production).ProductionItems().%ToJSON(), tBefore, "nothing was saved")
}

Method TestRestartKeepsConfig()
{
    Set tStarted = ##class(OcuRush.Product.Production).ProductionStartedAt()
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).RestartProduction(), "the production restarts and runs again")
    Do $$$AssertNotEquals(##class(OcuRush.Product.Production).ProductionStartedAt(), tStarted, "the production was started again")
    Do ..CheckListedConfiguration("after the restart")
    Set tName = ##class(OcuRush.Install.ProductionItems).List().items.%Get(0).name
    For i = 1:1:30 {
        If ##class(OcuRush.Product.Production).WorkflowRoleExists(tName) Quit
        Hang 1
    }
    Do $$$AssertTrue(##class(OcuRush.Product.Production).WorkflowRoleExists(tName), "the workflow role " _ tName _ " exists")
}

/// 1 when the workflow role <var>name</var> exists, else 0, read through the gateway's test-support method.
/// The install test calls it, so that only OcuRush.Test classes call that method. Prints nothing.
ClassMethod WorkflowRoleInstalled(name As %String) As %Boolean
{
    Return ''##class(OcuRush.Product.Production).WorkflowRoleExists(name)
}

}
