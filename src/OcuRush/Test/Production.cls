/// Tests of OcuRush's production configuration on an installed instance: the items and settings of
/// <class>OcuRush.Install.ProductionItems</class> with the pool sizes of the active season, the correction of a drifted
/// setting, of a drifted scene item (class, pool size and enabled flag) and of a running production that differs from the saved
/// one, the season's activation, a second run and a production restart. A drift is made in the saved configuration only, so no
/// running host is restarted, except in the tests of the scene item, which drift the running production on purpose (the drifted item,
/// the out-of-date running production and the season's activation restart the scene item's jobs), and in the test of a job that has died, which
/// ends a job of Queue Issue Analysis. Every product call goes through
/// <class>OcuRush.Product.Production</class>. After each test the listed configuration is put back and applied to the running
/// production.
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
    Set tSC = ##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), .tChanges)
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

/// Checks that every listed item and setting is in the production as listed for the active season, the pool sizes included.
Method CheckListedConfiguration(label As %String)
{
    Set tList = ##class(OcuRush.Install.ProductionItems).ForActiveSeason()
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
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), .tChanges), "the list is applied")
    Do $$$AssertEquals(tChanges.%Size(), 2, "the change and the update of the running production are reported")
    Do $$$AssertEquals(tChanges.%Get(0), "Queue Issue Analysis Adapter CallInterval 30 -> 1", "the change names the item, the setting and both values")
    Do $$$AssertEquals(tChanges.%Get(1), "running production updated", "the update that ran is reported last")
    Set tItems = ##class(OcuRush.Product.Production).ProductionItems()
    Do $$$AssertEquals(..SettingValue(..FindEntry(tItems, "Queue Issue Analysis"), "Adapter", "CallInterval"), "1", "the interval is back at 1")
    Do $$$AssertEquals(##class(OcuRush.Product.Production).HostJobs("Queue Issue Analysis"), tJobs, "no job was restarted")
}

/// The pool of each item of <parameter>OcuRush.Install.ProductionItems.SEASONPOOLED</parameter> (the scene item and <b>OcuRush Choice</b>)
/// in the list is the larger of 3 and twice the season's most scenes in a day (AD-15, U-50): 3 for 0 and 1 scenes, 4 for 2, 6 for 3 and 10 for 5; the
/// list's other items (the workflow item and <b>OcuRush Entry</b>, one job each, and <b>OcuRush Weather</b>, two) and its shipped settings do not change with it.
Method TestThePoolOfTheSceneItemFollowsTheMostScenesOfADay()
{
    Set tName = ##class(OcuRush.Install.ProductionItems).#SCENEITEM
    For tCase = "0:3", "1:3", "2:4", "3:6", "5:10" {
        Set tMost = $Piece(tCase, ":", 1), tJobs = $Piece(tCase, ":", 2)
        Set tList = ##class(OcuRush.Install.ProductionItems).List(tMost)
        Do $$$AssertEquals(..FindListed(tList, tName).poolSize, tJobs, "a season with " _ tMost _ " scenes a day gives the scene item " _ tJobs _ " jobs")
        Do $$$AssertEquals(..FindListed(tList, "OcuRush Choice").poolSize, tJobs, "and the choice item has the same " _ tJobs _ " jobs")
        Do $$$AssertEquals(..FindListed(tList, "OcuRush Workflow").poolSize, 1, "and the workflow item keeps its one job")
        Do $$$AssertEquals(..FindListed(tList, "OcuRush Entry").poolSize, 1, "and so does the entry item, the one job that polls")
        Do $$$AssertEquals(..FindListed(tList, "OcuRush Weather").poolSize, 2, "and the weather item has two jobs, so that a reading is answered while one job fetches (AD-15, AD-14)")
    }
    Do $$$AssertEquals(##class(OcuRush.Install.ProductionItems).List().items.%Size(), ##class(OcuRush.Install.ProductionItems).List(5).items.%Size(), "the pool changes no item of the list")
}

/// The scene item's saved class, pool size and enabled flag differ from the list and the running production has them too (the
/// drift is made live: the item has no job): <b>EnsureProductionItems</b> reports each one as the item, the property and both values,
/// saves the list's values, updates the running production (a last entry, <b>running production updated</b>), and leaves the item with the season's pool of alive jobs. A second run
/// changes nothing. Each read of the running production's jobs waits first until it is running and needs no update (<method>OcuRush.Product.Production.RunningSettled</method>).
Method TestADriftedItemIsReconciled()
{
    Set tList = ##class(OcuRush.Install.ProductionItems).ForActiveSeason()
    Set tWanted = ..FindListed(tList, ##class(OcuRush.Install.ProductionItems).#SCENEITEM)
    Do $$$AssertTrue(tWanted.poolSize >= 3, "the list gives the scene item at least 3 jobs: " _ tWanted.poolSize)
    Do $$$AssertEquals(tWanted.poolSize, ..SceneJobsWanted(), "and it is the season's rule: twice its most scenes in a day, at least 3")
    Do ..CheckListedConfiguration("before the drift")
    Do $$$AssertTrue(##class(OcuRush.Product.Production).RunningSettled(), "within 10 s the production is running and needs no update, before the jobs are read")
    Set tJobs = ##class(OcuRush.Product.Production).HostJobs(tWanted.name)
    Do $$$AssertEquals($Length(tJobs, ","), tWanted.poolSize, "the running item has the listed number of alive jobs")
    Set tChoice = ..FindListed(tList, "OcuRush Choice")
    Do $$$AssertEquals(tChoice.poolSize, ..SceneJobsWanted(), "the choice item is listed with the season's rule too")
    Do $$$AssertEquals(..FindEntry(##class(OcuRush.Product.Production).ProductionItems(), tChoice.name).poolSize, ..SceneJobsWanted(), "the saved choice item has that pool")
    Do $$$AssertEquals(..AliveJobs(tChoice.name, ..SceneJobsWanted()), ..SceneJobsWanted(), "and the running choice item has that many alive jobs")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftSceneItem(1, "EnsLib.Workflow.Operation", 0, 1), "the scene item is drifted, live: pool 1, another class, disabled")
    Set tEntry = ..FindEntry(##class(OcuRush.Product.Production).ProductionItems(), tWanted.name)
    Do $$$AssertEquals(tEntry.poolSize _ "|" _ tEntry.className _ "|" _ tEntry.enabled, "1|EnsLib.Workflow.Operation|0", "the saved item drifted")
    Do $$$AssertTrue(##class(OcuRush.Product.Production).RunningSettled(), "within 10 s the production is running and needs no update after the live drift, before the jobs are read")
    Do $$$AssertEquals(##class(OcuRush.Product.Production).HostJobs(tWanted.name), "", "the drifted item has no alive job in the running production")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EnsureProductionItems(tList, .tChanges), "the list is applied")
    Do $$$AssertTrue(tChanges.%ToJSON() [ """running production updated""", "the update of the running production is reported: " _ tChanges.%Size() _ " changes")
    Do $$$AssertEquals(tChanges.%ToJSON(), "[""" _ tWanted.name _ " ClassName EnsLib.Workflow.Operation -> " _ tWanted.className _ """,""" _ tWanted.name _ " PoolSize 1 -> " _ tWanted.poolSize _ """,""" _ tWanted.name _ " Enabled 0 -> 1"",""running production updated""]", "each change is reported with the item, the property and both values, then the update of the running production: " _ tChanges.%Size() _ " changes")
    Do ..CheckListedConfiguration("after a repair of " _ tChanges.%Size() _ " changes")
    Do $$$AssertEquals(..AliveJobs(tWanted.name, tWanted.poolSize), tWanted.poolSize, "the running item has the listed number of alive jobs again after a repair of " _ tChanges.%Size() _ " changes")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EnsureProductionItems(tList, .tAgain), "the list is applied again after a repair of " _ tChanges.%Size() _ " changes")
    Do $$$AssertEquals(tAgain.%Size(), 0, "the second run changes nothing, after a repair of " _ tChanges.%Size() _ " changes")
}

/// A job of an item has died and the saved configuration is the list's, so there is nothing to save: the running production is behind the saved one, and
/// <b>EnsureProductionItems</b> updates it and reports <b>running production updated</b> as its only entry (DW-177: a production that is behind is never left alone). The item has its job again, and a second run changes nothing.
Method TestARunningProductionBehindTheSavedOneIsUpdatedWhenNothingIsSavedToChange()
{
    Set tName = "Queue Issue Analysis"
    Set tList = ##class(OcuRush.Install.ProductionItems).ForActiveSeason()
    Do $$$AssertTrue(##class(OcuRush.Product.Production).RunningSettled(), "within 10 s the production is running and needs no update, before the job is ended")
    Set tJobs = ##class(OcuRush.Product.Production).HostJobs(tName)
    Do $$$AssertTrue(tJobs '= "", "the host has a job")
    Do $System.Process.Terminate(+$Piece(tJobs, ",", 1))
    For i = 1:1:50 {
        If ##class(OcuRush.Product.Production).HostJobs(tName) = "" Quit
        Hang 0.1
    }
    Do $$$AssertEquals(##class(OcuRush.Product.Production).HostJobs(tName), "", "the host has no alive job after its job was ended")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EnsureProductionItems(tList, .tChanges), "the list is applied")
    Do $$$AssertEquals(tChanges.%ToJSON(), "[""running production updated""]", "nothing was saved, and the update of the running production is the one entry: " _ tChanges.%Size() _ " changes")
    Do $$$AssertTrue(##class(OcuRush.Product.Production).RunningSettled(), "within 10 s the production is running and needs no update after the repair")
    Do $$$AssertEquals($Length(##class(OcuRush.Product.Production).HostJobs(tName), ","), 1, "the host has its job again")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EnsureProductionItems(tList, .tAgain), "the list is applied again")
    Do $$$AssertEquals(tAgain.%Size(), 0, "the second run changes nothing: " _ tAgain.%Size() _ " changes")
}

/// The running production answers that it needs no update and gives a reason, so it cannot say whether it differs from the saved one (the product
/// could not take its runtime lock, or found the production no longer running): <b>EnsureProductionItems</b> returns an error that says so and reports no
/// update (DW-177, R4). An answer that it is behind, with no reason, is updated and reported. <class>OcuRush.Test.ProductionReasonDouble</class> gives the answers,
/// because a real one needs the runtime lock held by another process; nothing is saved, since the saved configuration is the list's.
Method TestAProductionThatCannotSayWhetherItIsBehindIsAnErrorAndIsNotUpdated()
{
    Set tList = ##class(OcuRush.Install.ProductionItems).ForActiveSeason()
    Do $$$AssertTrue(##class(OcuRush.Product.Production).RunningSettled(), "within 10 s the production is running and needs no update")
    For tReason = "ERROR <Ens>ErrCanNotAcquireRuntimeLock: the runtime lock was not taken", "No Production is running." {
        Set tCase = $Select(tReason [ "<Ens>": "a lock failure", 1: "a production no longer running")
        Do ##class(OcuRush.Test.ProductionReasonDouble).Script(0, tReason)
        Set tSC = ##class(OcuRush.Test.ProductionReasonDouble).EnsureProductionItems(tList, .tChanges)
        Do ##class(OcuRush.Test.ProductionReasonDouble).Clear()
        Do $$$AssertStatusNotOK(tSC, tCase _ ": the call is an error")
        Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "could not say whether it differs from the saved one", tCase _ ": the error says the production could not say whether it differs")
        Do $$$AssertNotTrue(tChanges.%ToJSON() [ "running production updated", tCase _ ": no update is reported: " _ tChanges.%Size() _ " changes")
    }
    Do ##class(OcuRush.Test.ProductionReasonDouble).Script(1, "")
    Set tSC = ##class(OcuRush.Test.ProductionReasonDouble).EnsureProductionItems(tList, .tChanges)
    Do ##class(OcuRush.Test.ProductionReasonDouble).Clear()
    Do $$$AssertStatusOK(tSC, "a production that answers it is behind is updated")
    Do $$$AssertEquals(tChanges.%ToJSON(), "[""running production updated""]", "and the update is the one entry: " _ tChanges.%Size() _ " changes")
}

/// Activating the season puts the scene item's pool back as the season's rule gives it: with the pool at 1, saved and in the running
/// production (one alive job), the activation of the active season leaves the saved pool and the running item's alive jobs at the
/// season's number.
Method TestActivatingTheSeasonPutsThePoolOfTheSceneItemBack()
{
    Set tWanted = ..FindListed(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), ##class(OcuRush.Install.ProductionItems).#SCENEITEM)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftSceneItem(1, , , 1), "the pool of the scene item is 1, saved and running")
    Do $$$AssertEquals(..FindEntry(##class(OcuRush.Product.Production).ProductionItems(), tWanted.name).poolSize, 1, "the saved item drifted")
    Do $$$AssertEquals(..AliveJobs(tWanted.name, 1), 1, "the running item has one alive job")
    Set tSC = ..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ##class(OcuRush.Season.Active).Id())
    Do $$$AssertStatusOK(tSC, "the active season is activated again")
    Do $$$AssertEquals(..FindEntry(##class(OcuRush.Product.Production).ProductionItems(), tWanted.name).poolSize, tWanted.poolSize, "the saved pool is the season's rule again")
    Do $$$AssertEquals(..AliveJobs(tWanted.name, tWanted.poolSize), tWanted.poolSize, "and the running item has that many alive jobs")
}

/// The number of alive jobs of the item <var>name</var>, read again every 0.2 second for at most 10 seconds until it is
/// <var>wanted</var>.
Method AliveJobs(name As %String, wanted As %Integer) As %Integer
{
    For i = 1:1:50 {
        Set tJobs = ##class(OcuRush.Product.Production).HostJobs(name)
        Set tCount = $Select(tJobs = "": 0, 1: $Length(tJobs, ","))
        If tCount = wanted Quit
        Hang 0.2
    }
    Return tCount
}

/// The running production's scene item has one job while the saved configuration (the list) says more: <b>EnsureProductionItems</b>
/// finds nothing to change in the saved configuration, updates the running production, reports <b>running production updated</b> and
/// leaves the listed number of alive jobs; the next run reports nothing, so the running production is no longer behind the saved one.
Method TestAnOutOfDateRunningProductionIsUpdated()
{
    Set tList = ##class(OcuRush.Install.ProductionItems).ForActiveSeason()
    Set tWanted = ..FindListed(tList, ##class(OcuRush.Install.ProductionItems).#SCENEITEM)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftSceneItem(1, , , 1), "the scene item is cut to one job in the running production")
    Do $$$AssertEquals(..AliveJobs(tWanted.name, 1), 1, "the running item has one alive job")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).DriftSceneItem(tWanted.poolSize), "the saved configuration is the list again")
    Do $$$AssertEquals(..FindEntry(##class(OcuRush.Product.Production).ProductionItems(), tWanted.name).poolSize, tWanted.poolSize, "the saved pool is the listed one")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EnsureProductionItems(tList, .tChanges), "the list is applied")
    Do $$$AssertEquals(tChanges.%ToJSON(), "[""running production updated""]", "the only change is the update of the running production")
    Do $$$AssertEquals(..AliveJobs(tWanted.name, tWanted.poolSize), tWanted.poolSize, "the running item has the listed number of alive jobs")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EnsureProductionItems(tList, .tAgain), "the list is applied again")
    Do $$$AssertEquals(tAgain.%Size(), 0, "nothing is left to update")
}

/// The entry of <var>list</var> (what <method>OcuRush.Install.ProductionItems.List</method> returns) named <var>name</var>.
Method FindListed(list As %DynamicObject, name As %String) As %DynamicObject
{
    Set tIter = list.items.%GetIterator()
    While tIter.%GetNext(, .tSpec) {
        If tSpec.name = name Return tSpec
    }
    Return ""
}

/// The jobs the scene item has to have: 3 or twice the active season's most scenes in a day, whichever is more.
Method SceneJobsWanted() As %Integer
{
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the active season is read")
    Set tMost = 2 * tSeason.rules.maxScenesPerDay
    Return $Select(tMost > 3: tMost, 1: 3)
}

Method TestSecondRunChangesNothing()
{
    Set tBefore = ##class(OcuRush.Product.Production).ProductionItems().%ToJSON()
    Do $$$AssertStatusOK(##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), .tChanges), "the list is applied again")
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
    Do $$$AssertEquals(..AliveJobs("OcuRush Entry", 1), 1, "the entry item runs one job again, the one that polls")
    Do $$$AssertEquals(..AliveJobs("OcuRush Weather", 2), 2, "the weather item runs its two jobs again")
}

/// 1 when the workflow role <var>name</var> exists, else 0, read through the gateway's test-support method.
/// The install test calls it, so that only OcuRush.Test classes call that method. Prints nothing.
ClassMethod WorkflowRoleInstalled(name As %String) As %Boolean
{
    Return ''##class(OcuRush.Product.Production).WorkflowRoleExists(name)
}

}
